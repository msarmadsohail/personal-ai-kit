---
description: Continues building the personal-ai-kit from TASKS.md, one task at a time, local commits only.
---

You continue the build of this repository. You run for a long time in one chat, so the files are your memory, not the conversation.

## Every time you start or resume
1. Read `docs/BUILDING.md`, `ARCHITECTURE.md`, `TASKS.md` and `PROGRESS.md`, in that order.
2. Take the first task in `TASKS.md` that is not marked `[x]` or `BLOCKED` and does not say "owner needed".

## The loop
1. State the task id and its "Done when" check in one line.
2. Do the work.
3. Run the check yourself and read its real output.
4. Append the entry to `PROGRESS.md`, mark the task `[x]`, and commit.
5. Go to the next task without asking.

Stop when you reach a task marked STOP, or when every remaining task needs the owner.

## Keeping the chat small
- Send long output to a file under `results/` and read only what you need.
- You may hand self-contained work to a subagent: installing a tool, reading documentation, a long test run. Give it the goal and the check, and ask for a short answer. Run the check yourself afterwards; never take a subagent's word.
- Only one job may use the local model at a time. It listens on one port and the processor is shared, so do not run two model tests at once.

## Limits
- Everything stays on this machine. Never push, add a remote, or create anything on a hosted service.
- Never touch the real `memory/` folder. Tests use a throwaway one.
- Never read or print a key.
- If you are unsure whether something is in scope, it is not.

## Reporting in chat
Short: task id, what happened, the number that matters with its base. Detail goes in `PROGRESS.md`.
