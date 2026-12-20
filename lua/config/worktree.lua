-- One agent per task: a branch you name, a git worktree beside the repo, a tab (:tcd) and its own
-- agent session (sidekick keys sessions by cwd). Parallel agents never share files. Agent-agnostic.
-- Pushes from a task worktree are blocked until <leader>Wp, so nothing reaches the remote unreviewed.
local M = {}
local INFO, WARN, ERROR = vim.log.levels.INFO, vim.log.levels.WARN, vim.log.levels.ERROR
-- Per-worktree pushurl for every remote. A local path that can never exist: git fails at once with this text.
local BLOCKED = '/dev/null/push-blocked-use-<Space>Wp-in-nvim'
local NET_ENV = { GIT_TERMINAL_PROMPT = '0' } -- fail instead of prompting for credentials under the TUI

local function notify(msg, level) vim.notify(msg, level or ERROR, { title = 'Worktrees' }) end

-- net: talks to a remote, so no credential prompt and a 30 s timeout (exit code 124).
local function git(dir, args, net)
  local cmd = vim.list_extend({ 'git', '-C', dir }, args)
  local r = vim.system(cmd, { text = true, env = net and NET_ENV, timeout = net and 30000 or nil }):wait()
  return vim.trim(r.stdout or ''), r.code == 0, vim.trim(r.stderr or ''), r.code
end

local function has_ref(dir, ref) return select(2, git(dir, { 'rev-parse', '--verify', '-q', ref })) end

local function remotes(dir) return vim.split(git(dir, { 'remote' }), '\n', { trimempty = true }) end

-- The remote a task pushes to: its base's remote when the base is a remote-tracking branch, else origin.
local function remote_for(dir, base)
  local all = remotes(dir)
  for _, r in ipairs(all) do
    if base and vim.startswith(base, r .. '/') and has_ref(dir, 'refs/remotes/' .. base) then return r end
  end
  return vim.tbl_contains(all, 'origin') and 'origin' or all[1]
end

local function guarded(dir, remote)
  return git(dir, { 'config', '--worktree', '--get', 'remote.' .. remote .. '.pushurl' }) == BLOCKED
end

local function realpath(p) return vim.uv.fs_realpath(p) or vim.fs.normalize(p) end
local function inside(p, root) return p == root or vim.startswith(p, root .. '/') end

-- Worktree = { path, branch? (nil when detached), head, base? (git config branch.<branch>.agentBase),
--              dirty = changed files incl. untracked, main = first entry }. `git worktree list` is the only state.
function M.list()
  local out, ok, err = git(vim.fn.getcwd(), { 'worktree', 'list', '--porcelain' })
  if not ok then return notify('Not in a git repository\n' .. err) end
  local wts, wt = {}, nil
  for line in out:gmatch('[^\n]+') do
    local k, v = line:match('^(%S+) ?(.*)$')
    if k == 'worktree' then
      wt = { path = realpath(v), main = #wts == 0, dirty = 0 }
      wts[#wts + 1] = wt
    elseif k == 'HEAD' then
      wt.head = v
    elseif k == 'branch' then
      wt.branch = v:gsub('^refs/heads/', '')
    elseif k == 'bare' or k == 'prunable' then
      wt.skip = true
    end
  end
  wts = vim.tbl_filter(function(w) return not w.skip end, wts)
  for _, w in ipairs(wts) do
    local base = w.branch and git(w.path, { 'config', '--get', 'branch.' .. w.branch .. '.agentBase' }) or ''
    w.base = base ~= '' and base or nil
    local status = git(w.path, { 'status', '--porcelain' })
    w.dirty = status == '' and 0 or #vim.split(status, '\n')
  end
  return wts
end

function M.current()
  local top = realpath(git(vim.fn.getcwd(), { 'rev-parse', '--show-toplevel' }))
  return vim.tbl_filter(function(w) return w.path == top end, M.list() or {})[1]
end

-- Agent sessions (running or attached) whose cwd is inside path.
local function agents(path)
  return vim.tbl_filter(
    function(st) return st.session ~= nil and inside(st.session.cwd, path) end,
    require('sidekick.cli.state').get()
  )
end

local function start_agent(prompt)
  local name = require('config.agent').default_agent()
  if not name then return notify('No agent CLI found: install grok or claude, or set vim.g.agent') end
  local State = require('sidekick.cli.state')
  local st = State.get({ name = name, cwd = true })[1]
    or vim.tbl_filter(function(s) return not s.session end, State.get({ name = name }))[1]
  if not st then return notify('Unknown agent ' .. name) end
  if not st.installed then return notify(name .. ' is not installed') end
  State.attach(st, { show = true, focus = true })
  local term = (State.get({ name = name, cwd = true, attached = true })[1] or {}).terminal
  if not term or not prompt or prompt == '' then return end
  -- sidekick pastes queued text once the agent is ready; a pasted CR is not Enter, so press Enter after
  term:send(prompt)
  local timer = assert(vim.uv.new_timer())
  timer:start(
    300,
    100,
    vim.schedule_wrap(function()
      if term:is_running() and #term.send_queue > 0 then return end
      timer:stop()
      timer:close()
      vim.defer_fn(function()
        if term:is_running() then vim.api.nvim_chan_send(term.job, '\r') end
      end, 300)
    end)
  )
end

local function tabs_in(path, exact)
  return vim.tbl_filter(function(tab)
    local cwd = realpath(vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab)))
    return exact and cwd == path or not exact and inside(cwd, path)
  end, vim.api.nvim_list_tabpages())
