# Session handoff: design

The design for moving an agent session that is in the middle of its work from the Mac to the devbox, and from the devbox to the Mac.
It is based on the steps used when 03_carrier was moved by hand, the failures that happened there, and the results of tests on the real machines.

## 1. Aim and scope

Let the user move a conversation running in the desktop app on the Mac to the devbox with one request, and continue it **still in the desktop app**.

There are two ways to move a session.

| Way | Where the work continues after the move | How the conversation is carried over | State |
| --- | --- | --- | --- |
| **App way** (main) | A new session opened on the desktop app's SSH connection `remote-workbench` | The SessionStart hook on the devbox loads the result of the official compact | Implemented |
| **tmux way** | A CLI session resumed with `--resume` in tmux on the devbox (phone app, Remote Control) | The whole transcript is copied | Implemented |

Why the app way was chosen (confirmed on the real machines):

- The desktop app's Code tab shows only the sessions the app itself runs. A CLI session resumed with `--resume` in tmux does not show in the list
- `claude remote-control --session-id <id>` cannot attach again to an existing conversation. A long-running server does not show in the app's environment menu either
- `/resume` cannot be used in an app session (it is terminal-only)
- The app can use the devbox only when it starts a **new** session on an SSH connection. So copying the whole conversation was given up, and the conversation is carried over with the result of the official compact

What is moved:

| What is moved | App way | tmux way |
| --- | --- | --- |
| Working tree | The project's files. Includes `.git`, untracked files, working data and the secrets needed to run (`.env`, tfstate, tfvars and so on); does not include caches that can be rebuilt (section 6). The same for both ways | Same as left |
| Conversation | The transcript of a copy that compact was run on (the summary is loaded; the full text is kept for searching) | The transcript itself |
| Running state | A new SSH session is opened in the app | Resumed in tmux on the devbox |

Out of scope:

- Credentials outside the project (`~/.aws`, `~/.kaggle/kaggle.json`, the gh token and so on). They are set up on the devbox once, by a separate procedure
- Automatic merging when both sides were edited at the same time. It is only detected and stopped
- Making our own summary (section 7)

## 2. Basic principles

1. **There is always exactly one writer**. Only one side is the owner. No work is allowed on the side that is not the owner (a hook blocks it)
2. **Transfers are always run by the Mac**. No route is made from the devbox to the Mac. If a machine where agents run unattended 24 hours a day could get into the Mac's shell, a takeover of the devbox would spread the damage to the Mac
3. **The same work as on the Mac can continue on the other side**. Everything inside the project is sent, including secrets and working data. Only caches that can be rebuilt are not sent; they are rebuilt on the other side. The secrets being sent are shown by file name in the summary before the transfer (values are not shown)
4. **Agent-independent**. Processing specific to Claude Code is confined to an adapter
5. **The user's approval is never given on their behalf**. Neither the scripts nor the agent answer confirmation prompts such as folder trust
6. **We do not make our own summary**. The result of the official compact is passed on unmodified, so official improvements are followed as they are

## 3. Usage (requirements as the user sees them)

From any session, ask the `/handoff` skill in natural language.

| # | Where the user acts | Example | Way | Session that takes the request | What actually does the transfer |
| --- | --- | --- | --- | --- | --- |
| A | Mac app | 「このセッションを開発機へ」 ("move this session to the devbox") | App | That session on the Mac | That session (Mac) |
| B | Mac app / phone | 「03_carrier を開発機へ」 ("move 03_carrier to the devbox"), 「〇〇を Mac に戻して」 ("move X back to the Mac") | tmux | The control session on the Mac | The control session (Mac) |
| C | Phone | 「このセッションを Mac に戻して」 ("move this session back to the Mac") | tmux | That session on the devbox | The watcher running on the Mac |
| D | Phone | 「このセッションを開発機へ」 ("move this session to the devbox") | App (tmux if the user asks 「tmux で」, "in tmux") | That session on the Mac (when Remote Control is on) | That session (Mac) |

