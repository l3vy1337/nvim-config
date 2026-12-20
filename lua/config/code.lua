-- Writing code: LSP, completion, format, lint, treesitter, editing, tasks, tests, debugging.
local map = function(mode, lhs, rhs, desc, opts)
  vim.keymap.set(mode, lhs, rhs, vim.tbl_extend('force', { desc = desc, silent = true }, opts or {}))
end

---------------------------------------------------------------- LSP
-- nvim has no helm detection; helm_ls only attaches to these filetypes
vim.filetype.add({
  pattern = {
    ['.*/templates/.*%.ya?ml'] = 'helm',
    ['.*/templates/.*%.tpl'] = 'helm',
    ['.*/values.*%.ya?ml'] = 'yaml.helm-values',
  },
})
require('mason').setup() -- :Mason installs servers/formatters/linters and puts mason/bin on PATH

vim.lsp.config('*', { capabilities = require('blink.cmp').get_lsp_capabilities() })
vim.lsp.config('lua_ls', {
  settings = {
    Lua = {
      runtime = { version = 'LuaJIT' },
      workspace = {
        checkThirdParty = false,
        library = { -- plugins that define globals: Snacks, MiniIcons
          vim.env.VIMRUNTIME,
          vim.fn.stdpath('data') .. '/site/pack/core/opt/snacks.nvim',
          vim.fn.stdpath('data') .. '/site/pack/core/opt/mini.nvim',
        },
      },
    },
  },
})
vim.lsp.config('gopls', {
  settings = {
    gopls = {
      gofumpt = true,
      staticcheck = true,
      hints = { parameterNames = true, assignVariableTypes = true, compositeLiteralFields = true },
    },
  },
})
-- Enable a server only when its binary exists: a missing tool means no server, not an error.
-- Server -> binary, because a server whose cmd is a function (jdtls) hides its binary.
for name, bin in pairs({
  gopls = 'gopls', -- Go
  vtsls = 'vtsls', -- JavaScript, TypeScript, React (jsx/tsx)
  clangd = 'clangd', -- Qt C++
  qmlls = 'qmlls', -- Qt QML, ships with Qt
  jdtls = 'jdtls', -- Java, needs Java 21+ to run
  lua_ls = 'lua-language-server', -- this Neovim config
}) do
  if vim.fn.executable(bin) == 1 then vim.lsp.enable(name) end
end

-- gd gr gI gy gD open the picker (lua/config/nav.lua). Native: K hover, gO symbols, i_<C-s> signature
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(ev)
    local m = function(lhs, rhs, desc, mode) map(mode or 'n', lhs, rhs, desc, { buffer = ev.buf }) end
    m('<leader>ca', vim.lsp.buf.code_action, 'Code action', { 'n', 'x' })
    m('<leader>cr', vim.lsp.buf.rename, 'Rename symbol')
    m('<leader>ci', '<cmd>checkhealth vim.lsp<cr>', 'LSP info')
    m('<leader>cR', '<cmd>lsp restart<cr>', 'Restart LSP')
  end,
})

---------------------------------------------------------------- Completion
require('blink.cmp').setup({
  keymap = { preset = 'default' }, -- <C-y> accept, <C-n>/<C-p>, <C-space> menu/docs, <C-e> cancel, <Tab> snippet jump
  completion = { documentation = { auto_show = true, auto_show_delay_ms = 300 } },
  signature = { enabled = true },
  sources = { default = { 'lsp', 'path', 'snippets', 'buffer' } },
  fuzzy = { implementation = 'prefer_rust_with_warning' },
})

---------------------------------------------------------------- Format + lint
-- format_on_save only runs on writes from nvim; agent writes reload via autoread and are never reformatted.
vim.g.autoformat = true
require('conform').setup({
  formatters_by_ft = {
    lua = { 'stylua' },
    go = { 'goimports', 'gofumpt' },
    rust = { 'rustfmt' },
    javascript = { 'prettier' },
    typescript = { 'prettier' },
    javascriptreact = { 'prettier' },
    typescriptreact = { 'prettier' },
    json = { 'prettier' },
    jsonc = { 'prettier' },
    markdown = { 'prettier' },
    yaml = { 'prettier' },
    sh = { 'shfmt' },
    cmake = { 'cmake_format' },
    sql = { 'sqlfluff' },
  }, -- c/cpp/cs/prisma fall back to their LSP
  default_format_opts = { lsp_format = 'fallback' },
  format_on_save = function(buf)
    if vim.g.autoformat and vim.b[buf].autoformat ~= false then return { timeout_ms = 1500 } end
  end,
})
vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"
map({ 'n', 'x' }, '<leader>cf', function() require('conform').format({ async = true }) end, 'Format buffer/selection')
map('n', '<leader>cI', '<cmd>ConformInfo<cr>', 'Formatter info')
Snacks.toggle
  .new({
    name = 'format on save',
    get = function() return vim.g.autoformat end,
    set = function(v) vim.g.autoformat = v end,
  })
  :map('<leader>uf')
