# Rules for building this kit

For whoever continues the work: a person or a coding agent. The assistant's own standing instructions are a different file, `agent/AGENTS.md`; do not confuse the two, and do not put a file named `AGENTS.md` in the repository root, because the agent program would load it as instructions.

## What this is
A recipe that wires existing open parts into a personal assistant that still works when outside services are gone. Read `ARCHITECTURE.md`.

## The three ideas that decide everything
1. **Reuse, do not build.** If a maintained open tool does the job, use it. New code here is glue: short scripts with no dependencies outside the standard library.
2. **A copy of the folder must be enough.** Anything the kit needs at run time is either in the folder or listed in `kit/manifest.tsv` with a checksum. Nothing is installed system-wide, and nothing is written to the user profile.
3. **Measure before believing.** A feature exists when a test shows it working, and the result, with its base, is written down. Automatic checks here are simple and overstate quality, so answers are saved for a person to read.

## How to work
1. Take the first open task in `TASKS.md` that does not need the owner. Do only that task.
2. Run its "Done when" check and read the real output.
3. Append an entry to `PROGRESS.md`: date, task, what was done, the command that proves it, the result, surprises.
4. Commit. One short lower-case line, no trailer, no emoji. Everything stays local: no push, no remote, no pull request.
5. After three honest attempts at a task, mark it `BLOCKED`, write why, and move to the next task that does not depend on it.
6. Tasks marked STOP or "owner needed" are not to be worked around.

## Rules that are never broken
- **No personal data on this machine.** It is not the owner's own computer. Tests use a throwaway memory folder (`PAI_MEMORY_DIR`), never the real `memory/`.
- **Never read, print, log or commit a key or token.** Check that one is present, never what it is.
- **Never weaken a test to make it pass.** A failing test is fixed in the code or reported as a finding.
- **Numbers carry their base:** "3 of 4 tasks", "over 3,420 words in 15 recordings", never a bare count or a bare percentage.
- **Do not claim the assistant can do something it has only done once.** Say how many times it was tried.
- **Nothing is sent to Kaggle, Hugging Face or any other hosted service without the owner saying so.**
- **The commit identity is set for this repository.** Do not change it.

## Things that cost hours to learn
- **`opencode run` reads its standard input when that is not a terminal** and stalls before creating a session. Always close it: `opencode run ... < /dev/null`.
- **The agent program keeps a database, logs and settings.** `kit/env.sh` points all of them into `agent/state/`. Source it before running the program in any script, or the files land in the user profile.
- **In one-shot mode a permission set to "ask" is refused**, because nobody is there to answer. Tests copy the settings and allow shell commands inside their sandbox only.
- **The agent program also loads skills from other tools' folders in the user profile.** A small model wandered into them and filled its context. `OPENCODE_DISABLE_CLAUDE_CODE=1` in `kit/env.sh` stops this, and the local agent has the skill tool turned off as well.
- **A small model needs few tools and short instructions.** The built-in instructions are about 10,000 tokens, which a processor takes minutes to read. The `lite` agent exists for that reason.
- **A small model handles one command better than several file edits.** Memory failed through file tools and works through `kit/remember.py`.
- **On Windows the model reaches for `python3`, backslash paths and multi-line code in one shell command.** The `lite` instructions now forbid all three.
- **Other work on the machine distorts every timing.** Record the processor load beside any speed.
- **A killed download can leave a partial file.** The manifest checksum catches it; run `kit/get-kit.sh` again to resume.
- **The model server keeps what it has read.** The long wait is once per server start, not once per question.

## Environment
Windows 11, Git Bash, Python 3.11, Node with npm, Docker Desktop. The local model listens on `127.0.0.1:8089`. Long output goes to a file under `results/`; read only the part needed.