- **A (app way)**: section 5, "Push the app way". One more session, on the devbox, appears in the desktop app. The original Mac session stays, so the user archives it
- **B and C (tmux way)**: section 5, "tmux way". Kept as the routes from the phone
- **D**: it is a desktop app session, so it goes the app way like A (with Remote Control on for the new session, it can be opened from the phone too). Only when the user asks 「tmux で」 ("in tmux") is `--via tmux` used to go the tmux way
- `handoff push` picks the way by itself from where the session being moved comes from (section 4, "How the way is picked"). A desktop app session never moves the tmux way without the user saying so (if it did, it would not show in the app's list and could not be opened from the Code tab; this requirement was broken in the first version)
- Devbox → Mac is, for now, moved back with a tmux-way pull (on the Mac it is resumed as a CLI). The flow for moving back in the app is not decided (section 11)
- On every route, the transfer requires that **the Mac is awake and connected to the network**

### Reporting the result

The session that took the request returns the following, short enough to read on a phone.

- The name of the session on the other side, and where to open it
- The number of files transferred, and what was excluded
- If it stopped, the reason and what to do

The default is two steps, "confirm, then run". First the dry-run summary is returned, and the real run starts when the user says 「実行して」 ("run it").

## 4. Structure

handoff is a skill whose source of truth is `handoff/` directly under the remote-workbench repository. A copy of it is placed in the hub (`~/project/98_skills/skills/global/handoff/`) and distributed from there.

```
handoff/
  ├── SKILL.md                # instructions for the /handoff skill
  ├── bin/handoff             # entry point (bash)
  ├── lib/
  │   ├── common.sh           # loading settings, logging, running over SSH
  │   ├── workspace.sh        # syncing the working tree (rsync) and scanning for secrets
  │   ├── state.sh            # the owner record (manifest) and requests
  │   ├── app.sh              # app way (push --via app, inbox, session-start)
  │   ├── devbox-tools.sh     # installs terraform, aws and runpodctl on the devbox (used by setup / creds)
  │   └── agents/
  │       ├── claude.sh       # Claude Code adapter
  │       └── codex.sh        # future Codex adapter
  ├── .handoffallow           # keeps this folder's scan hits off the list (pattern definitions, the design document, dummy keys in tests)
  ├── config/handoff.conf.example   # example settings (the real file is ~/.config/workbench/handoff.conf; not under git)
  ├── references/design.md    # this design document
  └── test/
      ├── handoff.bats        # tests (another HOME on the same machine stands in for the devbox)
      └── app.bats            # tests of the app way (the claude command is replaced with a fake)
```

### Commands

```
handoff push <folder|session> [--self] [--session <id>] [--via auto|app|tmux] [--dry-run]   # Mac → devbox (run on the Mac)
handoff pull <folder|session> [--dry-run]                             # devbox → Mac (run on the Mac; tmux way)
handoff request pull [--self]                                         # run on the devbox; asks for a move back to the Mac
handoff watch                                                         # runs continuously on the Mac; picks up the devbox's requests and pulls
handoff status [<folder>] [--repair]                                  # owner, session ID, last sync
handoff control start                                                 # starts the control session on the Mac
handoff session-start                                                 # SessionStart hook on the devbox (app way)
handoff guard                                                         # PreToolUse hook
```

- The default for `--via` is `auto` (it can be changed with the setting `HANDOFF_VIA`). If `app` or `tmux` is given explicitly, that is followed
- When a folder is passed as `<folder|session>` without naming a session, `--session <id>` can specify the session to move (used in the case where "The unit to move" stops)

### How the way is picked (`--via auto`)

It is decided by where the session being moved comes from.

| Session being moved | Session that ran handoff | Way |
| --- | --- | --- |
| Desktop app | Desktop app | app |
| Desktop app | CLI or tmux (such as the control session) | tmux (a NOTE is printed in the output) |
| CLI or tmux | Any | tmux |

- How the origin is determined: with `--self`, the environment variable `CLAUDE_CODE_ENTRYPOINT` (`claude-desktop` for a desktop app session, `cli` for the CLI). For other sessions, the last `"entrypoint"` among the transcript's lines (a session started in the app and later resumed in the CLI or tmux becomes `cli`)
- Confirmed on this Mac (2026-12): the environment of a desktop app session has `CLAUDE_CODE_ENTRYPOINT=claude-desktop` (and also `__CFBundleIdentifier=com.anthropic.claudefordesktop` and `CLAUDE_CODE_DESKTOP_APP_VERSION`). Of the 149 most recent transcripts, 101 had only `claude-desktop`, 25 had only `cli`, and 23 had both (app sessions resumed in the CLI or tmux)
- The app way needs the new session to be opened with the app's start-session tool, so it is picked only when handoff was run from a desktop app session. When a desktop app session is moved the tmux way from anywhere else, the summary prints a NOTE that it will no longer show in the app's list
- The `via:` line of the summary shows the way picked and the reason
- `<folder|session>` takes a folder (an absolute path, or a path relative to `~/project`) or a session name shown in the app. From a session name, the ID and the working location are looked up from the transcript's `custom-title` and the like

### The unit to move

The unit to move (below, the "project") is not limited to folders directly under `~/project`. It is decided from the session's working location as follows, and written as a path relative to `~/project` (e.g. `03_carrier`, `99_temp/test`). On the devbox it is placed at the same relative path under `/data/work`.

- It is decided by the folder the session was **opened in** (the first `cwd` that matches the name of the place the transcript is stored in), not by where it `cd`'d to later
- Inside a git repository, it is the top level of the repository (even for a session opened in a subfolder, the whole repository is moved)
- Otherwise, it is the folder the session was opened in itself (parent and sibling folders are not moved)
- However, if a session opened in a folder that is not a git repository `cd`'d into a git repository under it and worked there, that repository is moved (e.g. opened in `~/project/01_kaggle` and worked in `01_kaggle/gga` → `01_kaggle/gga`)
- When the unit decided is a folder that is not a git repository and there are git repositories under it, it stops without moving (`STOPPED: ... holds git repositories`) and shows the list of repositories and the command to specify the folder again (`handoff push <folder> --session <id>`). Moving the whole parent folder would send unrelated repositories and secrets too (in fact, moving all of `01_kaggle` sent 3 unrelated repositories and 22 secret files). It does not stop when the folder is given explicitly
- A session opened in `~/project` itself cannot be moved (it would send every project)

Japanese can be used in the relative path. Spaces, and symbols that have a meaning to the shell or rsync, cannot. The names of the manifest and the inbox use the path with `/` replaced by `%2F`; the tmux name uses it with every non-alphanumeric character replaced by `_`. The guard walks up from the working location toward `~/project` and decides by the first manifest it finds.

### Settings (not under git)

Written as shell variables in `~/.config/workbench/handoff.conf` (TOML was dropped so that bash 3.2 can read it too). See `config/handoff.conf.example` for the items. The settings on the devbox side are written by `handoff install-remote`.

### Distributing the hooks and the skill

- `handoff install` (Mac) and `handoff install-remote` (devbox) register the following in the user settings `~/.claude/settings.json`. However many times they are run, there is only one of each
  - PreToolUse: `handoff guard` (both sides)
  - SessionStart (matcher `startup`): `handoff session-start` (devbox only)
- The source of truth for `/handoff` is placed in the hub (`~/project/98_skills/skills/global/handoff`). It is distributed to the Mac by the hub's export, and `handoff install-remote` copies `~/.claude/skills/handoff` to the devbox. `install-remote` also places the scripts themselves in `~/.local/share/workbench/handoff` on the devbox

## 5. Flow of processing

### Push the app way (Mac → devbox)

Division of roles:

| Who | What it does |
| --- | --- |
| `handoff push --via app` (shell) | Makes a copy with compact run on it and sends it to the devbox together with the working tree. Sets the owner to devbox |
| The Claude that ran the skill (the Mac session) | Opens a new session in the same folder on the SSH connection `remote-workbench`, with the app's start-session tool |
| The SessionStart hook on the devbox | Finds the inbox and loads the result of compact into the new session |

It is the app, not handoff, that starts `claude` on the devbox.

Steps:

1. In a conversation in the app on the Mac, the user asks `/handoff` 「このセッションを開発機へ」 ("move this session to the devbox")
2. The skill returns the summary of `handoff push --self --dry-run`, and goes on to the real run when the user says 「実行して」 ("run it") (push picks the way. Check that the `via:` line says `app`)
3. Checking the preconditions and scanning the working tree are the same as the tmux way
   - The transcript is found by session ID (`~/.claude/projects/*/<ID>.jsonl`). It is found even if the session worked in a folder other than the one it was opened in (such as a repository under it)
4. On the Mac, the official compact is run on a copy of the conversation

   ```
   claude -p --resume <ID> --fork-session --output-format json "/compact <handoff instructions>"
   ```

   - The original transcript does not change (confirmed by hash). The boundary record (`compact_boundary`) and the summary are written to the copy's transcript
   - The copy's ID is taken from `session_id` in the output. If it cannot be taken, the newly created transcript is looked for
   - The handoff instructions say only which points the summary should keep (`HANDOFF_COMPACT_PROMPT`). The form of the summary itself is left to the official compact
   - If the copy has no boundary, it stops without sending anything
5. The copy's transcript is scanned with the secret patterns, because the full text is placed on the devbox. If there are hits, it shows only the line numbers and stops. Only when they are known to be harmless is it sent with `--allow-transcript-hits`, on the user's instruction
6. The working tree is rsynced, and the copy's transcript is sent to the inbox on the devbox (section 8). Once sent, the copy on the Mac side is deleted
7. The manifest is written on both sides and the owner is set to devbox. From then on, the guard blocks any attempt to change files in the original Mac session
8. At the end of the output it prints `open-session: host=<SSH name> cwd=<folder on the devbox>` and `session-title: <original name> (devbox)`, and adds where it can be opened from (the desktop app's list, and with Remote Control on, the phone and claude.ai/code). The Claude that ran the skill opens a new session with the app's start-session tool (target ssh, host and cwd from that line, the name from `session-title:`) and sends "continue the handed-over work" as the first instruction. It then turns on Remote Control for the new session (so it can also be opened from the phone) and adds "(moved to devbox)" to the original session's name (so the two can be told apart in the app's list; issue #4)
9. The SessionStart hook on the devbox loads the result of compact from the inbox (next subsection)
10. The original session replies "Moved. From now on, continue in X" and ends. The user archives the original session

### SessionStart hook (devbox)

`handoff session-start` reads `cwd`, `source` and `session_id` from the hook's input (JSON). Wherever it fails, it ends without printing anything and does not get in the way of the session starting.

1. If this is not the devbox, or `source` is not `startup`, it does nothing (it does not load again on `resume` or `compact`)
2. It decides the project from `cwd` and looks for the inbox `inbox/<key>/`. If there is none, or it is already consumed, it does nothing
3. Of the copy's transcript, the `user` / `assistant` / `attachment` records **after the last `compact_boundary`** are turned into text, without reordering or rewriting
   - Prose is kept as it is; tool calls and results take the form `[tool use: name] input` / `[tool result] result`. Thinking is not included
   - Attachments that describe the previous session's environment (the lists of tools, agents, skills and MCP servers, the environment, the model) are not included, because the new session has its own lists in the devbox's environment (in a real example, these were most of the roughly 60KB after the boundary)
4. An explanation of the handoff is put at the top: "The Mac session X was moved and this session continues it. The working location changed from A on the Mac to B on the devbox. The full text of the original conversation is in `<inbox>/transcript.jsonl`; search it when you need details the summary does not have"
5. It is returned in `hookSpecificOutput.additionalContext`
6. The inbox is marked as consumed (`consumed_at`, `consumed_by`). The same summary is not loaded twice
7. `session_id` in the devbox's manifest is rewritten to the new session's ID. A pull to the Mac (tmux way) brings back the transcript with this ID

When no boundary is found, it says in one line only that no summary was found and where the full text is.

The only things that depend on the official implementation are the form of the `compact_boundary` record and the order in which the summary follows the boundary.

Confirmed:

- The SessionStart hook on the devbox runs for a session on an SSH connection too
- When a real compact summary of about 28KB was passed in additionalContext, the new session could use it without reading any file. The hook ran only once
- The new session searched the full text of the transcript that was sent and answered correctly about details not in the summary
- The Mac's CLI (2.1.322) could run compact on a copy of a transcript written by the app (2.1.341). The copy's ID could be taken from `session_id` of `--output-format json`

### Where it is not exactly the same as compact

Unlike running compact on the original session, the app way results in **a separate, new session**. The following are not carried over.

- Environment, tool and permission settings (the devbox side's settings apply)
- Things that are running (background commands, subagents and so on)
- Secret files (the exclusions in section 6)
- The session's ID, and its history in the app
- The most recent records that compact kept before the boundary (`compactMetadata.preservedMessages`). Only what follows the boundary is passed

### tmux way

Kept as the routes from the phone (B to D).

**push (Mac → devbox)**

1. Check the preconditions: the owner is the Mac, the devbox is reachable, and the agent's CLI is installed
2. Check the state of the source session
   - When moving another session: if the last timestamped record in the transcript is 30 seconds old or more, it is taken to be stopped. If it looks active, abort. Records without a timestamp, which are appended when a name is given or Remote Control connects, are not counted
   - When moving itself: it is of course active, so this check is skipped ("Moving itself" below)
3. Scan the working tree. Show the number and size of what will be transferred and the file names of the secrets being sent. When the total is over 1GB, `--large` is needed
4. rsync the working tree (deletions are applied too, and the files being removed are kept in the backup location on the destination)
5. Export the transcript with the adapter and place it at the location that matches the cwd on the other side
6. Write the manifest on both sides. Set the owner to devbox and record the session ID and the time. On the Mac side, keep the list of files sent (path, size, modification time)
7. tmux way: resume the agent in the tmux session `<project>` on the devbox (`claude --remote-control <name> --resume <id>`). In another window of the same tmux, start rebuilding the caches (section 6)
8. Send the handover message (section 7). If a trust prompt is showing, report that and end
   - App way: instead of 7 and 8, send the copy with compact run on it to the inbox on the devbox, and start rebuilding the caches in the background on the devbox. When the user opens a new SSH session in the app, the SessionStart hook loads the summary
9. Tell the user to turn off Remote Control of the source session. The resumed conversation reconnects to the same claude.ai session that is in the record, so if both are connected they compete for it

**pull (devbox → Mac)**

1. Check that the owner is devbox
2. Wait for the agent on the devbox to stop. Once the transcript has not been updated for 30 seconds, send `/exit` to tmux and confirm that it exited. When the agent is stopped at a confirmation prompt (such as folder trust), sending keys would answer it, so close the window without sending. A session moved the app way is not in tmux, so only wait for it to stop
3. **Detect conflicts**. Compare the list of files recorded at push time (path, size, modification time) with the current state of the Mac side. If the Mac side has changed, abort and show the differences. With `--force`, back up the Mac side (`~/.local/state/workbench/handoff/backup/<project>-<time>/`) and then overwrite
4. rsync the working tree and the transcript in the opposite direction (exclusions and deletions are handled as in push; the files being removed are kept in the backup location on the Mac)
5. Set the owner back to mac
6. Resume with Remote Control in the tmux session `<project>` on the Mac, and send the handover message. If a lock file changed on the devbox, rebuild the caches on the Mac too. It does not show in the desktop app's list, so open it from the app's Code tab or claude.ai/code

**Moving itself**

- Mac → devbox (D): the session itself runs `handoff push --self`. Its own ID is taken from the environment variable `CLAUDE_CODE_SESSION_ID`, which Claude Code passes to tools (confirmed for both the desktop app and the CLI). If the session was started in a folder under the project, that relative path (`subdir`) is kept in the manifest, and it is resumed in the same place on the other side
- Devbox → Mac (C): the session itself runs `handoff request pull --self`. It only places a request in `~/.local/state/workbench/handoff/requests/<id>.json` on the devbox and does not transfer anything. The watcher on the Mac picks up the request over SSH, runs the pull, and writes the result (success, or the reason it stopped) back to the request file

### Guard (blocking work on the side that is not the owner)

A Claude Code PreToolUse hook looks at the manifest of the cwd's project. If the owner is not this side, it denies operations that change files (Edit, Write, MultiEdit, NotebookEdit, Bash) and returns the reason, "this session has been moved to X". Calls to `handoff` itself are let through. The hook is installed as a user setting on both the Mac and the devbox. It works the same for either way.

## 6. Syncing the working tree

The goal is that the same work as on the Mac can continue as it is on the other side.

### What is sent

| Category | Examples | Handling |
| --- | --- | --- |
| Code | Files under git, untracked files, `.git` | Sent |
| Secrets | `.env`, `.env.*`, `*.tfstate*`, `*.tfvars`, `backend.hcl`, `*.pem` | Sent. The file names are shown in the summary |
| Working data | `data/`, outputs, git worktrees (`.claude/worktrees/`) | Sent |
| Caches | `.venv/`, `node_modules/`, `__pycache__/`, `.mypy_cache/`, `.ruff_cache/`, `.pytest_cache/`, `.ipynb_checkpoints/`, `.next/`, `.terraform/`, `.DS_Store` | Not sent. Rebuilt on the other side |
| SSH private keys | `id_rsa*`, `id_ecdsa*`, `id_ed25519*` | Not sent (not needed to run the project) |

- Exclusions are passed to rsync as an **array**. In zsh, putting them in an unquoted variable does not split them, and the exclusions do not take effect (this happened with 03_carrier). The scripts are written in bash and pass them as `"${EXCLUDES[@]}"`
- Extra exclusions per project go in `.handoffignore` (rsync's `--exclude-from`). Use it for large data that can be fetched again and the like
- The Mac is arm64 and the devbox is x86_64. `.venv` and the like do not work when copied, so caches are not sent and are rebuilt
- In measurements, most of a project's size was caches (of 01_kaggle's 6.6G, `.venv` was about 3.9G and `data` was 139M)

### Secrets

- They are sent. The project folder on the devbox is made readable only by the user (700). The transfer is over SSH on Tailscale
- Before sending, the secrets being sent are shown **by file name**: both those known by name (the table above) and those hit by the scan of file contents. Values are not shown
- Scan patterns: AWS access keys (`AKIA`, `ASIA`), `aws_secret_access_key`, `tskey-`, `sk-ant-`, GitHub and Slack tokens, `-----BEGIN .* PRIVATE KEY-----`
- Files written in `.handoffallow` (one path per line, globs allowed) are not listed even if the scan hits them. Use it for dummy keys in tests and for the definitions of the scan patterns themselves
  - It can be placed in a folder at any depth. Paths are written relative to the folder that `.handoffallow` is in, and it applies only to files under that folder. A folder that moves together with its contents (e.g. the skill folder `handoff/`) has its own `.handoffallow`. The same hits stay off the list where it is copied to
  - View, add and remove with `handoff allowlist show | add <file>... [--in <folder>] | remove <file>...`. `add` writes to the `.handoffallow` of the nearest folder above the file (directly under the project if there is none). The project is decided from the current working folder, and it is not changed on the side that is not the owner
- The devbox's snapshots (Lightsail automatic snapshots) contain the secrets too
- Credentials outside the project are set up on the devbox once with `handoff creds`, not on every move (by the user's decision, the policy is to copy the same ones as on the Mac). The targets are `HANDOFF_CRED_PATHS` (default: config, credentials and sso/cache in `~/.aws`, `~/.runpod`, `~/.kaggle/kaggle.json`) and GitHub (the Mac's `gh auth token` is passed to `gh auth login --with-token` on the devbox). After copying, they are made readable only by the user, and their contents are not shown. Along with this, terraform, aws and runpodctl are installed into `~/.local/bin` from the official distribution sources, at the same versions as on the Mac (checksums are verified). `--check` shows as OK / FAILED whether they can actually be used on the devbox

### Deletions and backups

- Deletions are applied too (`--delete`). Since working data also goes back and forth, without this a deleted file would come back on every round trip
- Files being removed or overwritten are backed up to `~/.local/state/workbench/handoff/trash/<project>-<time>/` on the receiving side (`--backup-dir`)
- Excluded things (caches, `.handoffignore`) are not removed on the receiving side

### Detecting conflicts

- At push time, the list of files sent (path, size, modification time) is recorded on the Mac side. Before a pull, it is compared with the Mac's current list. rsync preserves modification times, so they match if nothing was changed
- So that it stays fast even with working data included, no hashes are taken (if a SHA-256 record from an earlier version remains, the comparison is made against that)

### Large transfers

- When the total is over `HANDOFF_LARGE_BYTES` (default 1GB), nothing is sent unless `--large` is given. From the second time on, rsync sends only the differences, so it is fast

### Rebuilding the caches (prepare)

- After resuming, `handoff _prepare <dir>` is run in another window (`prepare`) of the same tmux. The agent's resume is not kept waiting
- Lock files inside the project (up to depth 3) are looked for, and the caches are rebuilt if the contents changed since last time
  - `uv.lock` → `uv sync --frozen`
  - `package-lock.json` → `npm ci`
  - `pnpm-lock.yaml` → `pnpm install --frozen-lockfile`
  - `yarn.lock` → `yarn install --frozen-lockfile`
- The hashes of the previous lock files are kept in `~/.local/state/workbench/handoff/prepared/`. If a command is missing or fails, it is logged and the run goes on
- The log is `~/.local/state/workbench/handoff/prepare/<project>.log`. It is finished when the last line is `prepare: done`. The handover message gives this location
- `terraform init` is not run, because it needs cloud credentials

## 7. What is not built (app way)

It is left to the official compact, and the following are not built.

- Our own summary
- A handover note written by the session itself
- Selection of the recent exchanges (how far back to pass is decided by the compact boundary)
- Rebuilding what the official compact restores after compacting (such as files that were being read). The `attachment` records after the boundary are just passed as they are

## 8. Inbox (app way)

Placed in `~/.local/state/workbench/handoff/inbox/<key>/` on the devbox (700). `<key>` is the same as for the manifest (`/` replaced by `%2F`).

```
inbox/<key>/
  ├── transcript.jsonl   # the transcript of the copy with compact run on it (full text; also used for searching)
  └── meta.json          # project, subdir, source_session_id, source_session_name, from, created_at, consumed_at, consumed_by
```

- One per project. A new push overwrites the previous one
- When to delete consumed ones is not decided (section 11)

## 9. Transcripts and the difference in paths

`~/project/<X>` on the Mac and `/data/work/<X>` on the devbox are different paths.

- On the devbox, a symbolic link is made from the same path as the Mac's project location (`/Users/<you>/project`) to `/data/work`. Absolute paths written in `.env`, and the Mac paths in the `.git` files of git worktrees, then work as they are on the devbox too. On a newly built devbox the first-boot processing makes it (Terraform's `mac_project_root`); on an existing devbox `handoff install-remote` makes it (needs `sudo`)
- The working location is `/data/work/X`, as before

- Claude Code stores records in a directory named by replacing each non-alphanumeric character of the cwd with one `-` (one Japanese character also becomes one `-`; e.g. `99_temp/テスト用` → `-99-temp-----`). The tmux-way adapter builds this name from the cwd on the other side and places the record there
- The contents of the record (absolute paths in past tool calls) are **not rewritten**
- Instead, the session is told how to read the paths. The tmux way sends the handover message with `tmux send-keys -l` right after resuming, and the app way tells it in the explanation the SessionStart hook puts at the top

## 10. The owner record (manifest)

Placed in `~/.local/state/workbench/handoff/<key>.json` on both sides.

```json
{
  "project": "03_carrier",
  "owner": "devbox",
  "agent": "claude",
  "session_id": "4ede0543-...",
  "session_name": "データサイエンス人材市場調査",
  "tmux": "03_carrier",
  "subdir": "",
  "moved_at": "2026-12-11T06:20:00Z"
}
```

- With the app way, `tmux` is empty. The `session_id` on the devbox side is rewritten by the SessionStart hook to the new session's ID
- The list of files sent (size, modification time, path) is placed in `<key>.files` and used to detect conflicts on pull (if `<key>.files.sha256` from an earlier version exists, the comparison is made against that)
- push / pull first read the manifests on both sides. If they disagree, they abort. To fix it, the user explicitly decides the owner with `handoff status --repair`

## 11. Constraints and open items

Confirmed constraints:

- **Folder trust confirmation**: neither the scripts nor the agent answer it, and they do not write the trust record either. Confirmed facts:
  - The confirmation appears only for git repositories (and subfolders inside them). For a folder that is not a git repository, the parent's trust applies (`/data/work` on the devbox, `~` on the Mac)
  - Trust is recorded against the path of the repository's top level. Once answered, it does not appear the second time or later, in another subfolder, after the repository is recreated at the same path, or through the `/Users/...` link
  - When the confirmation appears, the handover message does not arrive. So before moving, get the confirmation done on both sides with `handoff trust <folder>...`. In the user's terminal it opens Claude in that folder on the devbox (and on the Mac if needed), and the user answers. If the folder does not exist on the devbox yet, a git repository is made temporarily for the user to answer, and deleted afterwards (the record stays with the path). `--check` only looks at the state
  - When the devbox has not trusted a git project, push prompts for `handoff trust` in the summary
- **Tailscale SSH check**: on every SSH connection from the app, a check in the browser was requested (twice during testing). The countermeasure (SSH ControlMaster, or Tailscale's check interval setting) is not decided
- **How `/compact` is sent**: a `/compact` sent from another session with SendMessage arrives as plain text and is not executed. So compact is not run on the original session; it is run on a copy with the Mac's CLI
- **Login of the Mac's CLI**: the `claude` command on the Mac needs its own login, separate from the desktop app. The app way's compact also runs in the Mac's CLI, so it fails if the login has expired (`claude auth login` is done by the user)
- **Different Claude Code versions**: if the CLI versions on the Mac and the devbox differ, it may fail because of differences in the transcript format. Keep both sides on the same version as far as possible
- **Mac asleep**: a request is not processed until the Mac wakes. The session that placed the request tells the user "it will move when the Mac wakes"
- **Desktop app**: a session resumed the tmux way does not show in the desktop app's list. Open it from the phone app or claude.ai/code (Remote Control). To watch it from the Mac, use `ssh -t <host> tmux attach -t <tmux>`. The output on completion says this

Not confirmed:

- **While the Mac is asleep**: whether a session on an SSH connection keeps running on the devbox while the Mac is asleep
- **The flow for devbox → Mac in the app**: it is not even known whether the app's start-session tool can be used from an SSH session on the devbox. Until it is known, moving back is done with a tmux-way pull
- **Cost of compact**: the cost shown in the trial was about 0.002 dollars, but it may not include the compact processing itself
- **Upper limit on the length of additionalContext**: 28KB went through. The behaviour when the limit is exceeded is not confirmed
- **Cleaning up the inbox**: when to delete consumed inboxes
- **Keeping the control session and the watcher running**: launchd is planned
- **Automatic resume after the devbox restarts** (tmux way): to be decided separately

## 12. Implementation in stages

1. **P1** (implemented; tmux way)
   - Claude adapter
   - push / pull / status (exclusion list, secret scan, dry-run, conflict detection, manifest)
   - Moving itself (`--self`, `request pull`, the watcher on the Mac)
   - The guard hook
   - The `/handoff` skill, and its distribution to the devbox
   - The control session (`handoff control start`)
   - Confirmed on the real machines: push Mac → devbox and resume (it remembers the conversation so far; the handover message), `request pull --self` by the devbox session itself, pull by the watcher, the guard on the devbox side
   - Not confirmed: resume on the Mac (because the Mac CLI's login had expired), the control session
2. **Syncing the codebase** (implemented)
   - Secrets and working data are sent too, and only caches are excluded (section 6)
   - Applying deletions with backups, conflict detection by size and modification time, `--large`
   - Rebuilding the caches (`_prepare`)
   - The symbolic link `/Users/<you>/project` → `/data/work` on the devbox
   - Confirmed on the real machines (testing the hypotheses that would prevent "hand over and continue on either side, at any time")
     - Disproved: a Terraform build in progress could be continued and applied on the devbox, and the plan after moving back to the Mac showed no changes. The trust confirmation does not appear if it is done beforehand with `handoff trust`. After a move, the phone connects to the destination (the original Remote Control is cut automatically). A session can move itself in the middle of work and continue on the other side. The watcher picks up a request from the devbox and the work continues on the Mac. Skills, aws-mcp, the claude.ai connectors and the CLIs are all available on the devbox too
     - Partly holds: after moving back to the Mac, the desktop app session does not remember the conversation on the devbox (the app keeps the state from before the move and appends to the same record as a separate branch). After moving back, continue in the CLI in tmux on the Mac (Remote Control)
     - On hold: handing over RunPod monitoring (because the RunPod API key is invalid)
     - Approvals and settings are gathered at the start: `handoff setup` checks the devbox's preparation, the credentials and tools, the permission rules (so that `handoff push / pull / request / status` can run in auto mode too) and the trust of the git repositories under the root, shows what is missing as a list, does what can be automated after a single approval, and then the user answers the trust confirmations in turn. After that, push / pull only check, and if trust is missing they stop before moving and point to setup (they do not stop partway through a move). `--check` only checks. The additional Tailscale check and issuing keys are done by the user outside setup
     - Places that needed the user to act (gathered at the start in setup): the additional Tailscale SSH check (recurs every time it expires; it can be removed by changing the ACL from check to accept), the first folder trust, deciding the credentials policy, declining a tool update, an invalid API key
     - What the permission rules cannot remove: a "move it" request from another session is declined by the receiving agent itself, which asks for the user's confirmation (the agent's judgment, before any safety check). The instruction to move is given by the user directly to that session (from the phone or the app). A move on the user's instruction goes through whether or not the permission rules are there
     - The settings files are not managed in one place: `~/.claude/settings.json` and `~/.claude.json` are separate files on the Mac and the devbox. The permission rules and the trust records are needed on both
3. **App way** (implemented)
   - `handoff push --via app` (compact on the copy, scanning the transcript, sending to the inbox)
   - `handoff session-start`, and registering the SessionStart hook in `install-remote`
   - The `/handoff` skill: the flow when asked from an app session (dry-run → push → open a new SSH session → ask the user to archive the original session). However, the first version of the skill did not add `--via app` and moved desktop app sessions the default tmux way (fixed in the next stage)
4. **Automatic choice of the way and fixing the unit** (implemented)
   - `--via auto` is the default, and app or tmux is picked by where the session being moved comes from (section 4, "How the way is picked"). The skill was rewritten to the app-way flow (dry-run → push → open a new session with the host and cwd from `open-session:` → report and ask for archiving)
   - How to tell moved sessions apart and how to open them (issue #4): the new session's name (`session-title:`, with "(devbox)") and Remote Control, the original session's name (with "(moved to devbox)"), and the guidance on completion about where it can be opened (for both the app way and the tmux way)
   - The transcript is found by session ID. Fixed `push --self` stopping with `transcript not found` for a session opened in a parent folder that is not a git repository
   - The unit is decided by the folder the session was opened in; if the work was in a repository under it, that is moved, and a folder that is not a git repository but holds repositories is not moved whole (section 4, "The unit to move")
   - Compact and cleaning up the copy are done in the folder the session was opened in (`claude --resume` does not find the transcript unless it is in that folder)
5. **P2**: the app way for devbox → Mac, keeping things running with launchd, reducing the Tailscale SSH checks, cleaning up the inbox
6. **P3**: Codex adapter, automatic resume after the devbox restarts (if needed)

## 13. Tests

- With `--dry-run`, what is sent where can always be checked before the transfer
- Tested with bats. A local temporary directory stands in for the remote, and the following are checked
  - Secrets and working data are sent, and caches and SSH private keys are not
  - The secrets being sent are shown by file name only, and no values appear
  - Deletions are applied, and the deleted files are backed up
  - A large transfer needs `--large`
  - Caches are rebuilt only when a lock file changed
  - Conflicts are detected and the run aborts
  - The conversion of the cwd is correct (paths containing `_` and so on)
  - App way: compact on the copy, scanning the transcript, sending to the inbox, and the SessionStart hook loading it only once
  - Passing the request file and writing the result back
  - The guard blocks writes on the side that is not the owner and lets `handoff` itself through
  - App way: the original transcript does not change, it stops if the copy's transcript has secrets, `session-start` returns only what follows the last boundary, the environment attachments are left out, it does nothing for anything other than `startup` and on the second time, the one line when there is no boundary, the new session on the devbox can be brought back with pull, and the hook is registered only on the devbox and only once
  - Choice of the way: a desktop app session goes the app way; a CLI session, and an app session moved from outside the app, go the tmux way; an explicit `--via` wins; an invalid `--via` is rejected
  - A session opened in a parent folder: the transcript is found and only the repository that was worked in is moved. If it stayed in the parent folder it stops, and it moves if the folder is given explicitly
  - In the tests, compact with `claude -p` is replaced with a fake `claude` command
- In bash 3.2 on macOS, a `[[ ]]` in the middle of a bats test does not fail the test even if it fails. Add `|| false` to lines that are a `[[ ]]` on its own
- Pass shellcheck
- End-to-end check on the real machines: run A (app way) and B to D (tmux way) in a throwaway folder
