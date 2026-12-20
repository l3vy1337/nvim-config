-- Finding things (snacks picker + explorer), buffers, windows, quickfix, sessions.
local map = function(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { desc = desc }) end
local P = function(name, opts)
  return function() Snacks.picker[name](opts) end
end

-- cd to the project root on the first file inside a project, so tasks, tests and the agent CLI share
-- one cwd. `nvim <subdir>` opened the explorer on <subdir> first: move it to the same root.
vim.api.nvim_create_autocmd('BufEnter', {
  callback = function(ev)
    if vim.bo[ev.buf].buftype ~= '' then return end
    local root = vim.fs.root(ev.buf, { '.git', 'go.mod', 'Cargo.toml', 'package.json', 'CMakeLists.txt' })
    if not root then return end
    vim.fn.chdir(root)
    vim.schedule(function()
      local e = Snacks.picker.get({ source = 'explorer' })[1]
      if e and e:cwd() ~= root then
        e:set_cwd(root)
        e:find()
      end
    end)
    return true -- later files never move the cwd
  end,
})

-- :q in the last editor window also closes the explorer, so nvim exits instead of leaving a full-screen tree
vim.api.nvim_create_autocmd('QuitPre', {
  callback = function()
    local cur = vim.api.nvim_get_current_win()
    if vim.api.nvim_win_get_config(cur).relative ~= '' then return end
    local box = {}
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if w ~= cur and vim.api.nvim_win_get_config(w).relative == '' then
        if vim.bo[vim.api.nvim_win_get_buf(w)].filetype ~= 'snacks_layout_box' then return end
        box[#box + 1] = w
      end
    end
    for _, p in ipairs(Snacks.picker.get({ source = 'explorer' })) do
      p:close()
    end
    for _, w in ipairs(box) do
      pcall(vim.api.nvim_win_close, w, true)
    end -- picker:close() is scheduled; :q needs them gone now
  end,
})

map('n', '<leader><space>', P('smart', { filter = { cwd = true } }), 'Find file (open, recent, project)')
map('n', '<leader>/', P('grep'), 'Grep project (live)')
map('n', '<leader>,', P('buffers'), 'Buffers')
map('n', "<leader>'", P('resume'), 'Resume last picker')
map('n', '<leader>?', P('keymaps'), 'Search keymaps')
map('n', '<leader>:', P('command_history'), 'Command history')
map('n', '<leader>n', function() Snacks.notifier.show_history() end, 'Notification history')
-- the cwd is the project root (see above), so LazyVim's root/cwd pairs become root/this file's dir
local explorer_here = function() Snacks.explorer({ cwd = vim.fn.expand('%:p:h') }) end
map('n', '<leader>e', function() Snacks.explorer() end, 'Explorer (toggle)')
map('n', '<leader>fe', function() Snacks.explorer() end, 'Explorer (toggle)')
map('n', '<leader>E', explorer_here, "Explorer (this file's dir)")
map('n', '<leader>fE', explorer_here, "Explorer (this file's dir)")
map('n', '-', function()
  Snacks.explorer.reveal()
  local e = Snacks.picker.get({ source = 'explorer' })[1]
  if e then vim.schedule(function() e:focus('list') end) end
end, 'Explorer: reveal this file')

map('n', '<leader>ff', P('files'), 'Files')
map('n', '<leader>fF', P('files'), 'Files (cwd, same as ff here)')
map('n', '<leader>fb', P('buffers'), 'Buffers')
map('n', '<leader>fg', P('git_files'), 'Git-tracked files')
map('n', '<leader>fm', P('git_status'), 'Changed files (git status, with diff)')
map('n', '<leader>fr', P('recent'), 'Recent (all)')
map('n', '<leader>fR', P('recent', { filter = { cwd = true } }), 'Recent (cwd)')
map('n', '<leader>fp', P('projects'), 'Projects')
map('n', '<leader>fc', P('files', { cwd = vim.fn.stdpath('config') }), 'Config files')
map('n', '<leader>fn', '<cmd>enew<cr>', 'New file')
map('n', '<leader>fy', function() vim.fn.setreg('+', vim.fn.expand('%:.')) end, 'Yank relative path')

map('n', '<leader>sg', P('grep'), 'Grep (live)')
map({ 'n', 'x' }, '<leader>sw', P('grep_word'), 'Grep word / selection')
map('n', '<leader>sb', P('lines'), 'Buffer lines')
map('n', '<leader>sB', P('grep_buffers'), 'Grep open buffers')
map('n', '<leader>sh', P('help'), 'Help pages')
map('n', '<leader>sk', P('keymaps'), 'Keymaps')
map('n', '<leader>sc', P('command_history'), 'Command history')
map('n', '<leader>sC', P('commands'), 'Commands')
map('n', '<leader>s/', P('search_history'), 'Search history')
map('n', '<leader>sa', P('autocmds'), 'Autocmds')
map('n', '<leader>sH', P('highlights'), 'Highlights')
map('n', '<leader>si', P('icons'), 'Icons')
map('n', '<leader>sl', P('loclist'), 'Location list')
map('n', '<leader>sM', P('man'), 'Man pages')
map('n', '<leader>uC', P('colorschemes'), 'Colorschemes')
map('n', '<leader>sd', P('diagnostics'), 'Diagnostics (workspace)')
map('n', '<leader>sD', P('diagnostics_buffer'), 'Diagnostics (buffer)')
map('n', '<leader>ss', P('lsp_symbols'), 'LSP symbols (buffer)')
map('n', '<leader>sS', P('lsp_workspace_symbols'), 'LSP symbols (workspace)')
map('n', '<leader>sq', P('qflist'), 'Quickfix list')
map('n', '<leader>sm', P('marks'), 'Marks')
map('n', '<leader>sj', P('jumps'), 'Jumps')
map('n', '<leader>su', P('undo'), 'Undo history')
map('n', '<leader>s"', P('registers'), 'Registers')
map('n', '<leader>sn', P('notifications'), 'Notifications')
map('n', '<leader>sR', P('resume'), 'Resume last picker')
map('n', '<leader>st', P('todo_comments'), 'Todo comments')
map('n', '<leader>sT', P('todo_comments', { keywords = { 'TODO', 'FIX', 'FIXME' } }), 'Todo/Fix/Fixme')
map({ 'n', 'x' }, '<leader>sr', function()
  local ext = vim.bo.buftype == '' and vim.fn.expand('%:e')
  require('grug-far').open({
    transient = true,
    headerMaxWidth = 80,
    prefills = { filesFilter = ext and ext ~= '' and '*.' .. ext or nil },
  })
end, 'Search and replace (grug-far)')

-- todo-comments: highlights TODO/FIX/HACK/... and feeds the <leader>st picker
require('todo-comments').setup()
map('n', ']t', function() require('todo-comments').jump_next() end, 'Next todo comment')
map('n', '[t', function() require('todo-comments').jump_prev() end, 'Prev todo comment')

-- harpoon: a short list of files per project (keyed by cwd, so each worktree tab has its own)
local function harpoon() -- loaded on first use: require('harpoon') costs ~4 ms of startup
  local h = require('harpoon')
  if not h.hooks_setup then h:setup({ settings = { save_on_toggle = true } }) end
  return h
end
map('n', '<leader>H', function() harpoon():list():add() end, 'Harpoon file')
map('n', '<leader>h', function() harpoon().ui:toggle_quick_menu(harpoon():list()) end, 'Harpoon menu')
for i = 1, 9 do
  map('n', '<leader>' .. i, function() harpoon():list():select(i) end, 'Harpoon to file ' .. i)
end

-- LSP lists in the picker (preview, jumps straight there when there is one result).
-- `gr` is references, as in LazyVim; rename/action live on <leader>cr/<leader>ca.
for _, lhs in ipairs({ 'grn', 'gra', 'grr', 'gri', 'grt', 'grx' }) do
  for _, mode in ipairs({ 'n', 'x' }) do
    pcall(vim.keymap.del, mode, lhs)
  end
end
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(ev)
    local m = function(lhs, fn, desc) vim.keymap.set('n', lhs, fn, { buffer = ev.buf, desc = desc, nowait = true }) end
    m('gd', P('lsp_definitions'), 'Goto definition')
    m('gD', P('lsp_declarations'), 'Goto declaration')
    m('gr', P('lsp_references'), 'References')
    m('gI', P('lsp_implementations'), 'Goto implementation')
    m('gy', P('lsp_type_definitions'), 'Goto type definition')
  end,
})

