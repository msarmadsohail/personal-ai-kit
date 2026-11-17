# Tasks

Read `docs/BUILDING.md`, `ARCHITECTURE.md` and `PROGRESS.md` first. Do tasks in order unless one is marked as needing the owner. Mark a task `[x]` only when its "Done when" check has been run and recorded in `PROGRESS.md`.

## Already built and measured
See `ARCHITECTURE.md` for the tables. In short: the three-tier start script; local model through llama.cpp; OpenCode as the agent program with a short-instruction agent for the local tier; memory through `kit/remember.py`; keyless web search through `kit/search.py`; download-and-verify with checksums; offline copies of the agent program; an offline drill that passes from an empty state; sub-agents working on the remote tier.

## Open tasks

- [ ] **T1 Speeds on a quiet machine.** Every speed so far was measured with the processor 48 to 100% busy with other work. When the load is under 20% (check it, and record it), run `tests/bench.sh` on the 4B and 9B model files and `tests/agent-suite.sh` on the 9B with `AGENT=lite`.
  Done when: `ARCHITECTURE.md` has a table of tokens per second and task times with the load figure beside each.

- [ ] **T2 How reliable is the local agent?** The four-task agent suite has been run twice, with different instructions each time. Run it three more times with the current instructions and no changes in between.
  Done when: a table gives, for each of the four tasks, how many of the three runs passed, and the Roman Urdu task's failures are described from its log.

- [ ] **T3 A larger test set.** Grow `tests/tasks.json` from 17 tasks to about 40. At least 15 must ask for writing in Urdu script or Roman Urdu (letters, summaries, explanations of a few sentences), because that is where small models were weakest. Keep every existing task and its check. Add `tests/review.py`, which writes one HTML page per run showing each task, the answer and the automatic verdict, with a tick box for a person to mark right or wrong.
  Done when: `tests/bench.sh` runs the new set on the 9B model and the review page opens in a browser.

- [ ] **T4 Speech in, from a file.** Using the measurement in `ARCHITECTURE.md` (or `results/speech/summary.json`), pick the default speech model and write `kit/transcribe.sh FILE [LANG]`, which prints the text. Urdu must be requested explicitly (`ur`), never left to automatic detection, unless the measurement shows detection is safe.
  Done when: it transcribes one Urdu and one English test recording and the outputs match what the benchmark recorded.

- [ ] **T5 Speech in, from the microphone.** The speech program's archive includes `stream.exe` and `command.exe`. Find out whether one of them can record from the default microphone on Windows and give text, and wrap it as `kit/listen.sh`. Do not add a Python audio dependency unless the bundled programs cannot do it; say why if you do.
  Done when: the script's behaviour is documented in `README.md`. The owner has to speak into it, so the final check is his.

- [ ] **T6 Speech out.** Find open text-to-speech engines that run offline and support Urdu, and at least one for English. For each, record its licence. Measure them by a round trip: speak 15 sentences per language, transcribe the audio with the chosen speech model, and report the character error rate against the original text.
  Done when: a table gives, per engine and language, the round-trip error over the stated number of sentences, the licence, and the size on disk. No engine is adopted without that table.

- [ ] **T7 A true no-network test, on Linux.** Docker is installed. Add Linux builds of the model runner and the speech program to `kit/manifest.tsv` (use a `platform` note so Windows does not unpack them), make `kit/start.sh`, `kit/stop.sh` and `kit/get-kit.sh` work on Linux, and run `tests/offline-drill.sh fresh` inside a container started with `--network none` and the kit folder mounted.
  Done when: the drill passes inside the container and the exact `docker run` command is in `PROGRESS.md`. This is stronger than the Windows drill, which only blocks programs that honour proxy settings.

- [ ] **T8 A second keyless search source.** `kit/search.py` depends on one public results page. Add a second source that needs no account, tried when the first fails or returns nothing.
  Done when: forcing the first source to fail (a test hook, not an edit to the source list) still gives results, and both failing gives the existing clear failure message.

- [ ] **T9 Adding a model.** Write `docs/adding-a-model.md` and `kit/add-model.sh`: given a model file address and its published checksum, add it to the manifest, download and verify it, run the test set, and print its results beside the stored results of the current default.
  Done when: the script has been run once on a model not yet in the kit, and the comparison table is recorded.

- [ ] **T10 Sub-agent regression test.** Two sub-agents at once worked on the remote tier (two files summed separately, total correct). Turn that into `tests/subagents.sh` with an automatic check.
  Done when: it passes on the remote tier. On the local tier, run it once and record what happens; it is not expected to pass.

- [ ] **T11 STOP, owner needed: hosted session tier.** Read `kaggle.com/terms`, `kaggle.com/aup` and Hugging Face's terms for Spaces directly, and quote the clauses that bear on running a model server for personal use in `docs/own-session.md`. If they allow it, write the notebook or Space files under `tiers/`. Do not create, push or run anything on Kaggle or Hugging Face. Stop and report.

- [ ] **T12 Owner needed: a second machine.** Copy the whole kit folder to a disk formatted as exFAT, move it to another computer, run `bash kit/get-kit.sh` to verify every file, then `bash tests/offline-drill.sh fresh`.
  Done when: the result and the machine's processor and memory are recorded.

- [ ] **T13 Owner needed: publishing.** The kit repository can be public; the `memory/` repository must stay private. Nothing is pushed until the owner creates the repositories and says so.

## Out of scope until the owner opens it
A phone tier. Training or fine-tuning a model. The library of books and videos (see the owner's project 4 notes). Any graphical interface. Running on the owner's employer's services.
