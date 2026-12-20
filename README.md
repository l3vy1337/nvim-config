# nvim

A Neovim 0.13 config for working with an AI coding agent: Grok CLI at work, Claude Code at home, or any other CLI agent. You steer the agent, watch what it changes, review and approve hunk by hunk, test, debug, and commit from one editor.

You don't need to memorize the keymaps. Press `<Space>` and wait: which-key shows every group and key with a description. `<Space>?` searches all keymaps by key or by description. The dashboard on start lists the keys you need first.

## Layout

| File                      | Owns                                                                                                                               |
| ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `init.lua`                | options, and the one `vim.pack.add()` that lists every plugin                                                                      |
| `lua/config/ui.lua`       | colorscheme, snacks (picker, explorer, notifier, dashboard, indent, words), lualine, bufferline, which-key, `<Space>u` toggles     |
| `lua/config/nav.lua`      | picker and explorer keys, LSP pickers, buffers, harpoon, search and replace (grug-far), todo comments, windows, quickfix, sessions |
| `lua/config/code.lua`     | LSP, completion, format, lint, treesitter, editing, tasks, tests, debug                                                            |
| `lua/config/git.lua`      | live review tab (codediff), hunks (gitsigns), lazygit, checkpoints, the "agent changed files" notice                               |
| `lua/config/agent.lua`    | the agent split (sidekick) and the keys that send context to it                                                                    |
| `lua/config/worktree.lua` | one task per git worktree: the branch you name, a tab and an agent; push guard, push with the merge request link, cleanup          |

## Why it is built this way

- **Agent-agnostic.** The agent runs in a split exactly as you would run it in a shell. What it changes reaches you through the file watcher and git, so the review loop is the same for Grok, Claude, Codex, or anything else. Claude Code's IDE protocol (claudecode.nvim, a diff per edit) was left out on purpose: Grok has no equivalent, and one loop for every agent beats two.
- **Pinned.** `vim.pack` installs the exact revisions in `nvim-pack-lock.json`. Nothing changes until you run `:packupdate`, read the changes, and confirm. Keep the lockfile in git. After `:packupdate`, run `:CodeDiff install`.
- **LazyVim-style navigation.** snacks.nvim gives the picker, file explorer, notifications, dashboard, lazygit, and indent guides. bufferline shows open buffers as tabs, lualine is the statusline. Native Neovim is kept where it is as good: LSP client, completion menu (blink), the `ui2` command line and messages, undotree, file watching, diagnostics, `:make`.
- **Neovim binary.** This machine uses the official stable build at `~/.local/bin/nvim` (0.13.0, with a current LuaJIT). It supersedes the old Ubuntu PPA nightly at `/usr/bin/nvim`, whose LuaJIT crashed the snacks picker. Keep `~/.local/bin` ahead of `/usr/bin` in `PATH`.

## First start

1. Install `git`, `rg`, `fd` (8.4 or newer), `gcc`, the `tree-sitter` CLI, `lazygit`, and `tmux`. Use a Nerd Font in the terminal.
2. Start `nvim`. The first start clones the plugins (about 20 s). Then the treesitter parsers compile in the background (about 2 min). The editor works while they build.
3. Run `:CodeDiff install` once.
4. Run `:Mason` to install language servers, formatters, linters, and debuggers. A server starts only when its binary is on `PATH`. The server list is in `lua/config/code.lua`.

## The agentic loop

