-- One agent per task: branch agent/<slug>, a git worktree beside the repo, a tab (:tcd) and its own
-- agent session (sidekick keys sessions by cwd). Parallel agents never share files. Agent-agnostic.
local M = {}
local INFO, WARN, ERROR = vim.log.levels.INFO, vim.log.levels.WARN, vim.log.levels.ERROR

local function notify(msg, level) vim.notify(msg, level or ERROR, { title = 'Worktrees' }) end

local function git(dir, args)
  local r = vim.system(vim.list_extend({ 'git', '-C', dir }, args), { text = true }):wait()
  return vim.trim(r.stdout or ''), r.code == 0, vim.trim(r.stderr or '')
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

function M.create(slug, base, prompt)
  local wts = M.list()
  if not wts then return end
  local main = wts[1].path
  local path = ('%s/%s.worktrees/%s'):format(vim.fs.dirname(main), vim.fs.basename(main), slug)
  local branch = 'agent/' .. slug
  if select(2, git(main, { 'rev-parse', '--verify', '-q', 'refs/heads/' .. branch })) then
    return notify('Branch ' .. branch .. ' already exists')
  end
  if vim.uv.fs_stat(path) then return notify(path .. ' already exists') end
  local _, ok, err = git(main, { 'worktree', 'add', '-b', branch, path, base })
  if not ok then return notify('git worktree add failed:\n' .. err) end
  git(main, { 'config', 'branch.' .. branch .. '.agentBase', base })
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
  vim.ui.input({ prompt = 'Task name: ' }, function(name)
    local slug = name and (name:lower():gsub('[^%w]+', '-'):gsub('^%-', ''):gsub('%-$', ''))
    if not slug or slug == '' then return end
    vim.ui.input({ prompt = 'Base branch: ', default = git(cwd, { 'branch', '--show-current' }) }, function(base)
      if not base or base == '' then return end
      vim.ui.input(
        { prompt = 'First prompt for the agent (optional): ' },
        function(prompt) M.create(slug, base, prompt) end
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
  _, ok, err = git(main.path, { 'branch', '-d', wt.branch })
  if ok then return notify('Deleted branch ' .. wt.branch, INFO) end
  ask(wt.branch .. ' is not fully merged. Delete it anyway?', 'Force delete (git branch -D)', function(yes)
    if not yes then return notify('Kept branch ' .. wt.branch, INFO) end
    _, ok, err = git(main.path, { 'branch', '-D', wt.branch })
    notify(ok and ('Deleted branch ' .. wt.branch) or ('git branch -D failed:\n' .. err), ok and INFO or ERROR)
  end)
end

function M.delete(wt)
  wt = wt or M.current()
  if not wt then return end
  if wt.main then return notify('Refusing to remove the main worktree') end
  local function branch_step(force)
    if not wt.branch then return remove(wt, force, false) end
    ask(
      'Also delete branch ' .. wt.branch .. '?',
      'Delete branch (only if merged)',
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

function M.merge(wt)
  wt = wt or M.current()
  if not wt then return end
  if not wt.base then return notify('No base recorded for ' .. (wt.branch or wt.path)) end
  local target = vim.tbl_filter(function(w) return w.branch == wt.base end, M.list())[1]
  if not target then return notify(wt.base .. ' is not checked out in any worktree: check it out, then merge') end
  local ff = select(2, git(target.path, { 'merge-base', '--is-ancestor', wt.base, wt.branch }))
  local how = ff and 'Fast-forward' or 'Merge commit (--no-ff)'
  local note = wt.dirty > 0 and (' (%d uncommitted change(s) are not included)'):format(wt.dirty) or ''
  ask(('Merge %s into %s in %s?%s'):format(wt.branch, wt.base, target.path, note), how, function(yes)
    if not yes then return end
    local _, ok, err = git(target.path, { 'merge', ff and '--ff-only' or '--no-ff', '--no-edit', wt.branch })
    notify(
      ok and ('Merged %s into %s'):format(wt.branch, wt.base) or ('git merge failed:\n' .. err),
      ok and INFO or ERROR
    )
  end)
end

-- Picker rows: branch, base, ahead/behind, dirty count, agent sessions. Preview: commits + status.
function M.items()
  return vim.tbl_map(function(wt)
    local behind, ahead
    if wt.base then
      behind, ahead =
        git(wt.path, { 'rev-list', '--left-right', '--count', wt.base .. '...HEAD' }):match('(%d+)%s+(%d+)')
    end
    local log = git(wt.path, wt.base and { 'log', '--oneline', wt.base .. '..HEAD' } or { 'log', '--oneline', '-10' })
    return {
      wt = wt,
      text = (wt.branch or '') .. ' ' .. wt.path,
      ahead = tonumber(ahead),
      behind = tonumber(behind),
      agents = #agents(wt.path),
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
    title = 'Worktrees  <CR> open  <C-e> review  <C-x> remove  <C-y> merge',
    items = items,
    preview = 'preview',
    format = function(item)
      local wt = item.wt
      return {
        { ('%-32s'):format(wt.branch or '(detached)'), wt.main and 'SnacksPickerDirectory' or 'SnacksPickerLabel' },
        { ('%-14s'):format(wt.base and ('from ' .. wt.base) or (wt.main and 'main worktree' or '')), 'Comment' },
        { ('%-10s'):format(item.ahead and ('↑%d ↓%d'):format(item.ahead, item.behind) or ''), 'Number' },
        {
          ('%-12s'):format(wt.dirty > 0 and (wt.dirty .. ' changed') or 'clean'),
          wt.dirty > 0 and 'DiagnosticWarn' or 'Comment',
        },
        { item.agents > 0 and 'agent running' or '', 'DiagnosticOk' },
      }
    end,
    confirm = act(M.open),
    actions = { wt_review = act(M.review), wt_delete = act(M.delete), wt_merge = act(M.merge) },
    win = {
      input = {
        keys = {
          ['<c-e>'] = { 'wt_review', mode = { 'n', 'i' } },
          ['<c-x>'] = { 'wt_delete', mode = { 'n', 'i' } },
          ['<c-y>'] = { 'wt_merge', mode = { 'n', 'i' } },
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
map('<leader>Wd', M.delete, 'Remove this worktree (asks first)')
map('<leader>Wm', M.merge, 'Merge task into its base (asks first)')

return M
