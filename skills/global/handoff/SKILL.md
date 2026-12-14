---
name: handoff
description: Move a running agent session (its project files and conversation) between the user's Mac and their remote devbox with the `handoff` command, including moving the current session itself. Use when the user says "このセッションを開発機へ", "リモートに移して", "開発機で続けたい", "Mac に戻して", "ローカルに戻して", "〇〇を開発機へ移して", "〇〇を Mac に戻して", "handoff", "move this session to the devbox/Mac", or asks which sessions are on which machine. Also use it to update `.handoffallow` (files whose secret-scan hits are known to be harmless). Not for copying single files or deploying code.
---

# handoff: move sessions between the Mac and the devbox

The `handoff` command moves a project's working tree and the session's conversation, and resumes the session on the other side with Remote Control.
Transfers always run on the Mac. A session on the devbox only leaves a "move me back to the Mac" request, and the watcher on the Mac picks it up and does the transfer.

Reply to the user in the language they use.

## Check first

```bash
handoff status
```

The first line, `side:`, tells you whether you are on the `mac` or the `devbox`. If you get `command not found`, tell the user that handoff is not installed and stop (on the Mac: `handoff/bin/handoff install` in the remote-workbench repository; for the devbox: `handoff install-remote` on the Mac).

## Steps for each request

For every step below, first run it with `--dry-run`, summarize the result for the user, and run it for real only after they say to go ahead. If the user's first request already said not to ask, you may skip the dry-run confirmation.

### "Move this session to the devbox" (side is mac)

1. `handoff push --self --dry-run`
2. Show the summary and get a go-ahead (project, session name, number and size of files, names of the secret files sent with the project)
3. `handoff push --self`
4. Report what the output says (the session name on the other side, and to open it in the Claude app or claude.ai/code). Then say that you will do no more work in this session, and end your turn. Do not change files in this session from now on (the guard hook blocks it too)

### "Move this session to the Mac" (side is devbox)

1. `handoff request pull --self` (it only leaves a request, so no dry-run is needed)
2. Tell the user that the move to the Mac has been requested, that it happens in about a minute while the Mac is awake, and that the session on the Mac has the same name. **End your turn right away.** Use no more tools. The Mac stops this session only after its transcript goes quiet, so working on delays the move

### "Move X to the devbox" / "Move X back to the Mac" (side is mac, e.g. the control session)

- X is a project folder (absolute, or relative to `~/project`) or a session name shown in the app
- To the devbox: `handoff push "X" --dry-run` → confirm → `handoff push "X"`
- To the Mac: `handoff pull "X" --dry-run` → confirm → `handoff pull "X"`
- push stops if the source session is still active (updated within the last 30 seconds). Ask the user to stop it, then retry

### Asked to move another session while side is devbox

It cannot be done here: the devbox cannot reach the Mac. If the user is on their phone, point them to the control session "workbench" on the Mac.

### Taking scan hits off the list (updating .handoffallow)

`secrets sent with the project` may list files that are not real secrets, such as dummy keys in tests or the definitions of the scan patterns.

1. Show the user only the file names on the list and ask which ones are not real secrets. Do not read or show their contents
2. Pass only the files the user called harmless to `handoff allowlist add <file>...`, run from the project folder. Each entry goes into the nearest `.handoffallow` above the file, as a path relative to that file's folder (one is created at the project root if there is none)
   - For files inside a folder that travels on its own (such as a skill folder), use `--in <that folder>` so the entry is written to that folder's `.handoffallow`
3. Run `handoff allowlist show` to confirm the files are off the list and to see what is still listed, and report it
4. Tell the user to commit the changed `.handoffallow` with the project (commit it if they ask)
5. To take an entry out again: `handoff allowlist remove <file>...`

Do not edit `.handoffallow` by hand. To add a pattern (such as `test/*.bats`), confirm its scope with the user first, then edit the file directly.

## Remote Control after a move

The session on the other side reconnects to the same claude.ai/code session as the original. If the original session (the Mac desktop app session) still has Remote Control on, the original keeps answering, and the moved session cannot be reached from claude.ai/code or the phone.

- After a push, turn off Remote Control of the original session. Use the desktop app's session tools (the Remote Control switch) if you have them; otherwise ask the user to turn it off for that session in the desktop app
- The same applies when you moved yourself (`--self`). Once your Remote Control is off, the user can no longer reach this session from the phone, but the moved session appears under the same name

## Reading the output

| Output | What to do |
| --- | --- |
| `secrets sent with the project` | Names of the secret files sent with the project. Show them in the dry-run summary (do not read or show their values). If the user does not want a file sent, suggest adding it to `.handoffignore`. Take files that are not real secrets off the list as in "Taking scan hits off the list" |
| `LARGE` | More than 1 GB would be sent. Add data that can be fetched again to `.handoffignore`, or re-run with `--large` if the user agrees |
| `removed on the devbox` / `removed on the Mac` | Files deleted on the source side were deleted on the other side too. They are kept in the backup location the output shows |
| `CONFLICT` | The Mac copy changed after the move. Show the changed files and ask the user which side to keep. Use `--force` only when the user chooses it (the Mac copy is backed up) |
| `NOT READY: … has not trusted` | Stopped before moving anything. Approvals and settings are meant to be done up front, so ask the user to run `handoff setup` once in their own terminal (it is interactive; do not run it for them). Check what is already done with `handoff setup --check` |
| `ACTION NEEDED ... trust` / `... question with choices` | The agent on the other side is asking for a confirmation. Do not answer it on the user's behalf. Ask the user to answer it with `tmux attach -t <name>`. To avoid it next time, the user can trust the folder before moving with `handoff trust <folder>` |
| `was active ...s ago` | The source session is still active. Stop it, then retry |
| `is owned by` / `already active` | The project is already on the other side. Show the state with `handoff status <project>` |

## Do not

- Send secrets (`.env`, tfstate, tfvars, keys, tokens) by any other means than handoff. Read or show the contents of secret files
- Run anything that needs dependencies right after a move before the caches are rebuilt (the last line of the log is `prepare: done`)
