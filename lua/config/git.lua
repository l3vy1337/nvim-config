-- Reviewing what the agent changed: codediff (live review tab), gitsigns (hunks in buffers), lazygit (commit).
-- Staging is approval: unstaged = not yet reviewed, staged = approved.
local map = function(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { desc = desc }) end

require('codediff').setup({
  diff = { cycle_hunks_across_files = true, highlight_added_deleted_files = true }, -- ]c walks the whole change
  explorer = { auto_refresh = true, line_stats = { enabled = true, count_untracked = true }, focus_on_select = false },
  keymaps = { view = {
    toggle_explorer = '<leader>gE', focus_explorer = '<leader>ge', -- defaults shadow <leader>b / <leader>e
    stage_hunk = '<leader>gs', unstage_hunk = '<leader>gu', discard_hunk = '<leader>gr', -- same keys as gitsigns
  } },
})

require('gitsigns').setup({
  on_attach = function(buf)
    local gs = require('gitsigns')
    local m = function(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc }) end
    local range = function() return { vim.fn.line('.'), vim.fn.line('v') } end
    m('n', ']h', function()
      if vim.wo.diff then return vim.cmd.normal({ ']c', bang = true }) end
      gs.nav_hunk('next')
    end, 'Next hunk')
    m('n', '[h', function()
      if vim.wo.diff then return vim.cmd.normal({ '[c', bang = true }) end
      gs.nav_hunk('prev')
    end, 'Prev hunk')
    m('n', '<leader>gs', gs.stage_hunk, 'Stage/unstage hunk (approve)')
    m('x', '<leader>gs', function() gs.stage_hunk(range()) end, 'Stage selected lines')
    m('n', '<leader>gr', gs.reset_hunk, 'Reset hunk (reject)')
    m('x', '<leader>gr', function() gs.reset_hunk(range()) end, 'Reset selected lines')
    m('n', '<leader>gS', gs.stage_buffer, 'Stage file')
    m('n', '<leader>gR', gs.reset_buffer, 'Reset file')
    m('n', '<leader>gp', gs.preview_hunk_inline, 'Preview hunk inline')
    m('n', '<leader>gb', function() gs.blame_line({ full = true }) end, 'Blame line')
    m('n', '<leader>gB', gs.blame, 'Blame file (panel)')
    m('n', '<leader>gw', gs.toggle_word_diff, 'Toggle word diff')
    m({ 'o', 'x' }, 'ih', gs.select_hunk, 'Inner hunk')
  end,
})

local function git(args, env)
  local r = vim.system(vim.list_extend({ 'git' }, args), { text = true, env = env }):wait()
  return vim.trim(r.stdout or ''), r.code
end

-- Agent edits, any agent: buffers reload from disk (autoread watcher), then one notification per burst.
local changed, timer = {}, assert(vim.uv.new_timer())
vim.api.nvim_create_autocmd('FileChangedShellPost', {
  callback = function(ev)
    changed[vim.fn.fnamemodify(ev.file, ':.')] = true
    timer:start(500, 0, vim.schedule_wrap(function()
      local files = vim.tbl_keys(changed)
      changed = {}
      table.sort(files)
      vim.notify(table.concat(files, '\n') .. '\n\n<Space>gd to review', vim.log.levels.INFO,
        { title = ('Agent changed %d file%s'):format(#files, #files == 1 and '' or 's') })
    end))
  end,
})

-- Checkpoint: snapshot the worktree (tracked + untracked) into a ref without touching HEAD, the index or stash.
local CKPT = 'refs/agent/checkpoint'
local function snapshot(ref)
  local root = git({ 'rev-parse', '--show-toplevel' })
  local env = { GIT_INDEX_FILE = git({ 'rev-parse', '--absolute-git-dir' }) .. '/agent-snapshot.index' }
  git({ '-C', root, 'read-tree', 'HEAD' }, env)
  git({ '-C', root, 'add', '-A' }, env)
  local tree = git({ '-C', root, 'write-tree' }, env)
  local commit = git({ '-C', root, 'commit-tree', tree, '-p', 'HEAD', '-m', 'agent snapshot ' .. os.date('%F %T') })
  git({ '-C', root, 'update-ref', ref, commit })
  os.remove(env.GIT_INDEX_FILE)
  return commit
end

local function default_branch()
  local ref = git({ 'symbolic-ref', '--short', 'refs/remotes/origin/HEAD' })
  if ref ~= '' then return ref end
  return select(2, git({ 'rev-parse', '--verify', '-q', 'main' })) == 0 and 'main' or 'master'
end

map('n', '<leader>gd', '<cmd>CodeDiff<cr>', 'Review changes (unstaged + staged)')
map('n', '<leader>gD', '<cmd>CodeDiff --staged<cr>', 'Review staged (approved)')
map('n', '<leader>gH', '<cmd>CodeDiff HEAD<cr>', 'Review all vs HEAD')
map('n', '<leader>gm', function() vim.cmd('CodeDiff ' .. default_branch() .. '...') end, 'Review branch vs main (PR view)')
map('n', '<leader>gc', function()
  vim.notify('Checkpoint ' .. snapshot(CKPT):sub(1, 8) .. ' saved')
end, 'Checkpoint (mark everything reviewed)')
map('n', '<leader>gn', function()
  if select(2, git({ 'rev-parse', '--verify', '-q', CKPT })) ~= 0 then
    return vim.notify('No checkpoint yet (<leader>gc)', vim.log.levels.WARN)
  end
  -- commit vs commit: `git diff <rev>` against the worktree would miss new untracked files
  snapshot('refs/agent/now')
  vim.cmd('CodeDiff ' .. CKPT .. ' refs/agent/now')
end, 'Review new since checkpoint')
map('n', '<leader>gf', '<cmd>CodeDiff history %<cr>', 'File history')
map('x', '<leader>gf', ':CodeDiff history<cr>', 'History of selected lines')
map('n', '<leader>gl', '<cmd>CodeDiff history<cr>', 'Repo log')
map('n', '<leader>gg', function() Snacks.lazygit() end, 'Lazygit (commit/push/rebase)')
map('n', '<leader>gL', function() Snacks.lazygit.log_file() end, 'Lazygit file log')