Snacks.toggle
  .new({
    name = 'format on save (buffer)',
    get = function() return vim.b.autoformat ~= false end,
    set = function(v) vim.b.autoformat = v end,
  })
  :map('<leader>uF')

local lint = require('lint')
lint.linters_by_ft = { go = { 'golangcilint' }, dockerfile = { 'hadolint' }, markdown = { 'markdownlint-cli2' } }
local function try_lint()
  local names = vim.tbl_filter(function(n)
    local l = lint.linters[n]
    local cmd = type(l) == 'table' and l.cmd or n
    return vim.fn.executable(type(cmd) == 'function' and cmd() or cmd) == 1
  end, lint.linters_by_ft[vim.bo.filetype] or {})
  if #names > 0 then lint.try_lint(names) end
end
-- FileChangedShellPost: also lint files the agent changed
vim.api.nvim_create_autocmd(
  { 'BufReadPost', 'BufWritePost', 'InsertLeave', 'FileChangedShellPost' },
  { callback = try_lint }
)
map('n', '<leader>cl', try_lint, 'Lint buffer')

---------------------------------------------------------------- Treesitter (main branch)
local parsers = {
  'bash',
  'c',
  'cpp',
  'c_sharp',
  'cmake',
  'css',
  'diff',
  'dockerfile',
  'gitcommit',
  'git_rebase',
  'go',
  'gomod',
  'gosum',
  'gowork',
  'helm',
  'html',
  'java',
  'javascript',
  'jsdoc',
  'json',
  'lua',
  'luadoc',
  'make',
  'markdown',
  'markdown_inline',
  'prisma',
  'python',
  'qmljs',
  'query',
  'regex',
  'rust',
  'sql',
  'toml',
  'tsx',
  'typescript',
  'vim',
  'vimdoc',
  'yaml',
}
local ts = require('nvim-treesitter')
local missing = vim.tbl_filter(function(p) return not vim.list_contains(ts.get_installed(), p) end, parsers)
if #missing > 0 then ts.install(missing) end -- async; startup never waits
vim.api.nvim_create_autocmd('PackChanged', { -- rebuild parsers after :packupdate moves nvim-treesitter
  callback = function(ev)
    if ev.data.spec.name == 'nvim-treesitter' and ev.data.kind == 'update' then
      vim.schedule(function() vim.cmd('TSUpdate') end)
    end
  end,
})
vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    if not pcall(vim.treesitter.start, ev.buf) then return end
    vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
    local lang = vim.treesitter.language.get_lang(vim.bo[ev.buf].filetype)
    if lang and vim.treesitter.query.get(lang, 'indents') then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})
require('treesitter-context').setup({ max_lines = 3, multiline_threshold = 1 })
map(
  'n',
  '[x',
  function() require('treesitter-context').go_to_context(vim.v.count1) end,
  'Jump to context (scope start)'
)