-- buffers: tabs along the top (bufferline)
map('n', '<S-h>', '<cmd>BufferLineCyclePrev<cr>', 'Prev buffer')
map('n', '<S-l>', '<cmd>BufferLineCycleNext<cr>', 'Next buffer')
map('n', '[b', '<cmd>BufferLineCyclePrev<cr>', 'Prev buffer')
map('n', ']b', '<cmd>BufferLineCycleNext<cr>', 'Next buffer')
map('n', '[B', '<cmd>BufferLineMovePrev<cr>', 'Move buffer left')
map('n', ']B', '<cmd>BufferLineMoveNext<cr>', 'Move buffer right')
map('n', '<leader>bb', '<cmd>e #<cr>', 'Switch to other buffer')
map('n', '<leader>`', '<cmd>e #<cr>', 'Switch to other buffer')
map('n', '<leader>bj', '<cmd>BufferLinePick<cr>', 'Pick buffer (by letter)')
map('n', '<leader>bd', function() Snacks.bufdelete() end, 'Delete buffer (keep window)')
map('n', '<leader>bD', '<cmd>bd<cr>', 'Delete buffer and window')
map('n', '<leader>bo', function() Snacks.bufdelete.other() end, 'Delete other buffers')
map('n', '<leader>bp', '<cmd>BufferLineTogglePin<cr>', 'Pin / unpin buffer')
map('n', '<leader>bP', '<cmd>BufferLineGroupClose ungrouped<cr>', 'Delete unpinned buffers')
map('n', '<leader>br', '<cmd>BufferLineCloseRight<cr>', 'Delete buffers to the right')
map('n', '<leader>bl', '<cmd>BufferLineCloseLeft<cr>', 'Delete buffers to the left')
map('n', '<leader>ba', '<cmd>edit #<cr>', 'Alternate buffer')

