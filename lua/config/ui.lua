-- Look and discoverability: colorscheme, snacks (picker, explorer, notifier, dashboard, ...),
-- statusline, buffer tabs, which-key, <Space>u toggles.
require('rose-pine').setup({ variant = 'moon', styles = { italic = false } })
vim.cmd.colorscheme('rose-pine')

require('mini.icons').setup()
MiniIcons.mock_nvim_web_devicons() -- bufferline/lualine/which-key get icons from mini.icons

local function key(k, icon, desc, action) return { key = k, icon = icon, desc = desc, action = action } end
require('snacks').setup({
  bigfile = { enabled = true },
  dashboard = {
    enabled = true,
    preset = {
      keys = {
        key('f', '\u{f15b} ', 'Find file', function() Snacks.picker.smart({ filter = { cwd = true } }) end),
        key('r', '\u{f1da} ', 'Recent files (here)', function() Snacks.picker.recent({ filter = { cwd = true } }) end),
        key('g', '\u{f002} ', 'Grep', function() Snacks.picker.grep() end),
        key('a', '\u{f120} ', 'Agent (this project)', '<leader>aa'),
        key('d', '\u{f440} ', 'Review changes', '<leader>gd'),
        { key = 's', icon = '\u{f021} ', desc = 'Restore session', section = 'session' },
        key('p', '\u{f07b} ', 'Projects', function() Snacks.picker.projects() end),
        key('c', '\u{f013} ', 'Config', function() Snacks.picker.files({ cwd = vim.fn.stdpath('config') }) end),
        key('q', '\u{f426} ', 'Quit', ':qa'),
      },
    },
    sections = {
      { section = 'header' },
      { section = 'keys', gap = 1, padding = 1 },
      { icon = '\u{f1da} ', title = 'Recent files', section = 'recent_files', cwd = true, indent = 2, padding = 1 },
      { icon = '\u{f07b} ', title = 'Projects', section = 'projects', indent = 2, padding = 1 },
    },
  },
  explorer = { enabled = true }, -- also opens for `nvim <dir>` and :e <dir>
  indent = { enabled = true },
  input = { enabled = true },
  notifier = { enabled = true },
  picker = {
    enabled = true,
    ui_select = true,
    -- `nvim .` and v:oldfiles leave directories in the recent list: keep them out of recent and smart
    sources = (function()
      local no_dirs = { filter = function(item) return not (item.file and vim.fn.isdirectory(item.file) == 1) end }
      return { recent = { filter = no_dirs }, smart = { filter = no_dirs } }
    end)(),
  },
  scope = { enabled = true },
  statuscolumn = { enabled = true },
  words = { enabled = true },
})

---------------------------------------------------------------- Statusline
local function agent_status()
  local n = #require('sidekick.status').cli()
  return n > 0 and ('\u{f120} ' .. n) or ''
end
require('lualine').setup({
  options = {
    theme = 'rose-pine',
    globalstatus = true,
    component_separators = '',
    section_separators = { left = '', right = '' },
    disabled_filetypes = { statusline = { 'snacks_dashboard' } },
  },
  sections = {
    lualine_a = { 'mode' },
    lualine_b = { 'branch' },
    lualine_c = {
      { 'filetype', icon_only = true, separator = '', padding = { left = 1, right = 0 } },
      {
        'filename',
        path = 1,
        symbols = { modified = ' ●', readonly = ' \u{f023}', unnamed = '' },
        fmt = function(name) return vim.b.sidekick_cli and ('agent: ' .. vim.b.sidekick_cli.name) or name end,
      },
      'diagnostics',
    },
    lualine_x = {
      { agent_status, color = 'Special' },
      { 'lsp_status', icon = '\u{f085}' },
      {
        'diff',
        source = function()
          local g = vim.b.gitsigns_status_dict
          return g and { added = g.added, modified = g.changed, removed = g.removed }
        end,
      },
    },
    lualine_y = { 'progress', 'location' },
    lualine_z = {
      { function() return '\u{e725} ' .. vim.t.worktree end, cond = function() return vim.t.worktree ~= nil end },
    },
  },
  extensions = { 'quickfix', 'man' },
})