-- ]f [f function, ]c [c class, ]a [a argument (capital = end). In diff windows ]c/[c stay native (next change).
require('nvim-treesitter-textobjects').setup({ move = { set_jumps = true } })
local mv = require('nvim-treesitter-textobjects.move')
for key, name in pairs({ f = 'function', c = 'class', a = 'argument' }) do
  local q = key == 'a' and '@parameter.inner' or ('@' .. name .. '.outer')
  local function jump(fn, native)
    return function()
      if native and vim.wo.diff then return vim.cmd.normal({ native, bang = true }) end
      mv[fn](q, 'textobjects')
    end
  end
  map({ 'n', 'x', 'o' }, ']' .. key, jump('goto_next_start', key == 'c' and ']c'), 'Next ' .. name .. ' start')
  map({ 'n', 'x', 'o' }, '[' .. key, jump('goto_previous_start', key == 'c' and '[c'), 'Prev ' .. name .. ' start')
  map({ 'n', 'x', 'o' }, ']' .. key:upper(), jump('goto_next_end'), 'Next ' .. name .. ' end')
  map({ 'n', 'x', 'o' }, '[' .. key:upper(), jump('goto_previous_end'), 'Prev ' .. name .. ' end')
end

---------------------------------------------------------------- Editing
local ai = require('mini.ai')
ai.setup({
  n_lines = 500,
  custom_textobjects = { -- built-in: a argument, q quote, b bracket, t tag
    f = ai.gen_spec.treesitter({ a = '@function.outer', i = '@function.inner' }),
    c = ai.gen_spec.treesitter({ a = '@class.outer', i = '@class.inner' }),
    o = ai.gen_spec.treesitter({
      a = { '@block.outer', '@conditional.outer', '@loop.outer' },
      i = { '@block.inner', '@conditional.inner', '@loop.inner' },
    }),
  },
  -- keep native v_an/v_in (treesitter node select) and v_al/v_il
  mappings = { around_next = '', inside_next = '', around_last = '', inside_last = '' },
})
require('mini.surround').setup({ -- gs prefix: s, S and c stay native
  mappings = {
    add = 'gsa',
    delete = 'gsd',
    replace = 'gsr',
    find = 'gsf',
    find_left = 'gsF',
    highlight = 'gsh',
    update_n_lines = 'gsn',
    suffix_last = '',
    suffix_next = '',
  }, -- no gsdn/gsdl variants: keeps gsd instant
})
require('mini.pairs').setup({ modes = { insert = true, command = false, terminal = false } })

---------------------------------------------------------------- Run / tasks
local overseer = require('overseer')
overseer.setup({})
map('n', '<leader>rr', '<cmd>OverseerRun<cr>', 'Run task (pick template)')
map('n', '<leader>rt', '<cmd>OverseerToggle<cr>', 'Task list')
map('n', '<leader>ra', '<cmd>OverseerTaskAction<cr>', 'Task action')
map('n', '<leader>rl', function()
  local last = overseer.list_tasks({ recent_first = true })[1]
  if last then
    overseer.run_action(last, 'restart')
  else
    vim.cmd('OverseerRun')
  end
end, 'Rerun last task')
map('n', '<leader>rs', function()
  vim.ui.input({ prompt = 'Shell: ' }, function(cmd)
    if not cmd or cmd == '' then return end
    overseer
      .new_task({
        cmd = cmd,
        components = { 'default', { 'on_output_quickfix', items_only = true, open_on_exit = 'failure' } },
      })
      :start()
  end)
end, 'Run shell command (failures -> quickfix)')
map('n', '<leader>rm', '<cmd>make<cr>', ':make -> quickfix')

---------------------------------------------------------------- Tests
local neotest = require('neotest')
neotest.setup({
  adapters = { require('neotest-golang')({}) },
  output = { open_on_run = false },
  quickfix = { open = false },
})
map('n', '<leader>tr', function() neotest.run.run() end, 'Run nearest test')
map('n', '<leader>tt', function() neotest.run.run(vim.fn.expand('%')) end, 'Run file tests')
map('n', '<leader>tT', function() neotest.run.run(vim.uv.cwd()) end, 'Run all tests (cwd)')
map('n', '<leader>tl', function() neotest.run.run_last() end, 'Rerun last test')
map('n', '<leader>td', function() neotest.run.run({ strategy = 'dap' }) end, 'Debug nearest test')
map('n', '<leader>ts', function() neotest.summary.toggle() end, 'Test summary tree')
map('n', '<leader>to', function() neotest.output.open({ enter = true, auto_close = true }) end, 'Test output (float)')
map('n', '<leader>tO', function() neotest.output_panel.toggle() end, 'Test output panel')
map('n', '<leader>tw', function() neotest.watch.toggle(vim.fn.expand('%')) end, 'Watch file tests')
map('n', '<leader>tS', function() neotest.run.stop() end, 'Stop tests')
-- ]t/[t are todo comments, as in LazyVim (lua/config/nav.lua)
map('n', ']T', function() neotest.jump.next({ status = 'failed' }) end, 'Next failed test')
map('n', '[T', function() neotest.jump.prev({ status = 'failed' }) end, 'Prev failed test')

---------------------------------------------------------------- Debug
local dap = require('dap')
require('dap-view').setup({ auto_toggle = true })
require('dap-go').setup()
dap.adapters.codelldb = { type = 'executable', command = 'codelldb' } -- rust/c/cpp, from :Mason
for _, ft in ipairs({ 'rust', 'c', 'cpp' }) do
  dap.configurations[ft] = {
    {
      name = 'Launch',
      type = 'codelldb',
      request = 'launch',
      cwd = '${workspaceFolder}',
      program = function() return vim.fn.input('Executable: ', vim.fn.getcwd() .. '/', 'file') end,
    },
  }
end
map('n', '<leader>db', dap.toggle_breakpoint, 'Toggle breakpoint')
map('n', '<leader>dB', function() dap.set_breakpoint(vim.fn.input('Condition: ')) end, 'Conditional breakpoint')
map('n', '<leader>dc', dap.continue, 'Continue / start')
map('n', '<leader>dC', dap.run_to_cursor, 'Run to cursor')
map('n', '<leader>di', dap.step_into, 'Step into')
map('n', '<leader>do', dap.step_over, 'Step over')
map('n', '<leader>dO', dap.step_out, 'Step out')
map('n', '<leader>dl', dap.run_last, 'Run last debug config')
map('n', '<leader>dt', dap.terminate, 'Terminate')
map('n', '<leader>dv', '<cmd>DapViewToggle<cr>', 'Toggle debug view')
map({ 'n', 'x' }, '<leader>dw', '<cmd>DapViewWatch<cr>', 'Watch expression')
map('n', '<leader>de', function() require('dap.ui.widgets').hover() end, 'Eval under cursor')

return { parsers = parsers }
