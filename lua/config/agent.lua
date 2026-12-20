-- The agent CLI (Grok, Claude Code, ...) in a split, run exactly as you would run it in a shell.
-- Agent-agnostic on purpose: what the agent changes reaches you through git and the file watcher
-- (lua/config/git.lua), not a vendor IDE protocol.
local M = {}
local map = function(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { desc = desc }) end

require('sidekick').setup({
  nes = { enabled = false }, -- Copilot next-edit suggestions; not used
  cli = {
    win = {
      layout = 'right',
      split = { width = 90 },
      -- in the agent: <C-f> picks a file to mention. Buffers stay off: Claude uses <C-b> to background a task.
      keys = { buffers = false },
    },
    -- inside tmux the agent runs in its own tmux session: close nvim and it keeps working
    mux = { enabled = vim.env.TMUX ~= nil, backend = 'tmux', create = 'terminal' },
  },
})

local cli = function() return require('sidekick.cli') end

-- Default agent: vim.g.agent, else $NVIM_AGENT, else the first one installed.
function M.default_agent()
  local name = vim.g.agent or vim.env.NVIM_AGENT
  if name and name ~= '' then return name end
  for _, n in ipairs({ 'grok', 'claude' }) do
    if vim.fn.executable(n) == 1 then return n end
  end
end

-- Show/hide the default agent for this project: reattach to its session in this cwd, else start one.
local function toggle_agent()
  local name = M.default_agent()
  if not name then
    return vim.notify('No agent CLI found: install grok or claude, or set vim.g.agent', vim.log.levels.WARN)
  end
  local State = require('sidekick.cli.state')
  if #State.get({ name = name, cwd = true }) > 0 then
    return cli().toggle({ name = name, focus = true, filter = { cwd = true } })
  end
  for _, st in ipairs(State.get({ name = name })) do
    if not st.session then
      if not st.installed then
        return vim.notify(name .. ' is not installed (<leader>as picks another agent)', vim.log.levels.WARN)
      end
      return State.attach(st, { show = true, focus = true })
    end
  end
  vim.notify('Unknown agent ' .. name, vim.log.levels.WARN)
end

-- Send to this tab's agent (each worktree tab has its own); start the default agent if none runs here.
local function send(opts)
  if #require('sidekick.cli.state').get({ cwd = true }) == 0 then toggle_agent() end
  cli().send(vim.tbl_extend('force', opts, { filter = { cwd = true } }))
end

-- Review comment: "@file#L3-7 <comment>" to the agent. Works from the codediff review tab too.
local function review_comment()
  local _, text = cli().render('{this}') -- render while the selection is still active
  vim.api.nvim_feedkeys(vim.keycode('<Esc>'), 'nx', false)
  vim.ui.input({ prompt = 'Comment for agent: ' }, function(msg)
    if not msg or msg == '' or not text then return end
    if #text == 1 then
      table.insert(text[1], { ' ' .. msg })
    else
      table.insert(text, { { msg } })
    end
    send({ text = text })
  end)
end

map('n', '<leader>aa', toggle_agent, 'Agent: show/hide (starts it for this project)')
map({ 'n', 't', 'i', 'x' }, '<C-.>', function() cli().focus() end, 'Agent: focus/unfocus')
map('n', '<leader>as', function() cli().select({ filter = { installed = true } }) end, 'Pick agent / session')
map('n', '<leader>aq', function() cli().close() end, 'Detach agent (keeps running in tmux)')
map({ 'n', 'x' }, '<leader>at', function() send({ msg = '{this}' }) end, 'Send this (@file#L or selection range)')
map({ 'n', 'x' }, '<leader>ar', review_comment, 'Review comment on line/selection')
map('x', '<leader>av', function() send({ msg = '{selection}' }) end, 'Send selected text')
map('n', '<leader>af', function() send({ msg = '{file}' }) end, 'Send file')
map('n', '<leader>ab', function() send({ msg = '{buffers}' }) end, 'Send open buffers')
map('n', '<leader>ax', function() send({ msg = '{diagnostics}' }) end, 'Send diagnostics (file)')
map('n', '<leader>aX', function() send({ msg = '{diagnostics_all}' }) end, 'Send diagnostics (all)')
map('n', '<leader>aQ', function() send({ msg = '{quickfix}' }) end, 'Send quickfix (test/build failures)')
map({ 'n', 'x' }, '<leader>ap', function() cli().prompt() end, 'Prompt library (explain/fix/tests/review)')

return M
