vim.loader.enable()
if not pcall(require, 'string.buffer') then
  vim.api.nvim_echo({
    {
      (
        'This config needs the official Neovim at ~/.local/bin/nvim, but this is %s (LuaJIT too old).\n'
        .. 'Run `hash -r` or open a new terminal, then start nvim again.'
      ):format(vim.v.progpath),
      'ErrorMsg',
    },
  }, true, {})
  return
end

vim.g.mapleader = ' '
vim.g.maplocalleader = '\\'

local o = vim.o
o.number = true
o.relativenumber = true
o.signcolumn = 'yes'
o.undofile = true
o.ignorecase = true
o.smartcase = true
o.splitright = true
o.splitbelow = true
o.scrolloff = 8
o.mouse = 'a'
o.winborder = 'rounded'
o.laststatus = 3 -- one global statusline; the agent split doesn't get its own
o.timeoutlen = 400
o.updatetime = 250
o.list = true
o.listchars = 'tab:» ,trail:·,nbsp:␣'
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.autoread = true -- 0.13 watches files: agent edits show up in open buffers
o.completeopt = 'menuone,noselect,popup,fuzzy'
o.foldmethod = 'expr'
o.foldlevelstart = 99
o.grepprg = 'rg --vimgrep --smart-case'
o.sessionoptions = 'buffers,curdir,folds,globals,help,winsize' -- no 'terminal': agent sessions live in tmux; globals: bufferline pins
vim.schedule(function() o.clipboard = 'unnamedplus' end) -- WSL: nvim finds win32yank.exe; kitty: OSC 52

vim.g.loaded_nvim_dir_plugin = 1 -- directories open in the snacks explorer
require('vim._core.ui2').enable({ msg = { targets = { default = 'cmd', progress = 'msg' } } }) -- progress (LSP loading) in the small corner window

-- Every plugin, pinned by nvim-pack-lock.json. Update: :packupdate, then :CodeDiff install.
local gh = function(repo) return 'https://github.com/' .. repo end
vim.pack.add({
  { src = gh('rose-pine/neovim'), name = 'rose-pine' },
  -- ui / nav
  { src = gh('folke/snacks.nvim'), version = vim.version.range('2') },
  { src = gh('akinsho/bufferline.nvim'), version = vim.version.range('4') },
  gh('nvim-lualine/lualine.nvim'),
  { src = gh('nvim-mini/mini.nvim'), version = vim.version.range('0.19') },
  { src = gh('folke/which-key.nvim'), version = 'main' }, -- v3.17.0 double-draws the footer border
  gh('folke/persistence.nvim'),
  { src = gh('ThePrimeagen/harpoon'), version = 'harpoon2' },
  gh('MagicDuck/grug-far.nvim'),
  gh('folke/todo-comments.nvim'),
  -- code
  gh('neovim/nvim-lspconfig'),
  gh('mason-org/mason.nvim'),
  { src = gh('saghen/blink.cmp'), version = vim.version.range('1') }, -- tag => prebuilt fuzzy binary
  gh('rafamadriz/friendly-snippets'),
  gh('stevearc/conform.nvim'),
  gh('mfussenegger/nvim-lint'),
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' },
  { src = gh('nvim-treesitter/nvim-treesitter-textobjects'), version = 'main' },
  gh('nvim-treesitter/nvim-treesitter-context'),
  gh('stevearc/overseer.nvim'),
  gh('nvim-lua/plenary.nvim'),
  gh('nvim-neotest/nvim-nio'),
  gh('nvim-neotest/neotest'),
  gh('fredrikaverpil/neotest-golang'),
  gh('mfussenegger/nvim-dap'),
  gh('igorlfs/nvim-dap-view'),
  gh('leoluz/nvim-dap-go'),
  -- git / review
  gh('esmuellert/codediff.nvim'),
  gh('lewis6991/gitsigns.nvim'),
  -- agent
  gh('folke/sidekick.nvim'),
}, { confirm = false })

require('config.ui')
require('config.nav')
require('config.code')
require('config.git')
require('config.agent')
require('config.worktree')
