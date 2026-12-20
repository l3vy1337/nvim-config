# Agentic development in Neovim: the masterclass

This guide teaches you to work with a coding agent from this Neovim config. It covers the setup, the full flow for a task from ticket to merged branch, one playbook per kind of task, prompting, review, recovery, and every key.

The config is agent-agnostic. At home you run Claude Code in WSL2, Windows Terminal, and tmux. At work you run Grok CLI in kitty. The loop is the same for both, because the agent writes files to disk and Neovim reads the result through the file watcher and git.

Read sections 1 to 4 once, in order. Then follow the practice plan in section 10. After that, use the rest as a reference.

You don't need to memorize keys. Press `<Space>` and wait, and which-key lists every group and key. `<Space>?` searches all keys by key or by description. Section 9 lists every key with when to use it.

How facts are marked. Everything in this guide was run on the home machine (WSL2, Neovim 0.13.0, tmux 3.2a, Claude Code) unless it says _inferred_. _Inferred_ means it was read from the config, the plugin source, or the plugin docs, but not run here. Grok is not installed on the home machine, so every Grok-specific fact is inferred.

## Contents

1. [The mental model](#1-the-mental-model)
2. [One-time setup per machine](#2-one-time-setup-per-machine)
3. [The end-to-end flow for one task](#3-the-end-to-end-flow-for-one-task)
4. [Playbooks by task type](#4-playbooks-by-task-type)
5. [Prompting the agent](#5-prompting-the-agent)
6. [Reviewing like a pro](#6-reviewing-like-a-pro)
7. [Recovery and failure modes](#7-recovery-and-failure-modes)
8. [Everyday editing and navigation](#8-everyday-editing-and-navigation)
9. [The complete key reference](#9-the-complete-key-reference)
10. [A two-week practice plan](#10-a-two-week-practice-plan)
11. [Home and work differences](#11-home-and-work-differences)

## 1. The mental model

### You lead, the agent implements, Neovim is the cockpit

| Role        | Who       | Owns                                                                             |
| ----------- | --------- | -------------------------------------------------------------------------------- |
| Tech lead   | You       | What to build, what done means, review, approval, and shipping                   |
| Implementer | The agent | Reading code, writing code, running commands, and proving its work with evidence |
| Cockpit     | Neovim    | The place where you read, steer, watch, review, verify, and commit               |

Every task runs through the same six stages. Each stage has a few keys.

| Stage      | What you do                                              | Main keys                                            |
| ---------- | -------------------------------------------------------- | ---------------------------------------------------- |
| Understand | Read the ticket and the code before you ask for anything | `<Space><Space>`, `<Space>/`, `gd`, `gr`             |
| Steer      | Give the agent a goal, a done check, and context         | `<Space>aa`, `<Space>at`, `<Space>af`, `<Space>Wn`   |
| Watch      | Let it work. Glance at the changed files                 | the "Agent changed N files" notice, `<Space>fm`      |
| Review     | Read every hunk. Approve or reject each one              | `<Space>gd`, `<Space>ghs`, `<Space>ghr`, `<Space>ar` |
| Verify     | Ask for evidence, and rerun one check yourself           | `<Space>tr`, `<Space>rs`, `<Space>aQ`                |
| Ship       | Commit, push, open the MR, clean up after the merge      | `<Space>gg`, `<Space>Wp`, `<Space>Wd`                |

### Git is the record of what you approved

The review tab reads git, so git state means review state:

- An unstaged change is a change you have not reviewed yet.
- A staged change is a change you approved.
- A commit is approved work on the task branch.
- A checkpoint marks "I reviewed everything up to here" without staging anything. Section 6 covers checkpoints.

When the agent edits a file, you don't get a popup diff. The change lands on disk, open buffers reload, a notice tells you which open files changed, and the review tab (`<Space>gd`) shows the whole change. This is the design. Claude Code's IDE diff protocol was left out on purpose, because Grok has no equivalent and one loop for every agent beats two.

### Lauren Tan's habits, in one paragraph

The habit Lauren Tan's pstack guide teaches above all others is to give the agent a goal and a way to check it, then stop micromanaging. You say what is wrong or what you want, how you'll know it's done, and what proof you want to see. The agent picks the path and comes back with evidence. You review the evidence and the diff, not every step. Her other habits follow from that one: restate a noisy report before any code, reproduce a bug before fixing it, one worktree per parallel task, a decision log for long runs, principle names as short steering words, a cleanup pass before commit, and small PRs. This guide applies each habit to this config, with plain prompts that work in any agent.

### Pick the scale before you start

| Scale                      | When                                                                       | How                                                           |
| -------------------------- | -------------------------------------------------------------------------- | ------------------------------------------------------------- |
| Do it yourself             | You can type the change faster than you can describe it                    | Edit, `<C-s>`, commit                                         |
| One agent in your checkout | A small task, and nothing else is in flight                                | `<Space>aa` in the project                                    |
| One agent per worktree     | Anything bigger than a few lines, anything risky, or several tasks at once | `<Space>Wn`                                                   |
| Unattended run             | A long task with a done check the agent can run by itself                  | `<Space>Wn`, tmux, and the overnight contract in section 4.10 |

If you are unsure, use a worktree. It keeps your main checkout clean, and deleting it undoes everything.

### The dozen keys worth memorizing

Learn these first. Find everything else with `<Space>` and which-key.

| Key              | Does                                            |
| ---------------- | ----------------------------------------------- |
| `<Space><Space>` | Find a file                                     |
| `<Space>/`       | Grep the project                                |
| `<Space>e`       | File explorer                                   |
| `<C-h>` `<C-l>`  | Move between the code and the agent split       |
| `<Space>aa`      | Show or hide the agent                          |
| `<Space>at`      | Send this line or selection to the agent        |
| `<Space>ar`      | Send a review comment on this line or selection |
| `<Space>gd`      | Open the review tab                             |
| `<Space>ghs`     | Stage the hunk, which approves it               |
| `<Space>ghr`     | Discard the hunk, which rejects it              |
| `<Space>gg`      | lazygit                                         |
| `<Space>Wn`      | New task: branch, worktree, tab, and agent      |
| `<Space>Ww`      | Pick a task                                     |

## 2. One-time setup per machine

### Both machines

1. Install `git`, `rg`, `fd` 8.4 or newer, `gcc`, the `tree-sitter` CLI, `lazygit`, and `tmux`. Use a Nerd Font in the terminal. The home machine has `fd` 10.5.2 at `~/.local/bin/fd`.
2. Put `~/.local/bin` ahead of `/usr/bin` in `PATH`. The Neovim binary is `~/.local/bin/nvim` (0.13.0).
3. Start `nvim`. The first start clones the plugins (about 20 s). The treesitter parsers then compile in the background (about 2 min). You can edit while they build.
4. Run `:CodeDiff install` once. It installs the diff library that the review tab uses.
5. Run `:Mason` and install the tools for your languages. A language server starts only when its binary is on `PATH`.

   | Kind             | Names in this config                                                                                                                                                             |
   | ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
   | Language servers | gopls, rust_analyzer, vtsls, clangd, omnisharp, lua_ls, dockerls, docker_compose_language_service, neocmake, prismals, jsonls, marksman, helm_ls, basedpyright and ruff (Python) |
   | Formatters       | stylua, goimports, gofumpt, rustfmt, prettier, shfmt, cmake_format, sqlfluff                                                                                                     |
   | Linters          | golangci-lint, hadolint, markdownlint-cli2                                                                                                                                       |
   | Debuggers        | delve for Go, codelldb for Rust, C, and C++                                                                                                                                      |

6. Keep the config committed. `~/.config/nvim` is a git repository. Commit after every plugin update or config change, including `nvim-pack-lock.json`, so you can roll back a bad update (section 7). On the work machine, clone or copy the repository instead of copying files by hand.
7. Choose the default agent. Set `vim.g.agent = 'claude'` (or `'grok'`) in `init.lua`, or export `NVIM_AGENT` in your shell. With neither set, `<Space>aa` starts the first installed of `grok` and `claude`.
8. Run `:checkhealth sidekick` to see which agents sidekick finds. It also prints `ERROR No Copilot LSP server is enabled`. Ignore that line, because the agent features don't use Copilot.

### Plugin updates

Plugins are pinned by `nvim-pack-lock.json`. Nothing changes until you update on purpose:

1. Run `:packupdate`. A confirmation tab lists every change.
2. Read the changes. Write the buffer with `:write` to confirm, or `:quit` to discard.
3. Run `:restart`.
4. Run `:CodeDiff install`.
5. Commit the new lockfile.

Update Neovim and the plugins together, and test both before a work day. Section 7 shows how to roll back.

### Home: WSL2, Windows Terminal, tmux, Claude Code

- Start tmux first, then `nvim` inside it. Inside tmux, each agent runs in its own tmux session. You can quit Neovim and the agent keeps working. `<Space>aa` reattaches.
- The undercurl line (`set -as terminal-features ',*:usstyle'`) is already in `~/.tmux.conf`. Diagnostics show as wavy underlines.
- Claude Code starts in auto mode on this account. Inside Claude, `shift+tab` cycles its permission modes. Let it write without asking per edit, because you review every hunk in the review tab anyway.
- `<C-.>` reaches Neovim inside tmux. Through Windows Terminal it is untested. If it does nothing, use `<Space>aa` and `<C-h>` `<C-l>` instead.
- WSL appends about 40 Windows directories to `PATH`, and each missing binary costs about 50 ms to look up. Measured startup is about 101 ms. If it gets slow, set `appendWindowsPath = false` under `[interop]` in `/etc/wsl.conf`, then link `win32yank.exe` into `~/.local/bin` so the clipboard keeps working.

### Work: kitty and Grok

All of this section is _inferred_. Grok is not installed on the home machine.

- Install Grok so the binary is named `grok`. An earlier research pass found the Grok Build CLI installs a `grok` binary. sidekick's built-in Grok tool runs `grok`.
- If the binary has another name, `<Space>aa` says `Unknown agent`. Then add a tool to the `cli` table in `lua/config/agent.lua`, such as `tools = { mygrok = { cmd = { 'the-binary' } } }`, and set `vim.g.agent = 'mygrok'`.
- Set `vim.g.agent = 'grok'` or `NVIM_AGENT=grok` on the work machine, so `<Space>aa` never picks Claude by accident.
- Run tmux inside kitty if you can. kitty is not a session backend for sidekick. Without tmux you lose agent persistence. The agent ends when Neovim quits, and `<Space>aq` ends it too. Use Grok's own session resume after a restart. Everything else in this guide works without tmux, worktree tasks included.
- Keep the agent inside Neovim, not in a separate kitty window. The `<Space>a` sends only reach an agent that sidekick started.
- The clipboard uses OSC 52 in kitty. No setup.
- Use Grok's own auto-approve setting for file edits, for the same reason as Claude's auto mode.
- pstack slash commands are a Claude Code and Cursor plugin. Whether Grok can load them is unverified. Every prompt in section 5 is plain English, so it works in Grok as written.

## 3. The end-to-end flow for one task

This section walks one task from the ticket to a merged branch. Do it once with a real ticket, following each step.

The example ticket: _ENG-142. `GET /orders/export` drops the last row when the order count is a multiple of 100._ The repository is a Go service at `~/dev/orders-service` whose default branch is `main`.

### Step 1. Open the project

1. At home, start or attach tmux: `tmux new -A -s orders`. At work, open a kitty window.
2. Run `cd ~/dev/orders-service && nvim`.
3. On the dashboard, press `s` to restore the last session for this directory and branch, or `f` to find a file in this project. `nvim .` opens the file tree beside the dashboard instead.

Neovim changes its working directory to the project root on the first file you open inside a project. Tasks, tests, the agent, and the file tree share that directory, even when you started Neovim in a subdirectory.

### Step 2. Understand before you steer

Spend five minutes in the code yourself. You can't judge the agent's work on code you have never read.

1. `<Space>/` and type `export`. Pick the handler.
2. `<Space>ss` lists the symbols in the file. Jump to the paging loop.
3. `gd` on a function goes to its definition. `gr` lists its references.
4. `<Space>gf` shows the history of this file. A recent change near the bug is a strong lead.

Don't form a fix yet. Note what you know: the symptom, the repro, the files involved.

If the ticket is noisy or vague, ask the agent to restate it first, before any task exists. Use the restatement template in section 5.2.

### Step 3. Create the task

1. Press `<Space>Wn`.
2. Type the full branch name, exactly as your team names branches: `fix/ENG-142-export-last-row`. Nothing is added to it and nothing is changed. git must accept the name (`git check-ref-format --branch`), and no local branch may have it yet. Otherwise you get an error and nothing is created.
3. Confirm the base. The default is the remote's default branch, here `origin/main`, read from `origin/HEAD`. When the repository has no `origin/HEAD`, the default is a local `main` or `master`, then your current branch. You can type any other branch.
4. Type the first prompt, or leave it empty. The input takes one line. For a longer prompt, leave it empty and type the prompt in the agent split.

What happens:

- When the base is a remote branch such as `origin/main`, git fetches it first (`git fetch origin main`), so the task starts from the newest `main`, not from whatever you fetched last. If the fetch fails, for example offline, a warning says so and the task starts from your local `origin/main`.
- git creates the branch `fix/ENG-142-export-last-row` from the base with `--no-track`. It has no upstream, so it never tracks `main`.
- The worktree is `~/dev/orders-service.worktrees/fix-ENG-142-export-last-row`: the branch name with each `/` turned into `-`, in a folder next to the repository.
- The base is recorded in git config (`branch.fix/ENG-142-export-last-row.agentBase`). Reviews and the picker compare against it.
- Pushes from the worktree are blocked. See "The push guard" below.
- `.env` and `.env.local` are copied into the worktree when they exist. To copy more files, set `vim.g.worktree_copy`.
- A new tab opens with its working directory set to the worktree. The right end of the statusline shows the branch, `fix/ENG-142-export-last-row`.
- The default agent starts in a split on the right, in the worktree directory. If you typed a first prompt, it is sent and submitted.

### The push guard

Nothing from a task reaches the remote until you have reviewed it and pressed `<Space>Wp`. `<Space>Wn` sets a dead push URL for every remote, in the new worktree's own git config:

```text
git config extensions.worktreeConfig true    # in the repository, once
git config --worktree remote.origin.pushurl /dev/null/push-blocked-use-<Space>Wp-in-nvim
```

Every push to `origin` from the worktree then fails at once with `fatal: '/dev/null/push-blocked-use-<Space>Wp-in-nvim' does not appear to be a git repository`. That covers the agent running `git push` or `git push -u origin HEAD`, and `P` in lazygit inside the task tab. Fetch and pull still work, because they use the normal URL.

Your main checkout is not affected. The setting lives in `.git/worktrees/<name>/config.worktree`, which only that worktree reads, and git deletes that file with the worktree. The one change to the shared `.git/config` is the line `extensions.worktreeConfig = true`. The tests compared `git config --list --show-origin` in the main checkout before and after a full run, and that line was the only difference. Pushing from the main checkout keeps working.

The limits:

- It stops accidents, not intent. A push to an explicit URL, such as `git push git@gitlab.com:team/repo.git HEAD`, bypasses it, and so does `git config --worktree --unset remote.origin.pushurl`. The agent's permission settings are the second layer: deny `git push` in Claude Code's permission rules, and use Grok's equivalent setting (unverified).
- Only remotes that exist when the task is created are blocked.
- If a remote already has its own `pushurl` in `.git/config`, git pushes to every push URL, so the guard can't stop it. `<Space>Wn` warns when that happens.
- Worktrees created before this guard existed have none.

### Step 4. Give the goal and the context

In the agent split, write the five-part prompt from section 5.1. For this ticket:

```text
GET /orders/export drops the last row when the order count is a multiple of 100.
Repro: seed 200 orders, call the endpoint, count the CSV rows (expect 200, get 199).
Repro first with a failing test. Then fix the cause and rerun it.
Done means the new test passes and go test ./... passes.
Show me the failing test output before the fix and the passing output after.
Don't change the CSV format or the public handler signature.
```

Add context from the editor without typing paths:

1. `<C-h>` to go back to the code.
2. Put the cursor in the paging loop and press `<Space>at`. The agent's input gets the location. Claude receives `@internal/export/csv.go#L40-58`. Other agents receive `@internal/export/csv.go :L40-L58`.
3. `<Space>ax` adds the file's diagnostics, if there are any.
4. `<C-l>` to go back into the agent. Inside the agent, `<C-f>` opens a file picker and inserts the file you pick.

Sends don't press Enter. They put text in the agent's input, so you can stack several sends and then type your instruction. Press Enter yourself when the prompt is complete.

### Step 5. Let it work, and watch

Go back to the code with `<C-h>` and keep reading while the agent works. Don't interrupt unless it heads the wrong way.

- When the agent writes a file you have open, the buffer reloads and a notice appears: _Agent changed 2 files_, the list, and `<Space>gd to review`. The notice covers open buffers only.
- `<Space>fm` lists every changed and new file in the worktree, with a diff preview.
- New files appear in the explorer (`<Space>e`) by themselves.
- The statusline shows a terminal icon and the number of running agents.
- Interrupt when the agent restates the goal wrongly, edits files outside the scope, or starts a second fix without proof the first one failed for the reason it thinks.

### Step 6. Review live

1. Press `<Space>gd`. The review tab opens. The left panel lists **Changes** (not reviewed) and **Staged Changes** (approved). The list and the open diff refresh while the agent keeps writing.
2. Walk the hunks with `]c` and `[c`. They cross file boundaries, so `]c` walks the whole change.
3. Approve a hunk with `<Space>ghs`. Reject it with `<Space>ghr`. Stage a whole file with `-`.
4. `t` switches between side-by-side and inline. `gc` folds the unchanged code.
5. `q` closes the review tab.

### Step 7. Send review comments back

1. In the review tab or any buffer, select the lines that need work.
2. Press `<Space>ar` and type the comment: `this swallows the io error, return it`.
3. The agent's input gets the location and your comment. Add more comments the same way, then press Enter in the agent once.
4. After a review pass, press `<Space>gc` to save a checkpoint. Next time, `<Space>gn` shows only what changed since then.

### Step 8. Verify

Ask for evidence, then rerun one check yourself:

1. Read the agent's evidence: the failing test output, then the passing output.
2. Put the cursor in the new test and press `<Space>tr` to run it. `<Space>tt` runs the file's tests, `<Space>tT` all of them.
3. For a command that is not a Go test, press `<Space>rs` and type it, such as `go vet ./...`. Failures go to the quickfix list.
4. If something fails, press `<Space>aQ` to send the quickfix list to the agent. Then add "fix these, rerun, show me the output".

### Step 9. Clean the diff

Before you commit, ask for the cleanup pass:

```text
Clean the diff before I commit. Remove comments that narrate the code, debug prints,
guards for states that can't happen, and edits unrelated to ENG-142. Rerun the tests.
```

In Claude Code with pstack, `/pstack:no-comments` sends the comments to a separate reviewer. Section 5.2 has the plain version.

### Step 10. Commit

1. `<Space>gD` shows only the staged changes. This is exactly what you approved.
2. `<Space>gg` opens lazygit in the worktree. Press `c`, write the message, and confirm. `q` closes lazygit.
3. Or ask the agent to commit with a message you approve. It works in its own worktree, so it can't touch your main checkout, and the push guard stops it from pushing.

### Step 11. Review the whole branch

Press `<Space>Wr`. The review tab compares the merge base of `main` and the task branch with the working tree. It shows committed and uncommitted changes together, the way a PR reviewer sees the branch. Do one last pass here.

### Step 12. Push and open the merge request

1. Press `<Space>Wp` in the task tab, or `<C-o>` on the task's row in the `<Space>Ww` picker.
2. It asks first. The question shows the branch, the remote, and how many commits are ahead of the base: `Push fix/ENG-142-export-last-row to origin? 3 commit(s) ahead of origin/main.` If files are uncommitted, it adds that they are not pushed. Commit them first (step 10).
3. On yes, it lifts the push guard for this worktree and runs `git push -u origin fix/ENG-142-export-last-row`. The branch now tracks its own remote branch, `origin/fix/ENG-142-export-last-row`, not `main`.
4. GitLab answers a push with `To create a merge request for <branch>, visit:` and a link. GitHub prints a similar "Create a pull request" link. `<Space>Wp` finds that link and offers to open it in the browser. Write the merge request there and ask for review.
5. If the push fails, it shows git's error and puts the guard back.

After a successful push, the guard stays off for this worktree, and the notice says so. Review fixes then go up with a plain `git push`, `P` in lazygit, or `<Space>Wp` again. It also means the agent can push from this worktree from now on.

The push runs in the background, so you can keep working. git can't ask for a password inside Neovim, so it fails instead of waiting (`GIT_TERMINAL_PROMPT=0`). Use an SSH key loaded in ssh-agent or a credential helper. _Inferred_: an SSH key with a passphrase and no ssh-agent may prompt on the terminal behind Neovim.

Nothing in this config merges task branches locally. The merge happens on GitLab, after review.

### Step 13. Clean up after the merge

When the merge request is merged, press `<Space>Wd` in the task tab, or `<C-x>` on its row in the picker. It asks before anything destructive. Each question defaults to No:

1. If the worktree has uncommitted changes, it asks whether to discard them. No keeps everything and stops here.
2. It asks whether to delete the local branch too.
3. It stops the task's agent and its tmux session, closes the task's tabs and buffers, and removes the worktree folder.
4. If you said yes to the branch, it tries `git branch -d`. GitLab often squash-merges, and then the branch's own commits are not in your `main`, so the plain delete refuses. It then asks again: `<branch> is not merged locally. If its MR was merged on GitLab, force delete is safe.` `git branch -D` runs only on yes.
5. After the local branch is gone, it checks the remote with `git ls-remote`. If the branch still exists there, it asks whether to delete it with `git push origin --delete <branch>`. GitLab usually deletes the source branch on merge, and then this question doesn't appear.

`git branch -d` also succeeds when the branch matches its pushed upstream, even before the merge request is merged. The work is then still on the remote, and step 5 asks before touching it.

### The flow on one page

| Step            | Keys                                                                 |
| --------------- | -------------------------------------------------------------------- |
| Open            | `tmux new -A -s <name>`, `nvim`, `s` on the dashboard                |
| Understand      | `<Space>/`, `<Space>ss`, `gd`, `gr`, `<Space>gf`                     |
| Create the task | `<Space>Wn`                                                          |
| Steer           | the five-part prompt, `<Space>at`, `<Space>ax`, `<C-f>` in the agent |
| Watch           | the notice, `<Space>fm`, `<Space>e`                                  |
| Review          | `<Space>gd`, `]c`, `<Space>ghs`, `<Space>ghr`, `-`, `q`              |
| Comment         | `<Space>ar`, `<Space>gc`, `<Space>gn`                                |
| Verify          | `<Space>tr`, `<Space>rs`, `<Space>aQ`                                |
| Commit          | `<Space>gD`, `<Space>gg`, `c`                                        |
| Branch review   | `<Space>Wr`                                                          |
| Push and MR     | `<Space>Wp`, then open the link                                      |
| Clean up        | `<Space>Wd`, after the merge                                         |

## 4. Playbooks by task type

Each playbook gives the scale, the sequence, and what done looks like. The prompt templates are in section 5.2.

### 4.1 Trivial fix

**Do it yourself** when you can type the change faster than you can describe it: a typo, a rename, a one-line condition.

1. Edit. `<Space>cr` renames a symbol across the project through the language server.
2. `<C-s>` saves. Format on save runs for your own saves only.
3. `<Space>gd` to look at it, then `<Space>gg` to commit.

**Ask the agent** when the fix needs a search across files, or a test to prove it.

1. Put the cursor on the line and press `<Space>at`.
2. In the agent, type the fix you want and "run the tests in this package and show me the output".
3. Review in `<Space>gd`.

### 4.2 Bug with a repro

Scale: a worktree.

1. `<Space>Wn`. Use the bug template (section 5.2). State the symptom and the repro. Hold back your theory of the cause until the agent has stated its own.
2. Expect a failing test first. If the agent jumps to a fix, steer: "I said repro first. Show me the failing test before any fix."
3. Review the test before the fix. A test that can't fail proves nothing. Ask "show me this test failing on the old code" if the output is missing.
4. Review the fix in `<Space>gd`. Check that it changes the cause, not a guard around the symptom.
5. `<Space>tr` on the new test. `<Space>rs` with the full suite.

Done when the test fails before the fix, passes after, and the suite passes.

### 4.3 Feature

Scale: a worktree. For a medium or large feature, settle the shape before code.

1. `<Space>Wn`. Use the feature template. Say what must not change, such as an existing output format.
2. For anything that crosses module boundaries, ask for the design first: "Propose the types, signatures, and module boundaries. Two options with tradeoffs. No code yet." Pick one in the agent chat.
3. Let it build. Review with `<Space>gd` as files land. Save a checkpoint (`<Space>gc`) after each review pass.
4. Ask it to verify against the real program: run the command, call the endpoint, read back the stored value. Not only the unit tests.
5. Commit in small steps that each pass the tests. One feature can be several commits and, at work, several small PRs.

Done when the real behavior is shown working, the unchanged parts are proven unchanged, and the diff holds nothing extra.

### 4.4 Refactor with zero behavior change

Scale: a worktree.

1. `<Space>Wn`. Use the refactor template. Say "zero behavior change" and "don't edit tests".
2. The agent records the current behavior first: the test results and any output a test doesn't cover.
3. Review the test files first. Scope the review to the test directory with `:CodeDiff main... -- internal/export`, using your own base and path. For a pure refactor, test changes should be empty or mechanical renames.
4. Read the rest in `<Space>Wr`. Look for logic changes hiding in moved code.
5. Ask for the before and after comparison as evidence.

Done when the tests are unchanged, they pass, and the recorded output matches.

### 4.5 Unfamiliar codebase or onboarding

Scale: your checkout, read-only. No worktree needed, because nothing changes.

1. `<Space>aa` in the project.
2. Use the investigation template. Say "don't change any code".
3. Check each claim. The agent gives file and line citations. `gd`, `gr`, and `<Space>sS` (workspace symbols) confirm them.
4. Ask for the history when the code looks odd. `<Space>ghb` blames a line, `<Space>gf` shows the file history, `<Space>gl` the repository log.
5. When done, `<Space>fm` should be empty. If it isn't, the agent changed something it shouldn't have.

In Claude Code with pstack, `/pstack:how` explains how code works, `/pstack:why` digs the reasons out of commits and PRs, and `/pstack:teach` blends both.

### 4.6 Failing tests or a CI loop

Scale: whatever the task already uses.

1. Run the tests. For Go, `<Space>tT` runs all of them, and `]T` `[T` jump between failed tests. For other languages, `<Space>rs` with the test command, or `<Space>rr` to pick a template such as npm, cargo, make, or just.
2. Failures go to the quickfix list. `<Space>xq` toggles it.
3. `<Space>aQ` sends the quickfix list. Add "fix the cause of each failure, rerun, show me the output".
4. For compile and lint errors, `<Space>aX` sends the diagnostics of all files, or `<Space>ax` the current file's.
5. For a CI failure, paste the log into the agent or save it to a file and mention it with `<C-f>`.
6. Rerun with `<Space>rl` after each round.
7. Review every changed test. An agent under pressure can weaken an assertion or skip a test to get green. Reject that hunk with `<Space>ghr` and say why with `<Space>ar`.

_Inferred_: `<Space>rs` fills the quickfix list from lines that match `errorformat`, such as `file:line: message`. Other output stays in the task output. `<Space>rt` opens the task list, and `o` on a task opens its output.

### 4.7 Performance issue

Scale: a worktree.

1. `<Space>Wn`. Use the perf template. Give the number, the fixture, and the command that measures it.
2. The agent measures first, then profiles, then changes the measured cause.
3. Demand before and after numbers over several runs, with the range. One run proves nothing.
4. Rerun the benchmark yourself with `<Space>rs`.
5. Ask what limits the new number. A speedup with no named limit may be a measurement error, such as a warm cache or work that never ran.

In Claude Code with pstack, `/pstack:benchmark-checklist` asks seven questions about a measured number before you trust it.

### 4.8 Reviewing a colleague's PR or branch

Pick by what you need.

**Read the diff only.**

- `:CodeDiff pr 512` fetches PR 512 into private refs and opens it in the review tab without touching your branch. It uses the git remote's existing authentication and works with GitHub, GitLab, and Azure DevOps. _Inferred_. `:CodeDiff pr clean 512` removes the refs later.
- Or fetch first, then compare the merge base: `:CodeDiff origin/main...origin/feature-x`.

**Run their code and get a second reader.**

1. `git fetch`, then `<Space>Wn`. Name the branch `review/pr-512`. Set the base to `origin/feature-x`.
2. First prompt: the branch review template. It is read-only.
3. In that tab, `<Space>gm` shows the branch against the default branch, the PR view. _Inferred_: it reads the tab's directory.
4. Run their tests with `<Space>tT` or `<Space>rs`.
5. Write your review in the PR. Check every agent finding against the code before you post it.
6. `<Space>Wd` when done. Delete the local branch. It was never pushed, so no remote question follows.

### 4.9 Several tasks in parallel

Scale: one worktree per agent. Lauren Tan's guide gives the reason. Parallel agents in one working tree overwrite each other, and nobody can tell which agent changed what.

1. `<Space>Wn` once per task. Each task gets its own branch, worktree, tab, and agent. The new tab opens the file tree at the worktree, and the right end of the buffer bar names each tab by its branch.
2. Switch tasks with `<Space>Ww`. Each row shows the branch, its base, commits ahead and behind, the number of changed files, "pushed" or "local only", and "agent running". "pushed" means `origin/<branch>` exists in your last fetch. `<CR>` opens the task's tab. Native `gt` and `gT` also cycle tabs.
3. In each tab, the `<Space>a` sends go to that tab's agent. `<Space>aa` shows or hides that tab's agent.
4. With several tabs open, the buffer bar shows only the files under the current tab's worktree, plus the file you are in. Harpoon keeps one list per worktree, so `<Space>1` jumps to that task's first pinned file.
5. Review each task with `<Space>Wr`, or `<C-e>` on its row in the `<Space>Ww` picker.
6. Ship each task on its own. `<Space>Wp`, or `<C-o>` in the picker, pushes it and offers its merge request link. After the merge, remove it with `<Space>Wd`, or `<C-x>` in the picker.

Rules that keep parallel work sane:

- Run only tasks that touch different code. Two tasks in the same file produce a merge conflict later.
- Two to four tasks at once is the practical limit. Your review time is the bottleneck, not the agents.
- Tell each agent which port or database to use if they run servers. They share your machine.
- Checkpoints are per worktree. `<Space>gc` in one task never moves another task's checkpoint, so review passes with `<Space>gc` and `<Space>gn` work in every tab. `<Space>Wr` still shows the whole task against its base. This was tested in a scratch repository with a linked worktree.

### 4.10 Long unattended runs

Scale: a worktree, inside tmux.

Earn the trust first. Leave a run alone only after you have watched the agent do this kind of task, and it can run the check that proves it is done.

1. Start inside tmux, so the agent survives a closed terminal or a Neovim restart. At work without tmux, keep Neovim open.
2. `<Space>Wn`. Give the overnight contract (section 5.2): the goal, a done check that can pass or fail, permission to commit, a decision log, and an escape hatch.
3. Set the agent's permission mode so it doesn't stop to ask. In Claude, `shift+tab` until auto mode.
4. Leave. A duration is not a done check. "Work for four hours" gives the agent nothing to check.

The morning review:

1. `tmux attach`, then `nvim` in the main checkout, then `<Space>qs`.
2. `<Space>Ww` lists the tasks. Open the run's tab. `<Space>aa` reattaches its agent.
3. Read the decision log first. It says what the agent decided and why, with evidence.
4. `<Space>gl` shows the commits. `<Space>Wr` shows the whole branch against its base.
5. Rerun the done check yourself.

In Claude Code with pstack, `/pstack:show-me-your-work` keeps the decision log and summarizes it for review, and `/pstack:ketchup` gives a short catch-up. Claude Code also has a `/loop` command that reruns a prompt on an interval.

### 4.11 Debugging with dap when the agent is stuck

Use this when the agent tried two fixes that rest on the same assumption, and both failed. Stop it. Find the real state yourself, then hand over the fact.

1. Put the cursor on a suspicious line and press `<Space>db` to set a breakpoint. `<Space>dB` sets a conditional one.
2. For a Go test, put the cursor in the test and press `<Space>td`. Otherwise `<Space>dc` starts or continues.
3. Step with `<Space>do` (over), `<Space>di` (into), and `<Space>dO` (out). `<Space>dC` runs to the cursor.
4. `<Space>de` shows the value under the cursor. `<Space>dw` adds a watch expression. The debug view opens by itself. `<Space>dv` toggles it. `g?` in a debug view section lists its keys.
5. `<Space>dt` stops the session.
6. Hand the fact back. Put the cursor on the line, press `<Space>at`, and add: "At this line `offset` is 100 when it should be 0 on the first page. Your last two fixes assumed the offset starts at 0. Test that assumption before the next fix."

For Rust, C, and C++, install codelldb with `:Mason`. `<Space>dc` asks for the executable.

### 4.12 Merge conflicts

Conflicts happen when you rebase a task onto a newer `main` or merge `main` into it, for example because GitLab says the merge request can't merge. Resolve them in the task's worktree, then push again.

**Resolve in the review tab.** _Inferred from the codediff source and docs_:

1. `<Space>gd` lists the conflicted files under **Merge Changes**. Select one to open the conflict view: incoming, current, and the result below.
2. `]x` and `[x` jump between conflicts.
3. Per conflict: `<Space>ct` takes incoming, `<Space>co` takes current, `<Space>cb` takes both, `<Space>cx` discards both and keeps the base.
4. For the whole file: `<Space>cT`, `<Space>cO`, `<Space>cB`, `<Space>cX`.
5. In the result pane, `2do` gets the hunk from incoming and `3do` from current.

These `<Space>c` keys exist only in the conflict view. Everywhere else `<Space>c` is the code group.

**Or delegate.** Use the conflict template: "Resolve the conflicts in these files. Keep both behaviors. Run the tests. Show me the result." Then review the merge result in `<Space>gd` like any other change.

## 5. Prompting the agent

### 5.1 The five-part prompt

A useful prompt carries up to five things, and each fits in a sentence. This is Lauren Tan's structure.

| Part          | What it is                              | Example                                                              |
| ------------- | --------------------------------------- | -------------------------------------------------------------------- |
| Goal          | What is wrong, or what you want         | "The export drops the last row when the count is a multiple of 100." |
| Done check    | A check that can pass or fail           | "Done means the new test passes and the suite passes."               |
| Proof         | The evidence you want to see            | "Show me the failing output before and the passing output after."    |
| What you know | Symptoms, repro steps, log lines, links | "Repro: seed 200 orders, expect 200 rows, get 199."                  |
| Constraints   | Rules that change what the agent does   | "Repro first." "Zero behavior change." "Don't change code yet."      |

Leave out two things:

- **The how.** Say what to achieve, and let the agent find the path. If you dictate the steps, you get your plan, not a better one.
- **Your theory of the cause, at first.** A stated guess narrows the search to wherever you pointed. Let the agent restate the problem, then share your hunch.

### 5.2 Templates

Copy a template, fill in the angle brackets, and send it. Every template is plain English and works in any agent. In Claude Code with pstack you can start a template with `/pstack:poteto-mode`, which picks the matching playbook and runs its steps. Without pstack, the words carry the same constraints.

**Restate a noisy report.** Use it before any task exists.

```text
Read this ticket and thread: <paste or path>.
Restate the underlying problem in your own words, in plain English.
List what is known, what is assumed, and what you would check first.
Don't change any code.
```

**Investigate unfamiliar code.**

```text
Investigate how <feature or flow> works.
Give me the runtime flow, the key types, and the non-obvious parts, with file:line citations.
Separate what you read in the code from what you are guessing.
Don't change any code.
```

**Bug with a repro.**

```text
<symptom>. Repro: <steps>. Expected <x>, got <y>.
Repro first with a failing test. Then fix the cause and rerun it.
Done means the new test passes and <suite command> passes.
Show me the test failing before the fix and passing after.
Don't change <public API or format>.
```

**Feature.**

```text
Add <behavior>. <Existing behavior> must stay exactly the same.
Done means <command or flow> shows the new behavior, and <existing check> still passes.
Verify against the real program, not only unit tests. Show me the commands and outputs.
Small commits, each passing the tests.
```

**Design before code.** Use it for a feature that crosses module boundaries.

```text
Before any code: propose the types, signatures, and module boundaries for <feature>.
Give me two options with their tradeoffs and say which you recommend and why.
I care most about how callers use it. Wait for my pick.
```

**Refactor.**

```text
<Restructure goal, such as "move parsing into one package">. Zero behavior change.
Record the current behavior first: test results, plus the output of <command>.
Don't edit tests. Prove the behavior is unchanged afterwards with the same records.
```

**Failing tests or build.** Send the quickfix list with `<Space>aQ` first.

```text
These are the failures. Fix the cause of each one. Don't weaken or skip a test to get green.
Rerun <command> and show me the output.
```

**Performance.**

```text
<Operation> takes <number> on <fixture>, measured with <command>.
Profile it, find the measured cause, fix it.
Show me before and after numbers over at least 5 runs each, with the range,
and say what limits the new number.
```

**Review a branch.** It is read-only.

```text
Review this branch against <base> for bugs, regressions, and missing tests.
Cite file:line for each finding and say how you checked it.
No style nits. Don't change anything.
```

**First prompt for a parallel task.** It fits the one-line input of `<Space>Wn`.

```text
<goal>. Done means <check>. Show me the evidence. Only touch <area>.
```

**Overnight contract.**

```text
I'm stepping away. Work in this worktree until done.
Goal: <goal>.
Done means <check that passes or fails, such as "zero callers of OldParser and all parser tests pass">.
Commit after each verified step. Don't ask me before committing.
Keep a decision log in decisions.tsv: time, decision, reason, evidence, result.
If you are truly stuck, stop and write up why instead of changing the goal.
```

**Debugging handback.** Send the location with `<Space>at` first.

```text
At this line <variable> is <observed> when it should be <expected>, under <conditions>.
Your last fixes assumed <premise>. That is false. Test the premise directly before the next fix.
```

**Merge conflicts.**

```text
Resolve the merge conflicts in <files>. Keep the behavior of both sides.
Run <tests>. Show me each resolution and the test output.
```

**Cleanup before commit.**

```text
Clean the diff before I commit. Remove comments that narrate the code, debug output,
guards for states that can't happen, dead compatibility code, and edits outside the task.
Rerun the tests and show me the output.
```

**PR description.**

```text
Write the PR description: why, what changed, how it was verified with the exact commands.
Under 40 lines. Plain words, no filler.
```

### 5.3 Giving context from the editor

Each send puts text in the agent's input without pressing Enter. Stack several, then type the instruction and press Enter. Sends go to the agent of the current tab. If none runs there, the send starts the default agent first.

| Key                  | The agent receives                                                                                          | Use it when                                                                       |
| -------------------- | ----------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| `<Space>at`          | The location of the cursor or the selected lines. Claude gets `@file#L40-58`, other agents `@file :L40-L58` | Pointing at code. The agent reads the file itself                                 |
| `<Space>av`          | The selected text itself                                                                                    | The text is not in a file the agent can read, such as a snippet from a log buffer |
| `<Space>af`          | The current file                                                                                            | "Look at this file"                                                               |
| `<Space>ab`          | All open buffers                                                                                            | Your open files are the working set                                               |
| `<Space>ax`          | Diagnostics of the current file                                                                             | Compile, type, or lint errors in one file                                         |
| `<Space>aX`          | Diagnostics of all files                                                                                    | Errors across the project                                                         |
| `<Space>aQ`          | The quickfix list                                                                                           | Test or build failures, or grep results you collected                             |
| `<Space>ar`          | The location plus a comment you type                                                                        | Review comments, one per hunk                                                     |
| `<Space>ap`          | A prompt from the library                                                                                   | A canned request, see below                                                       |
| `<C-f>` in the agent | A file you pick                                                                                             | Mentioning a file while typing in the agent                                       |
| `<C-p>` in the agent | A prompt or context item you pick                                                                           | The same library, from inside the agent                                           |

Claude's location format was confirmed in an earlier test with this plugin. The format for other agents comes from the sidekick source and is _inferred_ for Grok.

### 5.4 The prompt library

`<Space>ap` opens sidekick's prompt library. Pick an entry and its text goes to the agent with the placeholders filled in.

| Name                                                                | Sends                                                                 |
| ------------------------------------------------------------------- | --------------------------------------------------------------------- |
| changes                                                             | "Can you review my changes?"                                          |
| diagnostics                                                         | "Can you help me fix the diagnostics in {file}?" plus the diagnostics |
| diagnostics_all                                                     | "Can you help me fix these diagnostics?" plus all diagnostics         |
| document                                                            | "Add documentation to {function\|line}"                               |
| explain                                                             | "Explain {this}"                                                      |
| fix                                                                 | "Can you fix {this}?"                                                 |
| optimize                                                            | "How can {this} be optimized?"                                        |
| review                                                              | "Can you review {file} for any issues or improvements?"               |
| tests                                                               | "Can you write tests for {this}?"                                     |
| buffers, file, line, position, quickfix, selection, function, class | The bare context, with no request                                     |

The library prompts have no done check. Add one before you press Enter, such as "run the tests and show me the output".

### 5.5 Steering mid-task

Steering prompts are one line. Send them as soon as you see the drift:

- "I said repro first. I didn't ask for a fix yet."
- "Only touch the export package. Revert the change to the config loader."
- "Show me the real output, not the build log."
- "You are guessing. Read the function and cite the line."
- "Stop. Restate the goal in one sentence before you continue."

To stop the agent mid-action, use its own interrupt key. Then type the correction.

### 5.6 Restart or correct

**Correct in place** when the direction is right and the details are wrong. One line, as in section 5.5.

**Restart** when one of these holds:

- The agent misread the goal twice.
- The chat drifted through several subjects and carries stale context.
- Two fixes that share one assumption failed. Write the assumption down, test it, and start fresh with the fact.

How to restart:

- Same worktree, new agent: quit the agent (`/exit` in Claude Code), then `<Space>aa` starts a fresh one in the same directory.
- Clean slate: `<Space>Wd` to throw away the worktree, then `<Space>Wn` with a better prompt that includes what you learned.

### 5.7 Principle names as steering words

pstack ships 24 named principles. In Claude Code with pstack loaded, the name alone points the agent at the full rule. In any other agent, say the name and the one-line meaning. These are the ones you will use most:

| Name                                     | Meaning                                                                | Say it when                                   |
| ---------------------------------------- | ---------------------------------------------------------------------- | --------------------------------------------- |
| Prove it works                           | Check the real artifact, not a proxy such as "it compiles"             | The agent claims success off a green build    |
| Fix root causes                          | Trace the symptom to where things first went wrong and fix it there    | The fix is a guard around a symptom           |
| Attack the premise                       | Two failed fixes that share an assumption mean you test the assumption | The second fix fails like the first           |
| Laziness protocol                        | Prefer deletion and the smallest change that works                     | The diff is bigger than the problem           |
| Subtract before you add                  | Remove dead weight first, then build                                   | It bolts a new path beside an old one         |
| Sequence work into verifiable units      | Small steps, each ending in a check                                    | It changes 20 files before running anything   |
| Test behavior, not implementation        | Assert what users can observe                                          | Tests mock internals and break on refactors   |
| Separate before serializing shared state | Remove the sharing before adding locks                                 | Two tasks write the same branch or file       |
| Boundary discipline                      | Validate at the edges, trust internal types                            | Validation is scattered through the code      |
| Explain the number                       | Name what limits a measurement before you trust it                     | A speedup looks too good                      |
| Build the lever                          | Write the script that does or proves the work                          | It repeats a manual check by hand             |
| Never block on the human                 | Proceed on reversible choices, present the result                      | It stops to ask about something it could undo |

Example: "Apply prove it works. Call the endpoint and show me the row count."

## 6. Reviewing like a pro

### 6.1 Pick the view by the question

| Question                           | View                                                          | Key         |
| ---------------------------------- | ------------------------------------------------------------- | ----------- |
| What did the agent change so far?  | All changes, live                                             | `<Space>gd` |
| What changed since I last looked?  | Checkpoint to now                                             | `<Space>gn` |
| What exactly did I approve?        | Staged only                                                   | `<Space>gD` |
| What differs from the last commit? | Everything against `HEAD`                                     | `<Space>gH` |
| What will the PR show?             | The branch against the default branch, from the merge base    | `<Space>gm` |
| What does this task branch add?    | The task against its recorded base, committed and uncommitted | `<Space>Wr` |
| How did this file get here?        | File history                                                  | `<Space>gf` |
| What happened in the repository?   | Repository log                                                | `<Space>gl` |
| Which files changed?               | A picker with a diff preview                                  | `<Space>fm` |

### 6.2 Hunk by hunk

In the review tab:

1. `]c` to the next hunk. It moves into the next file at the end of a file.
2. Read the hunk. If it's right, `<Space>ghs`. If it's wrong and you know why, `<Space>ar` with the reason. If it's wrong and not worth explaining, `<Space>ghr`.
3. `-` stages or unstages the whole file. `X` in the file list discards the whole file.
4. `<Space>ghu` unstages a hunk you approved by mistake.
5. `gf` opens the file in your editing tab, when you would rather fix it yourself.

In a normal buffer, gitsigns gives the same actions under `<Space>gh`, the hunk keys from LazyVim:

- `]h` and `[h` jump between hunks.
- `<Space>ghp` previews the hunk inline.
- `<Space>ghs` stages the hunk. In visual mode it stages only the selected lines. On a staged hunk it unstages it.
- `<Space>ghr` resets the hunk. In visual mode it resets only the selected lines.
- `<Space>ghu` undoes the last stage.
- `<Space>ghS` and `<Space>ghR` stage and reset the whole file.
- `<Space>ghb` blames the line, `<Space>ghB` the whole file.
- `<Space>ghd` diffs the file against the index, `<Space>ghD` against the last commit.
- `<Space>ghl` lists every unstaged hunk in a picker.
- `ih` is the hunk text object. `vih` selects the hunk.
- `<Space>gw` toggles word diff, for long lines with small changes.

`<Space>gs` lists the changed files in a picker, as in LazyVim, and `<Space>fm` is the same list.

In the `<Space>fm` picker, `<Tab>` stages the file under the cursor and `<C-r>` restores it.

### 6.3 Checkpoints

A checkpoint lets you review in passes without staging.

1. After a review pass, `<Space>gc`. It snapshots the whole working tree, new files included, into `refs/worktree/agent/checkpoint`. It doesn't touch `HEAD`, the index, or the stash.
2. Let the agent continue.
3. `<Space>gn` opens the review tab with only what changed since the checkpoint, new files included.
4. Save a new checkpoint when you are done with that pass.

This was tested on this machine. After a checkpoint, an edit to a tracked file and a new untracked file both showed up in `<Space>gn`, with `HEAD` and the index unchanged.

Each worktree has its own checkpoint. Git keeps refs under `refs/worktree/` private to the worktree that wrote them, so a checkpoint in one task tab never moves the checkpoint of another. This was tested: checkpoints in a main checkout and in a linked worktree held different snapshots, and the main checkout never saw the worktree's new file.

### 6.4 What to look for in an agent's diff

| Smell                        | What it looks like                                                            | What to do                                                                        |
| ---------------------------- | ----------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| Scope creep                  | Edits in files the task never needed                                          | `<Space>ghr` the hunks. Say "only touch X"                                        |
| Deleted or weakened tests    | Removed asserts, `skip`, wider tolerances                                     | Reject. "Don't weaken tests to get green"                                         |
| Swallowed errors             | Empty catch blocks, ignored error returns, `_ =` on an error                  | `<Space>ar`: "return the error"                                                   |
| Invented APIs                | Calls to functions that don't exist                                           | `gd` on the call. A diagnostic in `<Space>sd` often shows it                      |
| Narrating comments           | Comments that restate the next line                                           | The cleanup template                                                              |
| Guards for impossible states | Nil checks on values that can't be nil                                        | "Fix root causes: why would it be nil?"                                           |
| Unrelated churn              | Reformatted files, reordered imports                                          | Reject. Format on save never touches agent writes, so this came from the agent    |
| Config and lockfile changes  | New dependencies, changed CI                                                  | Ask why each one is needed                                                        |
| Secrets                      | `.env` content in a commit                                                    | `.env` is copied into each worktree. Check it stays ignored                       |
| Debug leftovers              | Prints, temporary files, commented-out code                                   | The cleanup template                                                              |
| Leftover TODOs               | `TODO`, `FIXME`, or `HACK` comments the agent added instead of doing the work | `<Space>st` lists them across the project. Ask for each one to be done or removed |

### 6.5 Demand evidence

An agent's claim of success is not evidence. Evidence is something you can check:

- The exact command and its output.
- A test that fails before the change and passes after.
- The value read back from storage.
- Before and after numbers with run counts.

"Inconclusive" is an honest answer when a check could not run. A confident reply with no evidence is a warning. Rerun one check yourself every time, with `<Space>tr`, `<Space>rs`, or the real program.

## 7. Recovery and failure modes

| Symptom                                                                                                                                 | Fix                                                                                                                                                                                                    |
| --------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Neovim prints "This config needs the official Neovim at ~/.local/bin/nvim" and stops                                                    | Your shell still runs the old, uninstalled `/usr/bin/nvim` from its command cache. Run `hash -r` or open a new terminal, then start `nvim` again. `which -a nvim` should list only `~/.local/bin/nvim` |
| The agent made a few bad edits                                                                                                          | `<Space>ghr` on each bad hunk, or `X` on a file in the review tab                                                                                                                                      |
| The whole task went wrong                                                                                                               | `<Space>Wd`, discard the changes, and delete the branch. Start again with `<Space>Wn` and a better prompt                                                                                              |
| The agent went wrong in your main checkout                                                                                              | `<Space>ghR` resets a file. Set everything aside reversibly with `git stash -u`                                                                                                                        |
| You want a file back as it was at the checkpoint                                                                                        | `git restore --source=refs/worktree/agent/checkpoint -- <path>`, run in the worktree that saved it                                                                                                     |
| The agent edited a file you had unsaved changes in                                                                                      | Neovim does not reload a modified buffer. It warns instead. Save before you hand off a file, and compare with `<Space>gd`                                                                              |
| The agent split disappeared                                                                                                             | `<Space>aa` shows it. `<Space>as` lists every running session                                                                                                                                          |
| Neovim quit or crashed                                                                                                                  | Inside tmux the agents keep running. Reopen `nvim` in the same directory, `<Space>qs`, then `<Space>aa` reattaches                                                                                     |
| Worktree tabs are gone after a restart                                                                                                  | Sessions save the first tab only. Reopen each task with `<Space>Ww`                                                                                                                                    |
| Text went to the wrong agent                                                                                                            | Sends don't press Enter. Go to that agent, clear the input, and send again from the right tab                                                                                                          |
| `<Space>aa` says `grok is not installed`                                                                                                | Install Grok, or press `<Space>as` to pick another agent, or set `vim.g.agent`                                                                                                                         |
| `<Space>aa` says `No agent CLI found`                                                                                                   | Neither `grok` nor `claude` is on `PATH`. Install one, or set `vim.g.agent`                                                                                                                            |
| `<Space>aa` says `Unknown agent`                                                                                                        | sidekick has no tool with that name. See section 2, "Work: kitty and Grok"                                                                                                                             |
| `<C-.>` does nothing                                                                                                                    | The terminal doesn't send it. Use `<Space>aa` and `<C-h>` `<C-l>`                                                                                                                                      |
| "Agent changed N files" when no agent ran                                                                                               | The notice fires for any change on disk to an open buffer, such as a branch switch. Ignore it                                                                                                          |
| The review tab is empty, but the work exists                                                                                            | The work is committed. Use `<Space>gm` or `<Space>Wr`                                                                                                                                                  |
| `git push` in a task worktree fails with `fatal: '/dev/null/push-blocked-use-<Space>Wp-in-nvim' does not appear to be a git repository` | That is the push guard. Review, commit, then press `<Space>Wp`                                                                                                                                         |
| `<Space>Wp` fails with an authentication error                                                                                          | git can't ask for a password inside Neovim. Load your SSH key in ssh-agent or set up a credential helper, then press `<Space>Wp` again                                                                 |
| `<Space>gn` says `No checkpoint yet`                                                                                                    | Press `<Space>gc` first                                                                                                                                                                                |
| Startup is slow on WSL                                                                                                                  | Set `appendWindowsPath = false` (section 2)                                                                                                                                                            |
| A plugin update broke something                                                                                                         | Roll back the lockfile, as below                                                                                                                                                                       |

### Roll back a plugin update

From `:h vim.pack`, "Revert plugin after an update". It needs the lockfile committed (section 2, step 6).

1. In a shell, run `git -C ~/.config/nvim checkout HEAD -- nvim-pack-lock.json`.
2. In Neovim, run `:restart`.
3. Run `:packupdate ++offline ++lockfile`. Read the confirmation tab and confirm with `:write`.
4. If codediff changed, run `:CodeDiff install`.

## 8. Everyday editing and navigation

The agent does most of the typing. You still read, jump, and fix small things all day. This section covers the keys that support the loop. Section 9 has the full list.

### Find files and text

| Need                                                            | Key                       |
| --------------------------------------------------------------- | ------------------------- |
| Any file, ranked by use                                         | `<Space><Space>`          |
| All files, or git-tracked files                                 | `<Space>ff`, `<Space>fg`  |
| The files the agent changed                                     | `<Space>fm`               |
| Recent files anywhere, or here                                  | `<Space>fr`, `<Space>fR`  |
| Open buffers                                                    | `<Space>,` or `<Space>fb` |
| Grep the project                                                | `<Space>/`                |
| Grep the word under the cursor, or the selection                | `<Space>sw`               |
| Lines in this buffer, or grep in open buffers                   | `<Space>sb`, `<Space>sB`  |
| Reopen the last picker where you left it                        | `<Space>'`                |
| Search and replace across files, with a preview of every change | `<Space>sr`               |
| TODO, FIX, and HACK comments in the project                     | `<Space>st`               |

Every picker works the same way. Type to filter, move with `<C-j>` and `<C-k>`, and open with `<CR>`. Mark several items and send them to the quickfix list, then walk the list with `]q` and `[q`. The picker keys may change as the config moves closer to LazyVim, so don't learn them from this page. Press `<Esc>` and then `?` in any picker for the live list.

### The explorer

`<Space>e` toggles the explorer at the project root. `<Space>E` opens it at the current file's directory. `-` reveals the current file in the tree and moves the cursor there, so `-` then `r` renames the file you are in. `<C-l>` goes back to the code. `:q` in the last file closes the tree too and quits Neovim. Inside the explorer you add, rename, delete, move, and copy files with single letters, and the tree shows the git state of each file. Files the agent creates appear without a refresh. Press `?` in the explorer for the live list. `<Esc>` in the tree closes it, as in LazyVim.

### Buffers and tabs

- The buffer bar shows open files, with the file you are in highlighted. `<S-h>` and `<S-l>` move left and right, as in LazyVim. Quickfix lists, terminals, and directories never get a tab.
- `<Space>bb` flips to the file you were in before. ``<Space>` `` does the same.
- `<Space>bj` shows a letter on each tab. Press the letter to jump there.
- `<Space>bd` closes the file and keeps the window. `<Space>bD` closes the window too. `<Space>bo` closes every other file. `<Space>bp` pins a file, and pins survive a session restore.
- Tabs hold tasks: one tab per worktree, plus the review tab when it is open. `<Space>Ww` jumps to a task. `gt` and `gT` cycle tabs.

### Harpoon

Harpoon keeps a short, ordered list of the files you return to all day, separate from the buffer bar.

- `<Space>H` adds the current file to the list.
- `<Space>1` to `<Space>9` jump to file 1 to 9 of the list.
- `<Space>h` opens the list. Reorder it by moving lines, delete a line to drop a file, and press `<CR>` to open one. Closing the menu saves it.

The list belongs to the project directory, so each worktree tab has its own list and the list survives a restart. A good habit: pin the two or three files the task is about, then let the agent work while you jump between them with `<Space>1` and `<Space>2`.

### Windows

- `<C-h>` `<C-j>` `<C-k>` `<C-l>` move between windows, also from inside the agent.
- `<C-Up>` `<C-Down>` `<C-Left>` `<C-Right>` resize the current window by 2. Hold the key down to keep resizing.
- `<Space>-` splits below. `<Space>|` splits right.
- `<Space>uZ` zooms the current window and restores it on the second press. Zoom the review tab or the agent when you need the width.
- `<Space>w` opens window mode. It lists every window key, and keys repeat until `<Esc>`:

  | Key in window mode | Does                                                   |
  | ------------------ | ------------------------------------------------------ |
  | `>` `<`            | Wider, narrower                                        |
  | `+` `-`            | Taller, shorter                                        |
  | `=`                | Make all windows the same size                         |
  | `_` `\|`           | Maximize height, maximize width                        |
  | `o`                | Close every other window                               |
  | `x`                | Swap with the next window                              |
  | `H` `J` `K` `L`    | Move the window to the far left, bottom, top, or right |
  | `m`                | Zoom                                                   |
  | `q`                | Close the window                                       |

### Code intelligence

| Need                                                                 | Key                          |
| -------------------------------------------------------------------- | ---------------------------- |
| Definition, references, implementation, type definition, declaration | `gd`, `gr`, `gI`, `gy`, `gD` |
| Hover documentation                                                  | `K`                          |
| Code action, rename                                                  | `<Space>ca`, `<Space>cr`     |
| Format the buffer or selection                                       | `<Space>cf`                  |
| Next and previous error                                              | `]e`, `[e`                   |
| Next and previous diagnostic of any severity                         | `]d`, `[d`                   |
| Diagnostics of the line                                              | `<Space>xd`                  |
| Symbols in the file, in the workspace                                | `<Space>ss`, `<Space>sS`     |
| Next and previous use of the word under the cursor                   | `]]`, `[[`                   |
| Inlay hints, diagnostic virtual lines                                | `<Space>uh`, `<Space>uv`     |

Python uses basedpyright for types and ruff for lint diagnostics, installed with `:MasonInstall basedpyright ruff`. Each server starts only when its binary is installed.

Completion uses the blink defaults. `<C-y>` accepts, `<C-n>` and `<C-p>` move, `<C-space>` opens the menu or the docs, and `<C-e>` cancels. `<Tab>` jumps to the next snippet field.

### Motion and text objects

- `s`, `S` and `c` are native Vim. In visual mode `s` and `c` both replace the selection. In normal mode `s` substitutes the character under the cursor and `S` the whole line. Jump with search (`/`), `]f`/`[f` and the pickers.
- `]f` `[f` jump to the next and previous function, `]a` `[a` to arguments. `]c` `[c` jump to classes in code and to changes in a diff window.
- `[x` jumps to the start of the enclosing scope. The context lines at the top of the window show where you are.
- Text objects: `af` `if` function, `ac` `ic` class, `ao` `io` block, `aa` `ia` argument, `aq` `iq` quote, `ab` `ib` bracket, `at` `it` tag, `ai` `ii` indent scope, `ih` hunk. Combine them with an operator, such as `daf` to delete a function or `cia` to change an argument.
- Surround: `gsa` adds, `gsd` deletes, `gsr` replaces. Examples: `gsaiw"` wraps a word in quotes, `gsd"` removes quotes, `gsr"'` changes double quotes to single.
- `gcc` toggles a line comment. `gc` with a motion or selection comments a range.

### Run things

- `<Space>rs` runs any shell command. `<Space>rr` runs a task template. `<Space>rl` reruns the last task. `<Space>rt` opens the task list.
- `<Space>rm` runs `:make` into the quickfix list.
- `:terminal` opens a plain shell in Neovim when you need one.

### Sessions and toggles

- Sessions are saved per directory and git branch. `<Space>qs` restores the session for here. `<Space>qS` picks any session. `<Space>qd` skips saving on exit. `<Space>qq` quits.
- `<Space>u` holds the toggles. Their which-key labels say what pressing them does, such as **Enable wrap**.
- `<Space>uf` turns format on save off everywhere, `<Space>uF` for this buffer only. Use it in a file with a formatting style you must not change.

### Find anything you forgot

- `<Space>` and wait: which-key shows every group.
- `<Space>?` or `<Space>sk`: search keys by description.
- `<Space>sC`: search commands. `<Space>sc` is the command history.
- `g?` in the review tab, the task list, and the debug view lists that window's keys.
- `<Space>n`: notification history, for a notice you missed.

## 9. The complete key reference

Leader is `<Space>`. Keys are grouped as which-key groups them. The last column says when to reach for each key.

### Top level

| Key                                                                                                | Does                                | Reach for it when                                     |
| -------------------------------------------------------------------------------------------------- | ----------------------------------- | ----------------------------------------------------- |
| `<Space><Space>`                                                                                   | Find a file: open, recent, project  | You want a file. This is the default way              |
| `<Space>/`                                                                                         | Grep the project, live              | You know a string, not a file                         |
| `<Space>,`                                                                                         | Buffers                             | You want one of the files you have open               |
| `<Space>'`                                                                                         | Resume the last picker              | You closed a picker and want it back                  |
| `<Space>?`                                                                                         | Search keymaps                      | You forgot a key                                      |
| `<Space>:`                                                                                         | Command history                     | You want to rerun an ex command                       |
| `<Space>e`                                                                                         | Explorer at the project root        | You want the tree, or to add, move, or delete files   |
| `<Space>E`                                                                                         | Explorer at this file's directory   | Working deep in one folder                            |
| ``<Space>` ``                                                                                      | Switch to the other buffer          | Flipping between two files. Same as `<Space>bb`       |
| `<Space>H`                                                                                         | Add this file to harpoon            | You will come back to this file often                 |
| `<Space>h`                                                                                         | Harpoon menu: reorder, delete, open | Tidying the list                                      |
| `<Space>1` `<Space>2` `<Space>3` `<Space>4` `<Space>5` `<Space>6` `<Space>7` `<Space>8` `<Space>9` | Jump to harpoon file 1 to 9         | Moving between the files of the task                  |
| `<Space>n`                                                                                         | Notification history                | You missed a notice, such as "Agent changed N files"  |
| `<Space>w`                                                                                         | Window mode                         | You resize or move windows with several keys in a row |
| `<Space>-`                                                                                         | Split below                         | You want two files stacked                            |
| `<Space>\|`                                                                                        | Split right                         | You want two files side by side                       |

### `<Space>a` agent

| Key         | Does                                                       | Reach for it when                                                      |
| ----------- | ---------------------------------------------------------- | ---------------------------------------------------------------------- |
| `<Space>aa` | Show or hide the default agent. Starts it for this project | Starting work, or making room on screen                                |
| `<Space>as` | Pick any installed agent or running session                | You want a different agent, or a session that is hidden                |
| `<Space>aq` | Detach the agent. It keeps running in tmux                 | You want the split gone but the agent alive. Without tmux this ends it |
| `<Space>at` | Send the location of the cursor or selection               | Pointing the agent at code                                             |
| `<Space>ar` | Review comment on the line or selection                    | Reviewing a hunk you want changed                                      |
| `<Space>av` | Send the selected text (visual mode)                       | The text is not in a readable file                                     |
| `<Space>af` | Send the file                                              | "Look at this file"                                                    |
| `<Space>ab` | Send all open buffers                                      | Your open files are the context                                        |
| `<Space>ax` | Send the file's diagnostics                                | Errors in this file                                                    |
| `<Space>aX` | Send all diagnostics                                       | Errors across the project                                              |
| `<Space>aQ` | Send the quickfix list                                     | Test or build failures                                                 |
| `<Space>ap` | Prompt library                                             | A canned request: explain, fix, tests, review                          |
| `<C-.>`     | Focus the agent. In the agent it hides the split           | Jumping into the agent from the code                                   |

### `<Space>W` worktree tasks

| Key         | Does                                                       | Reach for it when                                        |
| ----------- | ---------------------------------------------------------- | -------------------------------------------------------- |
| `<Space>Wn` | New task: the branch you name, a worktree, a tab, an agent | Any task bigger than a few lines, or running in parallel |
| `<Space>Ww` | Pick a task                                                | Switching tasks, or checking their state                 |
| `<Space>Wr` | Review the task branch against its base                    | Final review before you push                             |
| `<Space>Wp` | Push the branch and offer the merge request link. Asks     | The task is reviewed and committed                       |
| `<Space>Wd` | Remove this worktree, then the branch. Asks at each step   | The merge request is merged, or the task is abandoned    |

In the `<Space>Ww` picker: `<CR>` opens, `<C-e>` reviews, `<C-o>` pushes, `<C-x>` removes. Push is not on `<C-p>`, because `<C-p>` moves up the list in every picker.

### `<Space>g` git and review

| Key          | Does                                                      | Reach for it when                                             |
| ------------ | --------------------------------------------------------- | ------------------------------------------------------------- |
| `<Space>gd`  | Review tab with all changes, live                         | Reviewing while the agent works                               |
| `<Space>gD`  | Review tab with staged changes only                       | Checking what you approved before a commit                    |
| `<Space>gH`  | Review tab against `HEAD`                                 | Seeing everything since the last commit                       |
| `<Space>gm`  | Review tab: this branch against the default branch        | Seeing what a PR will show                                    |
| `<Space>gc`  | Save a checkpoint                                         | You finished a review pass                                    |
| `<Space>gn`  | Review what changed since the checkpoint                  | Starting the next review pass                                 |
| `<Space>gs`  | Git status picker                                         | Seeing every changed file, as in LazyVim. Same as `<Space>fm` |
| `<Space>gS`  | Git stash picker                                          | Finding something you stashed                                 |
| `<Space>ghs` | Stage the hunk or the selected lines                      | Approving a hunk                                              |
| `<Space>ghr` | Discard the hunk or the selected lines                    | Rejecting a hunk                                              |
| `<Space>ghu` | Undo the last stage. In the review tab, unstage the hunk  | You approved a hunk by mistake                                |
| `<Space>ghS` | Stage the file                                            | Approving a whole file you read                               |
| `<Space>ghR` | Reset the file                                            | Rejecting a whole file                                        |
| `<Space>ghp` | Preview the hunk inline                                   | Reading one hunk without the review tab                       |
| `<Space>ghb` | Blame the line                                            | You want to know who changed a line and why                   |
| `<Space>ghB` | Blame the file in a panel                                 | You want the blame for every line                             |
| `<Space>ghd` | Diff the file against the index                           | A quick split diff of one file                                |
| `<Space>ghD` | Diff the file against the last commit                     | Same, including what you staged                               |
| `<Space>ghl` | List the unstaged hunks in a picker                       | Listing every unreviewed hunk                                 |
| `<Space>gw`  | Toggle word diff                                          | A long line changed in a small way                            |
| `<Space>gf`  | File history, or history of the selected lines            | Finding when a behavior started                               |
| `<Space>gl`  | Repository log                                            | Reading the commits of a run                                  |
| `<Space>gg`  | lazygit                                                   | Commit, amend, rebase, push                                   |
| `<Space>gL`  | lazygit log for the file                                  | Exploring one file's commits in lazygit                       |
| `<Space>ge`  | Focus the review tab's file list (review tab only)        | Jumping back to the list of files                             |
| `<Space>gE`  | Show or hide the review tab's file list (review tab only) | You want the full width for the diff                          |

### `<Space>c` code

| Key         | Does                           | Reach for it when                                        |
| ----------- | ------------------------------ | -------------------------------------------------------- |
| `<Space>ca` | Code action                    | The language server offers a fix or import               |
| `<Space>cr` | Rename the symbol              | Renaming across the project                              |
| `<Space>cf` | Format the buffer or selection | Formatting by hand, such as after format on save was off |
| `<Space>cl` | Lint now                       | Checking a file before you send it                       |
| `<Space>ci` | LSP info                       | A language server seems missing                          |
| `<Space>cI` | Formatter info                 | Format on save does nothing                              |
| `<Space>cR` | Restart the language servers   | Diagnostics look stale after big agent edits             |

### `<Space>t` test

| Key         | Does                                   | Reach for it when                     |
| ----------- | -------------------------------------- | ------------------------------------- |
| `<Space>tr` | Run the nearest test                   | Checking the one test the agent wrote |
| `<Space>tt` | Run the file's tests                   | Checking a package                    |
| `<Space>tT` | Run all tests in the working directory | Before a commit                       |
| `<Space>tl` | Rerun the last test                    | After the agent's next fix            |
| `<Space>td` | Debug the nearest test                 | The test fails and you can't see why  |
| `<Space>ts` | Test summary tree                      | Seeing the state of every test        |
| `<Space>to` | Test output in a float                 | Reading why a test failed             |
| `<Space>tO` | Test output panel                      | Keeping test output open              |
| `<Space>tw` | Watch the file's tests                 | Tests rerun while the agent edits     |
| `<Space>tS` | Stop the tests                         | A test hangs                          |

The test keys run Go tests through neotest. For other languages, run the test command with `<Space>rs` or `<Space>rr`.

### `<Space>r` run

| Key         | Does                                         | Reach for it when                                   |
| ----------- | -------------------------------------------- | --------------------------------------------------- |
| `<Space>rr` | Run a task from a template                   | npm, cargo, make, just, or VS Code tasks            |
| `<Space>rs` | Run a shell command. Failures go to quickfix | Any one-off check, such as a test suite or a linter |
| `<Space>rl` | Rerun the last task                          | The next round of a fix loop                        |
| `<Space>rt` | Task list                                    | Reading task output or status                       |
| `<Space>ra` | Task action                                  | Restarting, stopping, or disposing a task           |
| `<Space>rm` | `:make` into quickfix                        | The project builds with make                        |

### `<Space>d` debug

| Key         | Does                         | Reach for it when                                   |
| ----------- | ---------------------------- | --------------------------------------------------- |
| `<Space>db` | Toggle a breakpoint          | Stopping at a line                                  |
| `<Space>dB` | Conditional breakpoint       | Stopping only when a condition holds                |
| `<Space>dc` | Continue, or start a session | Starting the debugger or moving to the next stop    |
| `<Space>dC` | Run to the cursor            | Skipping ahead without a breakpoint                 |
| `<Space>di` | Step into                    | Entering a call                                     |
| `<Space>do` | Step over                    | Running a line                                      |
| `<Space>dO` | Step out                     | Leaving the current function                        |
| `<Space>dl` | Run the last configuration   | Repeating the last debug run                        |
| `<Space>dt` | Terminate                    | Ending the session                                  |
| `<Space>dv` | Toggle the debug view        | Showing or hiding variables, watches, and the stack |
| `<Space>dw` | Watch an expression          | Following a value across steps                      |
| `<Space>de` | Evaluate under the cursor    | Reading one value                                   |

### `<Space>f` find

| Key         | Does                                     | Reach for it when                                             |
| ----------- | ---------------------------------------- | ------------------------------------------------------------- |
| `<Space>ff` | Files                                    | You want every file, not the ranked list                      |
| `<Space>fF` | Files in the cwd                         | Same as `<Space>ff` here, because the cwd is the project root |
| `<Space>fb` | Buffers                                  | Same as `<Space>,`                                            |
| `<Space>fe` | Explorer at the project root             | Same as `<Space>e`                                            |
| `<Space>fE` | Explorer at this file's directory        | Same as `<Space>E`                                            |
| `<Space>fg` | Git-tracked files                        | You want to skip build output                                 |
| `<Space>fm` | Changed and new files, with diff preview | Seeing everything the agent touched                           |
| `<Space>fr` | Recent files everywhere                  | Going back to another project's file                          |
| `<Space>fR` | Recent files in this directory           | Going back to recent work                                     |
| `<Space>fp` | Projects                                 | Switching projects                                            |
| `<Space>fc` | Config files                             | Changing this config                                          |
| `<Space>fn` | New file                                 | A scratch buffer                                              |
| `<Space>fy` | Copy the relative path                   | Pasting a path into a prompt or a ticket                      |

### `<Space>s` search

| Key         | Does                                                                      | Reach for it when                                           |
| ----------- | ------------------------------------------------------------------------- | ----------------------------------------------------------- |
| `<Space>sg` | Grep, live                                                                | Same as `<Space>/`                                          |
| `<Space>sw` | Grep the word or selection                                                | Finding every use of a name                                 |
| `<Space>sb` | Lines in the buffer                                                       | Jumping within a long file                                  |
| `<Space>sB` | Grep open buffers                                                         | Searching only your working set                             |
| `<Space>sd` | Diagnostics in the workspace                                              | Seeing every error after agent edits                        |
| `<Space>sD` | Diagnostics in the buffer                                                 | Errors in this file only                                    |
| `<Space>ss` | Symbols in the buffer                                                     | Jumping to a function in this file                          |
| `<Space>sS` | Symbols in the workspace                                                  | Jumping to a type anywhere                                  |
| `<Space>sh` | Help pages                                                                | Reading Neovim or plugin help                               |
| `<Space>sk` | Keymaps                                                                   | Same as `<Space>?`                                          |
| `<Space>sc` | Command history                                                           | Rerunning an ex command                                     |
| `<Space>sC` | Commands                                                                  | You remember a command's name, not its key                  |
| `<Space>s/` | Search history                                                            | Repeating an old `/` search                                 |
| `<Space>sa` | Autocmds                                                                  | Debugging what runs on an event                             |
| `<Space>sH` | Highlight groups                                                          | Adjusting colors                                            |
| `<Space>si` | Icons                                                                     | Finding a Nerd Font glyph                                   |
| `<Space>sl` | Location list                                                             | Picking from the location list with a preview               |
| `<Space>sM` | Man pages                                                                 | Reading a man page inside Neovim                            |
| `<Space>sr` | Search and replace across files (grug-far). In visual mode, the selection | A rename the LSP can't do, such as a string or a config key |
| `<Space>st` | Todo comments                                                             | Finding the TODOs the agent or you left                     |
| `<Space>sT` | Only TODO, FIX, and FIXME                                                 | Finding the ones that block a merge                         |
| `<Space>sq` | Quickfix list                                                             | Picking from the quickfix list with a preview               |
| `<Space>sm` | Marks                                                                     | Jumping to a mark                                           |
| `<Space>sj` | Jumps                                                                     | Going back to where you were                                |
| `<Space>su` | Undo history                                                              | Getting back an earlier state of a buffer                   |
| `<Space>s"` | Registers                                                                 | Pasting something you yanked earlier                        |
| `<Space>sn` | Notifications                                                             | Searching past notices                                      |
| `<Space>sR` | Resume the last picker                                                    | Same as `<Space>'`                                          |

### `<Space>b` buffers

| Key         | Does                               | Reach for it when                        |
| ----------- | ---------------------------------- | ---------------------------------------- |
| `<Space>bb` | Switch to the other buffer         | Flipping between two files               |
| `<Space>ba` | Same as `<Space>bb`                | Older habit from this config             |
| `<Space>bj` | Pick a buffer tab by letter        | Many buffers are open                    |
| `<Space>bd` | Delete the buffer, keep the window | Closing a file                           |
| `<Space>bD` | Delete the buffer and its window   | Closing a split along with its file      |
| `<Space>bo` | Delete the other buffers           | The buffer bar is full                   |
| `<Space>bp` | Pin or unpin the buffer            | Keeping a file through a cleanup         |
| `<Space>bP` | Delete the unpinned buffers        | Clearing everything but the pinned files |
| `<Space>br` | Delete the buffers to the right    | Trimming the bar                         |
| `<Space>bl` | Delete the buffers to the left     | Trimming the bar                         |

### `<Space>x` diagnostics and quickfix

| Key         | Does                     | Reach for it when                                     |
| ----------- | ------------------------ | ----------------------------------------------------- |
| `<Space>xx` | Diagnostics to quickfix  | Walking every error, or sending them with `<Space>aQ` |
| `<Space>xq` | Toggle quickfix          | Showing or hiding failures                            |
| `<Space>xl` | Toggle the location list | Showing or hiding the location list                   |
| `<Space>xd` | Diagnostics of the line  | Reading a long error message                          |

### `<Space>u` toggles

| Key         | Does                        | Reach for it when                              |
| ----------- | --------------------------- | ---------------------------------------------- |
| `<Space>uw` | Wrap                        | Reading long lines                             |
| `<Space>ur` | Relative numbers            | Pairing, or reading line numbers aloud         |
| `<Space>us` | Spell                       | Writing prose                                  |
| `<Space>ud` | Diagnostics                 | Diagnostics are noise for now                  |
| `<Space>uv` | Diagnostic virtual lines    | Reading full diagnostics under the line        |
| `<Space>uh` | Inlay hints                 | Seeing parameter names and types               |
| `<Space>ug` | Indent guides               | Deeply nested code                             |
| `<Space>uf` | Format on save, everywhere  | A repository with a format you must not change |
| `<Space>uF` | Format on save, this buffer | One file that must not change format           |
| `<Space>uZ` | Zoom the window             | You need the full screen for one window        |
| `<Space>uu` | Undotree                    | Recovering an earlier state of a buffer        |
| `<Space>uC` | Colorscheme picker          | Trying another theme for the session           |

### `<Space>q` session

| Key         | Does                                              | Reach for it when                        |
| ----------- | ------------------------------------------------- | ---------------------------------------- |
| `<Space>qs` | Restore the session for this directory and branch | Starting the day                         |
| `<Space>qS` | Pick a session                                    | Resuming another project or branch       |
| `<Space>qd` | Don't save the session on exit                    | You made a mess and want the old session |
| `<Space>qq` | Quit all                                          | Ending the day. tmux keeps the agents    |

### Keys without the leader

| Key                             | Does                                                                   | Reach for it when                                           |
| ------------------------------- | ---------------------------------------------------------------------- | ----------------------------------------------------------- |
| `<C-h>` `<C-j>` `<C-k>` `<C-l>` | Move between windows, also from the agent                              | Always                                                      |
| `<C-Up>` `<C-Down>`             | Taller, shorter window                                                 | Resizing                                                    |
| `<C-Left>` `<C-Right>`          | Narrower, wider window                                                 | Resizing the agent split or the code                        |
| `<C-w>m`                        | Zoom the window                                                        | Same as `<Space>uZ`                                         |
| `<C-s>`                         | Save (normal and visual mode)                                          | After your own edits. In insert mode it shows the signature |
| `<Esc>`                         | Clear the search highlight                                             | After a search                                              |
| `-`                             | Reveal this file in the explorer and move the cursor there             | Seeing where a file sits, or renaming it                    |
| `<S-h>` `<S-l>`                 | Previous, next buffer                                                  | Moving along the buffer bar                                 |
| `[b` `]b`                       | Previous, next buffer                                                  | Same as `<S-h>` `<S-l>`                                     |
| `[B` `]B`                       | Move the buffer tab left, right                                        | Ordering the buffer bar                                     |
| `]]` `[[`                       | Next, previous use of the word                                         | Following a variable                                        |
| `]e` `[e`                       | Next, previous error                                                   | Walking errors                                              |
| `]d` `[d`                       | Next, previous diagnostic                                              | Walking all diagnostics                                     |
| `]q` `[q`                       | Next, previous quickfix item                                           | Walking failures or grep results                            |
| `]t` `[t`                       | Next, previous todo comment                                            | Walking the TODOs in a file                                 |
| `]T` `[T`                       | Next, previous failed test                                             | After a test run                                            |
| `]f` `[f`                       | Next, previous function start                                          | Moving by function                                          |
| `]F` `[F`                       | Next, previous function end                                            | Moving to the end of a function                             |
| `]c` `[c`                       | Next, previous class start. In a diff window, next and previous change | Moving by class, or by change                               |
| `]C` `[C`                       | Next, previous class end                                               | Moving to the end of a class                                |
| `]a` `[a`                       | Next, previous argument                                                | Editing argument lists                                      |
| `]A` `[A`                       | Next, previous argument end                                            | Same, at the end                                            |
| `[x`                            | Jump to the start of the scope                                         | Finding which function you are in                           |
| `]h` `[h`                       | Next, previous hunk (git buffers)                                      | Reviewing in a normal buffer                                |
| `gd` `gr` `gI` `gy` `gD`        | Definition, references, implementation, type definition, declaration   | Reading code                                                |
| `K`                             | Hover                                                                  | Reading the docs of a symbol                                |
| `gO`                            | Document symbols                                                       | An outline of the file                                      |
| `gsa` `gsd` `gsr`               | Add, delete, replace surrounding                                       | Quotes, brackets, tags                                      |
| `gc` `gcc`                      | Comment a range, a line                                                | Commenting out code                                         |

### The dashboard

Source: `lua/config/ui.lua`.

| Key | Does                        |
| --- | --------------------------- |
| `f` | Find a file in this project |
| `r` | Recent files here           |
| `g` | Grep                        |
| `a` | Agent for this project      |
| `d` | Review changes              |
| `s` | Restore the session         |
| `p` | Projects                    |
| `c` | Config files                |
| `q` | Quit                        |

### In the agent split

Source: sidekick defaults in `sidekick.nvim/lua/sidekick/config.lua`, and `lua/config/agent.lua`.

| Key     | Does                                                             |
| ------- | ---------------------------------------------------------------- |
| `<C-h>` | Go back to the code, keep the agent open                         |
| `<C-z>` | Go back to the previous window, keep the agent open              |
| `<C-.>` | Hide the split                                                   |
| `<C-f>` | Pick a file to mention                                           |
| `<C-p>` | Insert a prompt or context item                                  |
| `<C-q>` | Enter normal mode, to scroll, search, or yank the agent's output |
| `q`     | In normal mode, hide the split                                   |
| `<CR>`  | In normal mode, send Enter and return to typing                  |

`<C-b>` is left to the agent. Claude uses it to background a task.

### In the review tab

Source: `codediff.nvim/lua/codediff/config.lua` defaults, with the overrides in `lua/config/git.lua`. Press `g?` in the review tab for the live list.

| Key          | Does                                                                            |
| ------------ | ------------------------------------------------------------------------------- |
| `]c` `[c`    | Next, previous hunk, across files                                               |
| `]f` `[f`    | Next, previous file                                                             |
| `<Space>ghs` | Stage the hunk                                                                  |
| `<Space>ghu` | Unstage the hunk                                                                |
| `<Space>ghr` | Discard the hunk                                                                |
| `-`          | Stage or unstage the file                                                       |
| `gS`         | Switch between the staged and unstaged version of a file that is in both groups |
| `do` `dp`    | Get the change from the other side, put it to the other side                    |
| `gf`         | Open the file in the previous tab                                               |
| `ih`         | Hunk text object                                                                |
| `gm`         | Align moved code in the other pane                                              |
| `t`          | Side-by-side or inline                                                          |
| `gc`         | Compact view: fold unchanged code                                               |
| `<Space>ge`  | Focus the file list                                                             |
| `<Space>gE`  | Show or hide the file list                                                      |
| `g?`         | Show all keys                                                                   |
| `q`          | Close the review tab                                                            |

In the file list of the review tab:

| Key            | Does                                  |
| -------------- | ------------------------------------- |
| `<CR>`         | Open the file's diff                  |
| `K`            | Hover details                         |
| `R`            | Refresh                               |
| `i`            | List or tree view                     |
| `S`            | Stage all                             |
| `U`            | Unstage all                           |
| `X`            | Discard the file's changes            |
| `gu`           | Show or hide the Changes group        |
| `gs`           | Show or hide the Staged Changes group |
| `za` `zo` `zc` | Toggle, open, close a folder          |

### In the conflict view

Source: `codediff.nvim/lua/codediff/config.lua`, conflict keymaps. _Inferred_, not run on this machine.

| Key                                             | Does                                     |
| ----------------------------------------------- | ---------------------------------------- |
| `]x` `[x`                                       | Next, previous conflict                  |
| `<Space>ct`                                     | Accept incoming                          |
| `<Space>co`                                     | Accept current                           |
| `<Space>cb`                                     | Accept both                              |
| `<Space>cx`                                     | Discard both, keep the base              |
| `<Space>cT` `<Space>cO` `<Space>cB` `<Space>cX` | The same for every conflict in the file  |
| `2do` `3do`                                     | Get the hunk from incoming, from current |

### In a picker

Source: `snacks.nvim/lua/snacks/picker/config/defaults.lua` and `sources.lua`. These are the plugin defaults as of this writing. The config may override some of them. `?` in the picker's normal mode shows the live list.

| Key                     | Does                                                  |
| ----------------------- | ----------------------------------------------------- |
| `<CR>`                  | Open                                                  |
| `<C-j>` `<C-k>`         | Move down, up                                         |
| `<C-v>` `<C-s>` `<C-t>` | Open in a vertical split, a split, a tab              |
| `<Tab>`                 | Mark the item and move down                           |
| `<C-a>`                 | Mark all                                              |
| `<C-q>`                 | Send the marked items, or all, to quickfix            |
| `<C-d>` `<C-u>`         | Scroll the list                                       |
| `<C-f>` `<C-b>`         | Scroll the preview                                    |
| `<A-p>`                 | Toggle the preview                                    |
| `<A-m>`                 | Maximize the picker                                   |
| `<A-h>` `<A-i>`         | Show hidden files, ignored files                      |
| `<C-g>`                 | Switch grep between live and filter mode              |
| `<Esc>`                 | Close. In the input's normal mode, `?` lists all keys |

In the `<Space>fm` picker, `<Tab>` stages the file and `<C-r>` restores it.

### In the explorer

Source: `snacks.nvim/lua/snacks/picker/config/sources.lua`. These are the plugin defaults as of this writing. The config may override some of them. `?` in the explorer shows the live list.

| Key        | Does                                          |
| ---------- | --------------------------------------------- |
| `l` `<CR>` | Open the file or folder                       |
| `h`        | Close the folder                              |
| `<BS>`     | Go to the parent directory                    |
| `a`        | Add a file, or a folder with a trailing slash |
| `r`        | Rename                                        |
| `d`        | Delete                                        |
| `m`        | Move                                          |
| `c`        | Copy                                          |
| `y` `p`    | Yank, paste files                             |
| `o`        | Open with the system application              |
| `H` `I`    | Show hidden files, ignored files              |
| `Z`        | Close all folders                             |
| `]g` `[g`  | Next, previous changed file                   |
| `]e` `[e`  | Next, previous file with an error             |
| `P`        | Toggle the preview                            |

### In lazygit

Source: `lazygit -c`, the default configuration of lazygit 0.66.3. Press `?` in lazygit for the keys of the current panel.

| Key        | Panel    | Does                                                         |
| ---------- | -------- | ------------------------------------------------------------ |
| `1` to `5` | any      | Jump to the status, files, branches, commits, or stash panel |
| `?`        | any      | Keys for this panel                                          |
| `q`        | any      | Quit                                                         |
| `z`        | any      | Undo the last git action                                     |
| `P` `p`    | any      | Push, pull                                                   |
| `a`        | files    | Stage or unstage all                                         |
| `c`        | files    | Commit                                                       |
| `A`        | files    | Amend the last commit                                        |
| `<Enter>`  | files    | Open the file to stage single lines or hunks                 |
| `d`        | files    | Open the discard menu for the file                           |
| `n`        | branches | New branch                                                   |
| `R`        | branches | Rename the branch                                            |
| `M`        | branches | Merge into the current branch                                |
| `r`        | branches | Rebase the current branch onto this one                      |
| `s`        | commits  | Squash into the commit below                                 |
| `F`        | commits  | Create a fixup commit for this commit                        |
| `S`        | commits  | Squash all fixup commits above                               |
| `i`        | commits  | Start an interactive rebase                                  |

The space bar stages the file or line under the cursor.

### In the test summary, the task list, and the debug view

| Window                     | Keys                                                                                 | Source                                  |
| -------------------------- | ------------------------------------------------------------------------------------ | --------------------------------------- |
| Test summary (`<Space>ts`) | `r` run, `d` debug, `o` output, `J` `K` next and previous failure, `?` help          | `neotest/lua/neotest/config/init.lua`   |
| Task list (`<Space>rt`)    | `<CR>` action menu, `o` open output, `dd` dispose, `p` preview, `q` close, `g?` help | `overseer.nvim/lua/overseer/config.lua` |
| Debug view (`<Space>dv`)   | `g?` lists the keys of the current section                                           | `nvim-dap-view/README.md`               |

### Completion, in insert mode

Source: the blink.cmp `default` preset, `blink.cmp/lua/blink/cmp/keymap/presets.lua`.

| Key               | Does                            |
| ----------------- | ------------------------------- |
| `<C-y>`           | Accept                          |
| `<C-n>` `<C-p>`   | Next, previous item             |
| `<C-space>`       | Open the menu, or show the docs |
| `<C-e>`           | Cancel                          |
| `<Tab>` `<S-Tab>` | Next, previous snippet field    |
| `<C-b>` `<C-f>`   | Scroll the docs                 |
| `<C-k>`           | Show or hide the signature      |

## 10. A two-week practice plan

One drill a day, 30 to 60 minutes, on a real repository. Each day ends with an outcome you can check. Week 1 builds the single-agent loop. Week 2 scales it.

### Week 1: one agent, one checkout

| Day | Drill                                                                                                                                                                                                                                                                                                                                                    | Done when                                                                                                                                                     |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Navigation. Open five files with `<Space><Space>`, `<Space>/`, and `<Space>e`. Flip between two of them with `<Space>bb`, and walk the tabs with `<S-h>` `<S-l>`. Pin three files with `<Space>H` and jump between them with `<Space>1` to `<Space>3`. Resize with `<C-Right>` and with `<Space>w` then `>` three times. Find three keys with `<Space>?` | You opened a file by each route, moved between files without the mouse or a picker, and resized a window both ways without looking anything up outside Neovim |
| 2   | Read-only investigation. `<Space>aa`, then the investigation template on a part of the code you don't know. Move with `<C-h>` and `<C-l>`. Point at code with `<Space>at`                                                                                                                                                                                | You checked three of the agent's citations with `gd` or `gr`, and `<Space>fm` is empty                                                                        |
| 3   | The review loop. Ask for a small change. Review in `<Space>gd`. Stage one hunk, reject one, and send one `<Space>ar` comment                                                                                                                                                                                                                             | Your commit holds only the hunks you staged. `<Space>gD` before the commit showed exactly those                                                               |
| 4   | Bug with a repro. Use the bug template on a real or planted bug                                                                                                                                                                                                                                                                                          | The agent showed the failing test, then the passing one, and you reran it with `<Space>tr` or `<Space>rs`                                                     |
| 5   | The test loop. Break a test on purpose. Run it with `<Space>rs`, send the failures with `<Space>aQ`, and rerun with `<Space>rl`                                                                                                                                                                                                                          | The suite is green, and no test was weakened. You checked the test diff                                                                                       |
| 6   | Checkpoints. Review a pass, `<Space>gc`, let the agent continue, then `<Space>gn`                                                                                                                                                                                                                                                                        | You reviewed only the new changes, a new file included                                                                                                        |
| 7   | Refactor. Use the refactor template on one function or module. Do one mechanical rename yourself with `<Space>sr`                                                                                                                                                                                                                                        | The test files are unchanged, the tests pass, the agent showed matching before and after records, and `<Space>st` shows no new TODOs                          |

### Week 2: worktrees, parallel work, and long runs

| Day | Drill                                                                                                                                                                                               | Done when                                                                                                                                                     |
| --- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 8   | The first worktree task, the full flow from section 3. `<Space>Wn` with your team's branch name, review with `<Space>Wr`, commit, `<Space>Wp`, then `<Space>Wd` after the merge                     | You opened the merge request from the link. After the merge, `git worktree list` shows only your main checkout                                                |
| 9   | Two tasks in parallel. Switch with `<Space>Ww`. Save a checkpoint with `<Space>gc` in each tab, let both agents continue, then `<Space>gn` in each. Review each with `<C-e>` in the picker          | Each `<Space>gn` showed only its own task's new changes. Two branches are reviewed and pushed, each with its own MR, and neither contains the other's changes |
| 10  | Debugging. Plant a bug the agent fails to fix on the first try. Find the bad value with `<Space>db`, `<Space>td` or `<Space>dc`, and `<Space>de`. Hand it back with the debugging handback template | The agent fixed it using the fact you found                                                                                                                   |
| 11  | Review a colleague's PR. Use `:CodeDiff pr <number>` or a review worktree, plus the branch review template                                                                                          | You posted a review where you checked every agent finding against the code                                                                                    |
| 12  | A long run while you do something else for two hours. Use the overnight contract                                                                                                                    | You audited the run from the decision log and `<Space>Wr`, and reran the done check yourself                                                                  |
| 13  | Recovery drills. Quit Neovim with an agent running and reattach. Reject a whole file. Restore a file from the checkpoint. Roll back the lockfile from a copy                                        | You did each recovery in under a minute, from section 7, without searching                                                                                    |
| 14  | A real ticket, start to finish, timed                                                                                                                                                               | You opened a small PR with the evidence in the description. You wrote down three prompt changes for next time                                                 |

At work, repeat days 2, 3, and 8 with Grok in kitty before you rely on it. Check that `<Space>aa` starts `grok`, that `<Space>at` reaches it, and that the review tab shows its edits.

## 11. Home and work differences

| Topic                                   | Home: WSL2, Windows Terminal, tmux, Claude Code           | Work: kitty, Grok                                                     | Status at work                    |
| --------------------------------------- | --------------------------------------------------------- | --------------------------------------------------------------------- | --------------------------------- |
| Default agent                           | `claude`, the only one installed                          | Set `vim.g.agent = 'grok'` or `NVIM_AGENT=grok`                       | Inferred                          |
| Agent binary                            | `~/.local/bin/claude`                                     | `grok`. A different name needs a tool entry in `lua/config/agent.lua` | Inferred                          |
| Location format of `<Space>at`          | `@file#L40-58`                                            | `@file :L40-L58`                                                      | Inferred from the sidekick source |
| Agent survives a Neovim restart         | Yes, through tmux                                         | Only with tmux inside kitty. Otherwise use Grok's own resume          | Inferred                          |
| `<Space>aq`                             | Detaches. The agent keeps running                         | Ends the agent without tmux                                           | Inferred from the sidekick source |
| `<C-.>`                                 | Reaches Neovim in tmux. Untested through Windows Terminal | Untested in kitty                                                     | Inferred                          |
| Permission mode                         | Auto mode on this account. `shift+tab` cycles it          | Grok's own auto-approve setting                                       | Inferred                          |
| pstack slash commands                   | Work in Claude Code, with the `pstack:` prefix            | Unverified. Use the plain templates in section 5.2                    | Unverified                        |
| Clipboard                               | Neovim finds `win32yank.exe`                              | OSC 52                                                                | Inferred                          |
| Undercurl                               | The `usstyle` line is in `~/.tmux.conf`                   | kitty supports it without setup                                       | Inferred                          |
| Startup time                            | About 105 ms median, measured                             | Likely faster with no Windows `PATH` lookups                          | Inferred                          |
| Worktree tasks, review tab, checkpoints | Tested                                                    | Same code, independent of the agent                                   | Inferred                          |

What was tested on the home machine, from the verification runs:

- The dashboard, 24-bit color in tmux, which-key, the smart picker, the buffer bar, the explorer picking up new files by itself, `<C-Right>`, and window mode repeating `>`.
- `<Space>aa` starting Claude and warning when Grok is missing, `<C-h>` and `<C-l>` in and out of the agent, `<C-f>` in the agent, and `/exit` ending the agent's tmux session.
- The "Agent changed N files" notice, the review tab refreshing while files change, `<Space>ghs` staging exactly one hunk in the review tab and in a normal buffer, lazygit opening and closing, `<Space>tr` running a Go test, and `<C-.>` reaching Neovim in tmux.
- Worktree tasks: creation with the `.env` copy, the tab and its working directory, an agent per task, the first prompt reaching the agent, the picker columns, review against the merge base, and removal with every confirmation. Against a local bare repository standing in for GitLab, not a real GitLab: the push guard (pushes blocked from the task, allowed from the main checkout), `<Space>Wp` (push, merge request link opened, guard off afterward, guard back after a rejected push), and `<Space>Wd` after a simulated squash merge, with and without deleting the remote branch.
- Checkpoints: `<Space>gc` and `<Space>gn`, with a new untracked file included, and `HEAD` and the index untouched. A checkpoint in a linked worktree stays separate from the main checkout's.
- Navigation: `nvim .` opening the tree beside the dashboard, the tree rooted at the repository from a subdirectory, opening a file from the tree, the highlighted active tab, `<S-l>`, `<Space>bb`, `<Space>bj`, `-` moving into the tree, `:q` in the last file quitting Neovim, no blank or directory rows in `<Space><Space>`, and harpoon (`<Space>H`, `<Space>1`, `<Space>2`, `<Space>h`).
- `<Space>sr` opening grug-far, `<Space>st` and `]t` finding TODOs, `<Space>gs` opening the git status picker, and basedpyright attaching to a Python file with `<Space>ss` listing its symbols.