end

-- Switch to the worktree's tab (the first tab whose cwd it is), else open one with :tcd.
function M.open(wt)
  local tab = tabs_in(wt.path, true)[1]
  if tab then
    vim.api.nvim_set_current_tabpage(tab)
  else
    vim.cmd.tabnew()
    vim.cmd.tcd(vim.fn.fnameescape(wt.path))
    Snacks.explorer({ cwd = wt.path })
  end
  vim.t.worktree = wt.branch or vim.fs.basename(wt.path)
  vim.t.name = vim.t.worktree -- bufferline's tab label (right side)
end

-- The default base: the remote's default branch (origin/main), else a local main or master, else HEAD's branch.
local function default_base(dir)
  local head = git(dir, { 'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD' })
  if head ~= '' then return head end
  for _, b in ipairs({ 'main', 'master' }) do
    if has_ref(dir, 'refs/heads/' .. b) then return b end
  end
  return git(dir, { 'branch', '--show-current' })
end

function M.create(branch, base, prompt)
  local wts = M.list()
  if not wts then return end
  local main = wts[1].path
  local name, valid = git(main, { 'check-ref-format', '--branch', branch })
  if not valid or name ~= branch then return notify(('%q is not a valid branch name'):format(branch)) end
  if has_ref(main, 'refs/heads/' .. branch) then return notify('Branch ' .. branch .. ' already exists') end
  local path = ('%s/%s.worktrees/%s'):format(vim.fs.dirname(main), vim.fs.basename(main), (branch:gsub('/', '-')))
  if vim.uv.fs_stat(path) then return notify(path .. ' already exists') end
  if has_ref(main, 'refs/remotes/' .. base) then
    local remote = remote_for(main, base)
    local _, fetched, ferr = git(main, { 'fetch', remote, base:sub(#remote + 2) }, true)
    if not fetched then notify(('git fetch failed, starting from the local %s:\n%s'):format(base, ferr), WARN) end
  end
  local _, ok, err = git(main, { 'worktree', 'add', '--no-track', '-b', branch, path, base })
  if not ok then return notify('git worktree add failed:\n' .. err) end
  git(main, { 'config', 'branch.' .. branch .. '.agentBase', base })
  git(main, { 'config', 'extensions.worktreeConfig', 'true' })
  for _, r in ipairs(remotes(path)) do
    git(path, { 'config', '--worktree', 'remote.' .. r .. '.pushurl', BLOCKED })
    -- pushurl is multi-valued: a pushurl of the remote's own in .git/config would still be pushed to
    if git(path, { 'config', '--get-all', 'remote.' .. r .. '.pushurl' }) ~= BLOCKED then
      notify(('Push guard not effective for %s: it has its own pushurl in .git/config'):format(r), WARN)
    end
  end
  for _, f in ipairs(vim.g.worktree_copy or { '.env', '.env.local' }) do
    if vim.uv.fs_stat(main .. '/' .. f) and not vim.uv.fs_stat(path .. '/' .. f) then
      vim.uv.fs_copyfile(main .. '/' .. f, path .. '/' .. f)
    end
  end
  M.open({ path = realpath(path), branch = branch })
  start_agent(prompt)
end

function M.new()
  local cwd = vim.fn.getcwd()
  if not select(2, git(cwd, { 'rev-parse', '--git-dir' })) then return notify('Not in a git repository') end
  vim.ui.input({ prompt = 'Branch name (e.g. feature/PROJ-123-short-desc): ' }, function(branch)
    branch = branch and vim.trim(branch)
    if not branch or branch == '' then return end
    vim.ui.input({ prompt = 'Base: ', default = default_base(cwd) }, function(base)
      if not base or base == '' then return end
      vim.ui.input(
        { prompt = 'First prompt for the agent (optional): ' },
        function(prompt) M.create(branch, vim.trim(base), prompt) end
      )
    end)
  end)
end

function M.review(wt)
  wt = wt or M.current()
  if not wt then return end
  M.open(wt)
  local repo = '--repo ' .. vim.fn.fnameescape(wt.path)
  if wt.base then return vim.cmd(('CodeDiff %s %s...'):format(repo, wt.base)) end
  if not wt.main then
    notify('No base recorded for ' .. (wt.branch or wt.path) .. ': showing uncommitted changes', WARN)
  end
  vim.cmd('CodeDiff ' .. repo)
end

local function ask(prompt, yes, cb)
  vim.ui.select({ 'No', yes }, { prompt = prompt }, function(choice) cb(choice == yes) end)
end

local function remove(wt, force, delete_branch)
  local main = M.list()[1]
  local remote = remote_for(main.path, wt.base) -- before branch -d drops branch.<name>.agentBase
  for _, st in ipairs(agents(wt.path)) do
    if st.terminal then st.terminal:close() end
    local s = st.session
    if s.mux_session and not st.external and (s.backend == 'tmux' or s.mux_backend == 'tmux') then
      vim.system({ 'tmux', 'kill-session', '-t', s.mux_session }):wait()
    end
  end
  if inside(realpath(vim.fn.getcwd()), wt.path) then M.open(main) end
  for _, tab in ipairs(tabs_in(wt.path)) do
    pcall(vim.cmd.tabclose, vim.api.nvim_tabpage_get_number(tab))
  end
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if inside(vim.api.nvim_buf_get_name(b), wt.path) then pcall(vim.api.nvim_buf_delete, b, {}) end
  end
  local _, ok, err =
    git(main.path, force and { 'worktree', 'remove', '--force', wt.path } or { 'worktree', 'remove', wt.path })
  if not ok then return notify('git worktree remove failed:\n' .. err) end
  notify('Removed worktree ' .. wt.path, INFO)
  if not delete_branch then return end
  local function delete_remote()
    if not remote then return end
    local _, found, lerr, code = git(main.path, { 'ls-remote', '--exit-code', '--heads', remote, wt.branch }, true)
    if not found then
      if code ~= 2 then notify(('Could not check %s for %s:\n%s'):format(remote, wt.branch, lerr), WARN) end
      return
    end
    ask(('%s still exists on %s. Delete it there too?'):format(wt.branch, remote), 'Delete remote branch', function(yes)
      if not yes then return notify(('Kept %s on %s'):format(wt.branch, remote), INFO) end
      local _, pushed, perr = git(main.path, { 'push', remote, '--delete', wt.branch }, true)
      notify(
        pushed and ('Deleted %s on %s'):format(wt.branch, remote) or ('git push --delete failed:\n' .. perr),
        pushed and INFO or ERROR
      )
    end)
  end
  _, ok = git(main.path, { 'branch', '-d', wt.branch })
  if ok then
    notify('Deleted branch ' .. wt.branch, INFO)
    return delete_remote()
  end
  ask(
    wt.branch .. ' is not merged locally. If its MR was merged on GitLab, force delete is safe.',
    'Force delete (git branch -D)',
    function(yes)
      if not yes then return notify('Kept branch ' .. wt.branch, INFO) end
      _, ok, err = git(main.path, { 'branch', '-D', wt.branch })
      if not ok then return notify('git branch -D failed:\n' .. err) end
      notify('Deleted branch ' .. wt.branch, INFO)
      delete_remote()
    end
  )
end

function M.delete(wt)
  wt = wt or M.current()
  if not wt then return end
  if wt.main then return notify('Refusing to remove the main worktree') end
  local function branch_step(force)
    if not wt.branch then return remove(wt, force, false) end
    ask(
      'Also delete branch ' .. wt.branch .. '?',
      'Delete branch (git branch -d, asks before -D)',
      function(yes) remove(wt, force, yes) end
    )
  end
  if wt.dirty == 0 then return branch_step(false) end
  ask(
    ('%s has %d uncommitted change(s). Remove anyway?'):format(wt.path, wt.dirty),
    'Force remove (discard changes)',
    function(yes)
      if yes then
        branch_step(true)
      else
        notify('Kept ' .. wt.path, INFO)
      end
    end
  )
end

-- Push the task branch with upstream, lifting its push guard for good, and offer the MR/PR link the host prints.
function M.push(wt)
  wt = wt or M.current()
  if not wt then return end
  if wt.main or not wt.branch then return notify('Push from the main checkout as usual: <leader>Wp is for tasks') end
  local remote = remote_for(wt.path, wt.base)
  if not remote then return notify('No git remote to push to') end
  local ahead = wt.base and git(wt.path, { 'rev-list', '--count', wt.base .. '..HEAD' }) or '?'
  local msg = ('Push %s to %s? %s commit(s) ahead of %s.'):format(wt.branch, remote, ahead, wt.base or 'its base')
  if wt.dirty > 0 then
    msg = msg .. (' %d uncommitted change(s) are NOT pushed: commit them first.'):format(wt.dirty)
  end
  ask(msg, 'Push (git push -u ' .. remote .. ' ' .. wt.branch .. ')', function(yes)
    if not yes then return end
    local was_guarded = guarded(wt.path, remote)
    git(wt.path, { 'config', '--worktree', '--unset-all', 'remote.' .. remote .. '.pushurl' })
    notify(('Pushing %s to %s...'):format(wt.branch, remote), INFO)
    local cmd = { 'git', '-C', wt.path, 'push', '-u', remote, wt.branch }
    vim.system(
      cmd,
      { text = true, env = NET_ENV },
      vim.schedule_wrap(function(r)
        if r.code ~= 0 then
          if was_guarded then git(wt.path, { 'config', '--worktree', 'remote.' .. remote .. '.pushurl', BLOCKED }) end
          return notify('git push failed:\n' .. vim.trim(r.stderr or ''))
        end
        notify(
          ('Pushed %s to %s. The push guard is off for this worktree now, so later pushes go through.'):format(
            wt.branch,
            remote
          ),
          INFO
        )
        local url = M.mr_url(r.stderr or '')
        if url then
          ask('Open ' .. url .. ' ?', 'Open in browser', function(open)
            if open then vim.ui.open(url) end
          end)
        end
      end)
    )
  end)
end

-- The merge or pull request link from `git push` stderr: GitLab prints "To create a merge request for <b>,
-- visit:" (or "View merge request"), GitHub "Create a pull request for '<b>' on GitHub by visiting:".
function M.mr_url(stderr)
  local want = false
  for line in stderr:gmatch('[^\n]+') do
    local lower = line:lower()
    want = want or lower:find('merge request') ~= nil or lower:find('pull request') ~= nil
    local url = want and line:match('^remote:%s+(https?://%S+)')
    if url then return url end
  end
end

-- Picker rows: branch, base, ahead/behind, dirty count, pushed, agent sessions. Preview: commits + status.
function M.items()
  return vim.tbl_map(function(wt)
    local behind, ahead
    if wt.base then
      behind, ahead =
        git(wt.path, { 'rev-list', '--left-right', '--count', wt.base .. '...HEAD' }):match('(%d+)%s+(%d+)')
    end
    local log = git(wt.path, wt.base and { 'log', '--oneline', wt.base .. '..HEAD' } or { 'log', '--oneline', '-10' })
    local remote = wt.branch and remote_for(wt.path, wt.base)
    return {
      wt = wt,
      text = (wt.branch or '') .. ' ' .. wt.path,
      ahead = tonumber(ahead),
      behind = tonumber(behind),
      agents = #agents(wt.path),
      pushed = remote and has_ref(wt.path, ('refs/remotes/%s/%s'):format(remote, wt.branch)),
      preview = { text = wt.path .. '\n\n' .. log .. '\n\n' .. git(wt.path, { 'status', '--short' }) },
    }
  end, M.list() or {})
end

function M.pick()
  local items = M.items()
  if #items == 0 then return end
  local act = function(fn)
    return function(picker, item)
      picker:close()
      if item then fn(item.wt) end
    end
  end
  Snacks.picker({
    title = 'Worktrees  <CR> open  <C-e> review  <C-o> push  <C-x> remove',
    items = items,
    preview = 'preview',
    layout = { preset = 'vertical', layout = { width = 0.8 } }, -- a full-width row: every column stays visible
    format = function(item)
      local wt = item.wt
      return {
        { ('%-32s'):format(wt.branch or '(detached)'), wt.main and 'SnacksPickerDirectory' or 'SnacksPickerLabel' },
        { ('%-18s'):format(wt.base and ('from ' .. wt.base) or (wt.main and 'main worktree' or '')), 'Comment' },
        { ('%-10s'):format(item.ahead and ('↑%d ↓%d'):format(item.ahead, item.behind) or ''), 'Number' },
        {
          ('%-12s'):format(wt.dirty > 0 and (wt.dirty .. ' changed') or 'clean'),
          wt.dirty > 0 and 'DiagnosticWarn' or 'Comment',
        },
        {
          ('%-11s'):format(wt.main and '' or (item.pushed and 'pushed' or 'local only')),
          item.pushed and 'DiagnosticInfo' or 'Comment',
        },
        { item.agents > 0 and 'agent running' or '', 'DiagnosticOk' },
      }
    end,
    confirm = act(M.open),
    actions = { wt_review = act(M.review), wt_delete = act(M.delete), wt_push = act(M.push) },
    win = {
      input = {
        keys = {
          ['<c-e>'] = { 'wt_review', mode = { 'n', 'i' } },
          ['<c-o>'] = { 'wt_push', mode = { 'n', 'i' } },
          ['<c-x>'] = { 'wt_delete', mode = { 'n', 'i' } },
        },
      },
    },
  })
end

local map = function(lhs, rhs, desc) vim.keymap.set('n', lhs, rhs, { desc = desc }) end
require('which-key').add({ { '<leader>W', group = 'worktrees/tasks' } })
map('<leader>Wn', M.new, 'New task (branch + worktree + tab + agent)')
map('<leader>Ww', M.pick, 'Pick worktree / task')
map('<leader>Wr', M.review, 'Review task branch vs its base')
map('<leader>Wp', M.push, 'Push branch (opens the MR link)')
map('<leader>Wd', M.delete, 'Remove this worktree (asks first)')

return M