1. **Start the agent.** In a project, press `<Space>aa`. It opens the default agent in a split on the right, or shows and hides it if it is already running. The default is `vim.g.agent`, else `$NVIM_AGENT`, else the first installed of `grok` and `claude`. `<Space>as` picks any installed agent or running session. Inside tmux, the agent runs in its own tmux session: quit Neovim and it keeps working, and `<Space>aa` reattaches.
2. **Move around.** `<C-h>` `<C-j>` `<C-k>` `<C-l>` move between the explorer, your code, and the agent, from normal mode and from inside the agent. `<C-.>` jumps into the agent and back. Between files: `<S-h>` `<S-l>` walk the buffer tabs, `<Space>bb` flips to the last file, `<Space>H` pins a file to harpoon and `<Space>1` to `<Space>9` jump to the pinned files.
3. **Give it context.** `<Space>at` sends the cursor position or the selected lines. sidekick writes the location the way each agent reads it: `@file#L3-7` for Claude, `@file :L3-L7` for Grok and the others. `<Space>af` sends the file, `<Space>ax` the file's diagnostics, `<Space>aQ` the quickfix list (test and build failures). `<Space>ap` opens a prompt library (explain, fix, write tests, review). Inside the agent, `<C-f>` picks a file to mention.
4. **Watch it work.** Open buffers reload when the agent writes them, and a notification lists the changed files: _Agent changed 3 files: `<Space>gd` to review_. New files appear in the explorer (`<Space>e`) by themselves. `<Space>fm` lists every changed and new file with its diff.
5. **Review live.** `<Space>gd` opens the review tab. The left panel lists **Changes** (not reviewed) and **Staged Changes** (approved). The list and the open diff refresh while the agent keeps writing. Walk the hunks with `]c` and `[c`, across files.
6. **Approve or reject per hunk.** Staging is approval. `<Space>ghs` stages the hunk, `<Space>ghr` discards it, `<Space>ghu` unstages it, `-` stages the whole file. The same `<Space>ghs` and `<Space>ghr` work in a normal buffer through gitsigns (LazyVim's `<Space>gh` hunk keys). `q` closes the review tab.
7. **Send review comments back.** Select the lines, press `<Space>ar`, and type your comment. The agent gets the location and your comment, such as `@file#L3-7 your comment` in Claude.
8. **Test.** `<Space>tr` runs the nearest test, `<Space>tt` the file. `<Space>rr` runs a task from a template (npm, cargo, make, just, VS Code tasks), `<Space>rs` any shell command. Failures go to the quickfix list.
9. **Commit.** `<Space>gD` shows what you staged. `<Space>gg` opens lazygit to commit, amend, rebase, or push.

If you would rather not stage while you review, press `<Space>gc` after a review pass to save a checkpoint. Later, `<Space>gn` shows only what changed since that checkpoint, new files included. Checkpoints are refs under `refs/worktree/agent/`, which git keeps private to each worktree, so every agent worktree has its own checkpoint. They don't touch `HEAD`, the index, or the stash.

### Agent permission modes

Let the agent write files without asking for each edit (Claude: auto or accept-edits mode, `shift+tab`; Grok: its own auto-approve setting). You review in steps 4 to 6 instead, with the whole change in view, and you can reject any hunk. If you want to approve each edit before it lands, use the agent's own manual mode: it asks in its pane, and the review tab still shows the result.

## One task per worktree

`<Space>Wn` asks for a branch name, a base, and an optional first prompt for the agent.

- **The name is yours.** Type the full branch name your team uses, such as `feature/PROJ-123-short-desc`. Nothing is added to it. It must be a valid git branch name that doesn't exist locally yet.
- **The base is the newest main.** The default is the remote's default branch (`origin/main`, from `origin/HEAD`). git fetches it first, then creates the branch with `--no-track`, so the branch never tracks `main`.
- **Its own folder, tab, and agent.** The worktree goes to `<repo>.worktrees/feature-PROJ-123-short-desc`, next to the repository. A new tab opens there with its own agent.
- **The agent can't push.** Every remote gets a dead push URL in that worktree's own config (`git config --worktree`). Your main checkout is not affected.

The flow:

1. `<Space>Wn` and name the branch. The agent works in its worktree.
2. Review live with `<Space>gd`, then the whole branch against its base with `<Space>Wr`. Commit.
3. `<Space>Wp` asks first, then runs `git push -u origin <branch>` and offers to open the merge request link that GitLab prints (or GitHub's pull request link). The guard stays off for that worktree afterward, so review fixes can be pushed.
4. After the merge request is merged, `<Space>Wd` removes the worktree and the branch. After a squash merge, `git branch -d` refuses, and it asks before `-D`. It offers to delete the remote branch only if the branch still exists there. The default is No.

Nothing in this config merges branches locally. The guard stops accidents, not intent: a push to an explicit URL bypasses it. Deny `git push` in the agent's own permission settings as a second layer. `docs/masterclass.md` (section 3) walks through every step.

## Grok on kitty (work)

- `<Space>aa` starts `grok` when it is installed (or set `vim.g.agent = 'grok'`). `:checkhealth sidekick` lists which agents are installed.
- kitty is not a session backend. If you run tmux inside kitty, agent sessions persist as described above. Without tmux, the agent ends when Neovim quits. Use the agent's own session resume.
- Clipboard: on kitty, Neovim uses OSC 52. On WSL, Neovim finds `win32yank.exe` by itself.

## Keymaps

Leader is `<Space>`. which-key shows all of these, and `<Space>?` searches them. The tables are a reference.

### Top level

| Key                       | Action                                                                                                                   |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| `<Space><Space>`          | find a file: open buffers, recent files, project files, ranked by use                                                    |
| `<Space>/`                | grep the project (live)                                                                                                  |
| `<Space>,`                | buffers                                                                                                                  |
| `<Space>e`                | file explorer sidebar at the project root (`a` add, `r` rename, `d` delete, `m` move, `c` copy, `H` hidden, `I` ignored) |
| `<Space>E`                | file explorer at this file's directory                                                                                   |
| `-`                       | reveal this file in the explorer and move the cursor there                                                               |
| `<Space>H`, `<Space>h`    | add this file to harpoon, harpoon menu (reorder or delete with normal editing, `<CR>` opens)                             |
| `<Space>1` ... `<Space>9` | jump to harpoon file 1 to 9 (one list per project and per worktree)                                                      |
| `<Space>n`                | notification history                                                                                                     |
| `<Space>'`                | resume the last picker                                                                                                   |
| `<Space>?`                | search keymaps                                                                                                           |
| `<Space>:`                | command history                                                                                                          |
| `<C-s>`                   | save (normal and visual mode; insert mode keeps signature help)                                                          |
| `<S-h>`, `<S-l>`          | previous, next buffer tab                                                                                                |
| ``<Space>` ``             | switch to the other buffer (same as `<Space>bb`)                                                                         |
| `]]`, `[[`                | next, previous reference of the word under the cursor                                                                    |

In a picker: type to filter, `<C-j>`/`<C-k>` or arrows move, `<CR>` opens, `<C-v>`/`<C-s>` open in a split, `<Tab>` marks, `<C-q>` sends to quickfix, `<A-p>` toggles the preview. `<Esc>` then `?` lists all picker keys.

`nvim .` opens the explorer beside the dashboard, rooted at the project even from a subdirectory. `:q` in the last file closes the explorer too and quits.

### Windows

| Key                                        | Action                                                                                                  |
| ------------------------------------------ | ------------------------------------------------------------------------------------------------------- |
| `<C-h>` `<C-j>` `<C-k>` `<C-l>`            | move between windows (also from inside the agent)                                                       |
| `<C-Up>` `<C-Down>` `<C-Left>` `<C-Right>` | resize the window by 2                                                                                  |
| `<Space>-`, `<Space>\|`                    | split below, split right                                                                                |
| `<Space>w`                                 | window mode: every `<C-w>` key with a description, and keys repeat (`>` `>` `>`, `+` `+`) until `<Esc>` |
| `<C-w>m`, `<Space>uZ`                      | zoom the window (toggle). In window mode, `m`.                                                          |

### `<Space>a` agent

| Key        | Action                                                                               |
| ---------- | ------------------------------------------------------------------------------------ |
| `aa`       | show or hide the default agent (starts it for this project)                          |
| `as`       | pick any installed agent or running session                                          |
| `aq`       | detach (the agent keeps running in tmux)                                             |
| `at`       | send this position or selection (`@file#L3-7` for Claude, `@file :L3-L7` for others) |
| `ar`       | review comment on the line or selection                                              |
| `av`       | send the selected text                                                               |
| `af`, `ab` | send the file, send all open buffers                                                 |
| `ax`, `aX` | send diagnostics for the file, for all files                                         |
| `aQ`       | send the quickfix list (test and build failures)                                     |
| `ap`       | prompt library                                                                       |
| `<C-.>`    | focus or unfocus the agent                                                           |

In the agent split: `<C-h>` goes back to the code, `<C-f>` picks a file to mention, `<C-q>` enters normal mode, and `q` (normal mode) hides the split.

### `<Space>W` worktree tasks

| Key  | Action                                                                    |
| ---- | ------------------------------------------------------------------------- |
| `Wn` | new task: the branch you name, a worktree, a tab, an agent                |
| `Ww` | pick a task (`<CR>` open, `<C-e>` review, `<C-o>` push, `<C-x>` remove)   |
| `Wr` | review the task branch against its base                                   |
| `Wp` | push the branch and offer the merge request link (asks first)             |
| `Wd` | remove the worktree, then the branch (asks at each step, after the merge) |

### `<Space>g` git and review

| Key          | Action                                                       |
| ------------ | ------------------------------------------------------------ |
| `gd`         | live review tab: all changes                                 |
| `gD`         | review tab: staged (approved) changes                        |
| `gH`         | review tab: everything against `HEAD`                        |
| `gm`         | review tab: this branch against the default branch (PR view) |
| `gc`, `gn`   | save a checkpoint, review what changed since the checkpoint  |
| `ghs`, `ghr` | stage, discard the hunk (or the selected lines)              |
| `ghu`        | undo the last stage; in the review tab, unstage the hunk     |
| `ghS`, `ghR` | stage, reset the whole file                                  |
| `ghp`        | preview the hunk inline                                      |
| `ghb`, `ghB` | blame the line, blame the file                               |
| `ghd`, `ghD` | diff the file against the index, against the last commit     |
| `ghl`        | list the unstaged hunks (picker)                             |
| `gs`, `gS`   | git status picker, git stash picker                          |
| `gw`         | toggle word diff                                             |
| `gf`         | history of the file (or the selected lines)                  |
| `gl`         | repository log                                               |
| `gg`, `gL`   | lazygit, lazygit log for the file                            |
| `]h`, `[h`   | next hunk, previous hunk                                     |
| `ih`         | hunk text object                                             |

Inside the review tab, codediff adds its own keys: `]c` `[c` hunks (across files), `]f` `[f` files, `-` stage the file, `S` and `U` stage and unstage all, `X` discard the file, `R` refresh, `t` inline or side-by-side, `gc` compact view, `q` close. Press `g?` for the full list. These keys work only in the review tab.

### `<Space>c` code and LSP

| Key                          | Action                                                                                                                                    |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| `gd`, `gr`, `gI`, `gy`, `gD` | definition, references, implementation, type definition, declaration (picker with preview; jumps straight there when there is one result) |
| `K`                          | hover                                                                                                                                     |
| `ca`, `cr`                   | code action, rename                                                                                                                       |
| `cf`                         | format the buffer or selection                                                                                                            |
| `cl`                         | lint now                                                                                                                                  |
| `ci`, `cI`                   | LSP info, formatter info                                                                                                                  |
| `cR`                         | restart LSP                                                                                                                               |

### `<Space>t` test, `<Space>r` run, `<Space>d` debug

| Key              | Action                                                                              |
| ---------------- | ----------------------------------------------------------------------------------- |
| `tr`, `tt`, `tT` | run the nearest test, the file, all tests                                           |
| `tl`             | rerun the last test                                                                 |
| `td`             | debug the nearest test                                                              |
| `ts`, `to`, `tO` | summary tree, output float, output panel                                            |
| `tw`, `tS`       | watch the file, stop                                                                |
| `]T`, `[T`       | next failed test, previous failed test (`]t` `[t` are todo comments, as in LazyVim) |
| `rr`             | run a task from a template                                                          |
| `rs`             | run a shell command (failures go to quickfix)                                       |
| `rl`, `rt`, `ra` | rerun the last task, task list, task action                                         |
| `rm`             | `:make`                                                                             |
| `db`, `dB`       | breakpoint, conditional breakpoint                                                  |
| `dc`, `dC`       | continue or start, run to the cursor                                                |
| `di`, `do`, `dO` | step into, step over, step out                                                      |
| `dl`, `dt`       | run the last configuration, terminate                                               |
| `dv`, `dw`, `de` | debug view, watch expression, evaluate under the cursor                             |

Tests use neotest with the Go adapter. For other languages, run the test command as a task (`<Space>rr` or `<Space>rs`).

### `<Space>f` find, `<Space>s` search, `<Space>b` buffers, `<Space>x` diagnostics

| Key                                | Action                                                                                   |
| ---------------------------------- | ---------------------------------------------------------------------------------------- |
| `ff`, `fF`, `fg`                   | files, files (same as `ff` here: the cwd is the project root), git-tracked files         |
| `fb`                               | buffers                                                                                  |
| `fe`, `fE`                         | explorer at the project root, at this file's directory                                   |
| `fm`                               | changed and new files (git status, with the diff as preview)                             |
| `fr`, `fR`                         | recent files everywhere, in the cwd                                                      |
| `fp`, `fc`                         | projects, config files                                                                   |
| `fn`, `fy`                         | new file, copy the relative path                                                         |
| `sg`, `sw`, `sb`, `sB`             | grep, grep the word or selection, lines in the buffer, grep open buffers                 |
| `sr`                               | search and replace across files (grug-far; in visual mode, the selection)                |
| `st`, `sT`                         | todo comments, only TODO/FIX/FIXME                                                       |
| `sd`, `sD`                         | diagnostics in the workspace, in the buffer                                              |
| `ss`, `sS`                         | symbols in the buffer, in the workspace                                                  |
| `sh`, `sk`, `sc`, `sC`             | help, keymaps, command history, commands                                                 |
| `sq`, `sl`, `sm`, `sj`, `su`, `s"` | quickfix, location list, marks, jumps, undo history, registers                           |
| `s/`, `sa`, `sH`, `si`, `sM`       | search history, autocmds, highlights, icons, man pages                                   |
| `sn`, `sR`                         | notifications, resume                                                                    |
| `bd`, `bD`, `bo`                   | delete the buffer (keep the window), delete the buffer and its window, delete the others |
| `bp`, `bP`                         | pin the buffer, delete the unpinned ones                                                 |
| `br`, `bl`                         | delete the buffers to the right, to the left                                             |
| `bb`, `ba`, `bj`                   | switch to the other buffer (`ba` is the same), pick a buffer tab by letter               |
| `[b` `]b`, `[B` `]B`               | previous and next buffer, move the buffer tab left and right                             |
| `xx`                               | diagnostics to quickfix                                                                  |
| `xq`, `xl`                         | toggle quickfix, toggle the location list                                                |
| `xd`                               | diagnostics for the line                                                                 |
| `]e`, `[e`                         | next error, previous error                                                               |
| `]t`, `[t`                         | next, previous todo comment                                                              |

### `<Space>u` toggles, `<Space>q` session

| Key              | Action                                                                                |
| ---------------- | ------------------------------------------------------------------------------------- |
| `uw` `ur` `us`   | wrap, relative numbers, spell                                                         |
| `ud`, `uv`       | diagnostics, diagnostic virtual lines                                                 |
| `uh`, `ug`       | inlay hints, indent guides                                                            |
| `uf`, `uF`       | format on save (global, buffer)                                                       |
| `uZ`, `uu`       | zoom the window, undotree                                                             |
| `uC`             | colorscheme picker                                                                    |
| `qs`, `qS`, `qd` | restore the session for this directory and branch, pick a session, don't save on exit |
| `qq`             | quit all                                                                              |

The which-key label of a toggle shows what pressing it does, such as **Enable wrap**.

### Editing

| Key                                        | Action                                                                                  |
| ------------------------------------------ | --------------------------------------------------------------------------------------- |
| `s`, `S`, `c`                              | native: visual `s`/`c` replace the selection, `s` substitutes a character, `S` the line |
| `gsa`, `gsd`, `gsr`                        | add, delete, replace surrounding                                                        |
| `af` `if`, `ac` `ic`, `ao` `io`            | function, class, block text objects                                                     |
| `aa` `ia`, `aq` `iq`, `ab` `ib`, `at` `it` | argument, quote, bracket, tag text objects                                              |
| `]f` `[f`, `]c` `[c`, `]a` `[a`            | next and previous function, class, argument (capital letter for the end)                |
| `ii`, `ai`                                 | indent scope text object (inner, with the borders)                                      |
| `[i`, `]i`                                 | top, bottom of the indent scope                                                         |
| `[x`                                       | jump to the start of the current scope                                                  |

In a diff window, `]c` and `[c` jump between changes.

## Terminal colors

Truecolor works in Windows Terminal + tmux and in kitty. Undercurl (wavy diagnostic underlines) needs one line in `~/.tmux.conf` on tmux 3.2 or newer, then `tmux kill-server`:

```tmux
set -as terminal-features ',*:usstyle'
```

## Known issues

- `:checkhealth sidekick` reports `ERROR No Copilot LSP server is enabled`. sidekick checks for Copilot unconditionally. This config turns Copilot off, and the agent features don't need it.
- `:checkhealth snacks` reports errors for `Snacks.image` (no kitty graphics in Windows Terminal, no ImageMagick). Images are not enabled, so these don't matter. It also reports `fd 8.3.1 is too old`: Ubuntu 22.04 ships 8.3.1, and the explorer's search mode wants 8.4. Install a newer `fd` (for example the release binary in `~/.local/bin/fd`).
- `:checkhealth which-key` lists overlaps for `a` and `i` in visual and operator-pending mode, and `gs`. mini.ai owns `a` and `i`, and the native `an`, `in`, and `a%`, snacks' `ai` and `ii`, and gitsigns' `ih` start with the same key. All of them work, because Neovim waits for the second key.
- On WSL, each binary that is missing from `PATH` costs about 50 ms to look up, because Windows adds about 40 `/mnt/c` directories to `PATH`. Keep the server list in `lua/config/code.lua` to servers you use. To remove the cost, set `appendWindowsPath = false` under `[interop]` in `/etc/wsl.conf`, and then link `win32yank.exe` into `~/.local/bin`.