---------------------------------------------------------------- Buffer tabs
require('bufferline').setup({
  options = {
    style_preset = require('bufferline').style_preset.no_italic,
    close_command = function(n) Snacks.bufdelete(n) end,
    right_mouse_command = function(n) Snacks.bufdelete(n) end,
    diagnostics = 'nvim_lsp',
    diagnostics_indicator = function(_, _, diag)
      return vim.trim(
        (diag.error and '\u{f057} ' .. diag.error .. ' ' or '') .. (diag.warning and '\u{f071} ' .. diag.warning or '')
      )
    end,
    always_show_bufferline = false,
    -- no quickfix, terminal or directory tabs. With several tabs (one per worktree task), each tab
    -- lists only the files under its own cwd, plus the file you are in.
    custom_filter = function(buf)
      local name = vim.api.nvim_buf_get_name(buf)
      if vim.bo[buf].buftype ~= '' or vim.fn.isdirectory(name) == 1 then return false end
      if #vim.api.nvim_list_tabpages() == 1 or buf == vim.api.nvim_get_current_buf() then return true end
      return vim.startswith(name, vim.fn.getcwd() .. '/')
    end,
    offsets = { { filetype = 'snacks_layout_box', separator = true } },
  },
  highlights = (function() -- the active buffer marker and the active tab, visible on rose-pine moon
    local p = require('rose-pine.palette')
    return {
      indicator_selected = { fg = p.iris },
      tab_selected = { fg = p.text, bg = p.overlay, bold = true },
      tab = { fg = p.muted },
    }
  end)(),
})

---------------------------------------------------------------- which-key + toggles
local wk = require('which-key')
wk.setup({ preset = 'helix', delay = 300 })
wk.add({
  { '<leader>a', group = 'agent' },
  { '<leader>b', group = 'buffers' },
  { '<leader>c', group = 'code' },
  { '<leader>d', group = 'debug' },
  { '<leader>f', group = 'find/files' },
  { '<leader>g', group = 'git/review' },
  { '<leader>gh', group = 'hunks' },
  { '<leader>q', group = 'session/quit' },
  { '<leader>r', group = 'run/tasks' },
  { '<leader>s', group = 'search' },
  { '<leader>t', group = 'test' },
  { '<leader>u', group = 'toggles' },
  { '<leader>x', group = 'diagnostics/quickfix' },
  { 'gs', group = 'surround' },
})

-- Snacks toggles name what pressing them does in which-key ("Enable wrap" / "Disable wrap")
local T = Snacks.toggle
T.option('wrap', { name = 'wrap' }):map('<leader>uw')
T.option('relativenumber', { name = 'relative numbers' }):map('<leader>ur')
T.option('spell', { name = 'spell' }):map('<leader>us')
T.diagnostics():map('<leader>ud')
T.new({
  name = 'diagnostic virtual lines',
  get = function() return vim.diagnostic.config().virtual_lines ~= false end,
  set = function(v) vim.diagnostic.config({ virtual_lines = v and { current_line = true } or false }) end,
}):map('<leader>uv')
T.inlay_hints():map('<leader>uh')
T.indent():map('<leader>ug')
T.zoom():map('<leader>uZ'):map('<C-w>m') -- <C-w>m: so <Space>w m zooms from window mode
vim.keymap.set('n', '<leader>uu', function()
  vim.cmd.packadd('nvim.undotree')
  require('undotree').open()
end, { desc = 'Undotree' })

vim.diagnostic.config({
  severity_sort = true,
  virtual_text = { spacing = 2 },
  virtual_lines = false,
  float = { source = true },
})

vim.api.nvim_create_autocmd({ 'TextYankPost', 'TextPutPost' }, { callback = function() vim.hl.hl_op() end })

-- LSP progress -> native progress messages: ui2 message line, lualine's lsp_status
-- and the terminal's taskbar progress (OSC 9;4).
vim.api.nvim_create_autocmd('LspProgress', {
  callback = function(ev)
    local value = ev.data.params.value
    if type(value) ~= 'table' then return end
    vim.api.nvim_echo({ { value.message or 'done' } }, false, {
      id = 'lsp.' .. ev.data.params.token,
      kind = 'progress',
      source = 'vim.lsp', -- required (E5108 without it)
      title = value.title,
      status = value.kind ~= 'end' and 'running' or 'success',
      percent = value.percentage,
    })
  end,
})