-- visual J/K move the selected lines (count works: 3J), reindent, and keep the selection
map('x', 'J', [[:<C-u>silent! execute "'<,'>move '>+" . v:count1<cr>gv=gv]], 'Move selection down')
map('x', 'K', [[:<C-u>silent! execute "'<,'>move '<-" . (v:count1 + 1)<cr>gv=gv]], 'Move selection up')

-- windows: <C-hjkl> move (sidekick maps them inside the agent terminal too), <C-arrows> resize,
-- <Space>w is window mode: every <C-w> key, repeatable (> > > or + + +) until <Esc>
map('n', '<C-h>', '<C-w>h', 'Window left')
map('n', '<C-j>', '<C-w>j', 'Window down')
map('n', '<C-k>', '<C-w>k', 'Window up')
map('n', '<C-l>', '<C-w>l', 'Window right')
map('n', '<C-Up>', '<cmd>resize +2<cr>', 'Taller window')
map('n', '<C-Down>', '<cmd>resize -2<cr>', 'Shorter window')
map('n', '<C-Left>', '<cmd>vertical resize -2<cr>', 'Narrower window')
map('n', '<C-Right>', '<cmd>vertical resize +2<cr>', 'Wider window')
map('n', '<leader>-', '<C-w>s', 'Split below')
map('n', '<leader>|', '<C-w>v', 'Split right')
map(
  'n',
  '<leader>w',
  function() require('which-key').show({ keys = '<c-w>', loop = true }) end,
  'Window mode (repeat keys, <Esc> exits)'
)

map(
  'n',
  '<leader>xq',
  function() vim.cmd(vim.fn.getqflist({ winid = 0 }).winid ~= 0 and 'cclose' or 'copen') end,
  'Toggle quickfix'
)
map(
  'n',
  '<leader>xl',
  function() vim.cmd(vim.fn.getloclist(0, { winid = 0 }).winid ~= 0 and 'lclose' or 'silent! lopen') end,
  'Toggle location list'
)
map('n', '<leader>xx', function() vim.diagnostic.setqflist({ open = true }) end, 'Diagnostics -> quickfix')
map('n', '<leader>xd', vim.diagnostic.open_float, 'Line diagnostics')
map(
  'n',
  ']e',
  function() vim.diagnostic.jump({ count = 1, severity = vim.diagnostic.severity.ERROR, float = true }) end,
  'Next error'
)
map(
  'n',
  '[e',
  function() vim.diagnostic.jump({ count = -1, severity = vim.diagnostic.severity.ERROR, float = true }) end,
  'Prev error'
)
map('n', ']]', function() Snacks.words.jump(vim.v.count1) end, 'Next reference')
map('n', '[[', function() Snacks.words.jump(-vim.v.count1) end, 'Prev reference')

-- sessions: one per directory and git branch (agent worktrees each get their own)
require('persistence').setup({ branch = true })
vim.api.nvim_create_autocmd('User', {
  pattern = 'PersistenceSavePre',
  command = 'silent! tabfirst | silent! %argdelete',
  desc = 'Save the editing tab, not a review/diff tab; drop `nvim .` from the arglist',
})
map('n', '<leader>qs', function() require('persistence').load() end, 'Restore session (cwd)')
map('n', '<leader>qS', function() require('persistence').select() end, 'Select session')
map('n', '<leader>qd', function() require('persistence').stop() end, "Don't save session on exit")
map('n', '<leader>qq', '<cmd>qa<cr>', 'Quit all')

map('n', '<Esc>', '<cmd>nohlsearch<cr><Esc>', 'Clear search highlight')
map({ 'n', 'x' }, '<C-s>', '<cmd>silent! update<cr><Esc>', 'Save') -- insert <C-s> stays native signature help
