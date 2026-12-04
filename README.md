# personal-ai-kit

A personal assistant that keeps working whatever happens to outside services. It is a recipe, not a new program: existing open parts, wired together and stored with checksums so nobody can take them away.

It answers in English, Urdu and Roman Urdu, can read and edit files, run commands, search the web and remember things between sessions. It runs on the best model that is reachable, and falls back to a model on your own processor when nothing else is.

**Status:** working on one Windows laptop, with measurements. Not yet tried on a second machine. See [ARCHITECTURE.md](ARCHITECTURE.md) for how it fits together and what has and has not been measured.

## What you need

- Windows with Git Bash, Python 3.10 or newer, and Node.js with npm. (Linux should work; it has not been tried.)
- About 20 GB of disk for everything, or about 7 GB for the smallest useful setup.
- For the offline model: 8 GB of free memory for the 9B model, or 4 GB for the 4B.
- No graphics card is needed.

## Set it up

```sh
bash kit/get-kit.sh          # downloads the model runner, models and speech program; verifies every file
cd agent && npm install      # installs the agent program at its pinned version
```

`kit/manifest.tsv` lists every download with its checksum. A file that does not match is rejected, and running the script again resumes it.

## Use it

```sh
bash kit/start.sh                       # best tier available, interactive
bash kit/start.sh local                 # force the offline model
bash kit/start.sh auto "your question"  # one question, then exit
bash kit/stop.sh                        # stop the offline model
```

The start script tries, in order:

| Tier | Used when | Needs |
|---|---|---|
| Your own hosted session | `PAI_REMOTE_URL` is set and answers | a model server you started somewhere |
| OpenRouter | `OPENROUTER_API_KEY` is set and valid | internet, an account |
| Local model | always, as the last resort | this folder |

The first two can disappear. The third cannot.

## Memory

The assistant remembers lasting facts and preferences as plain text notes in `memory/`, one fact per file, with an index. The folder is its own git repository and is not part of this one, so it can stay private.

```sh
python kit/remember.py save "short title" "the fact"
python kit/remember.py find "words"
python kit/remember.py list
```

The assistant uses the same commands. Passwords, keys and tokens are refused.

## Web search

`python kit/search.py "query"` prints a few results with addresses, with no account or key. The assistant is told to give the address its answer came from, and to say so when a search fails.

## Keeping it

The point of the kit is that a copy of this folder is enough.

- **To store it:** copy the whole folder, including `models/`, `runner/`, `speech/`, `agent/node_modules/`, `agent/state/` and `kit/offline/`, to a disk formatted as exFAT (one model file is larger than 4 GB). Keep three copies in two kinds of place.
- **To check a copy:** `bash kit/get-kit.sh` re-verifies every file against the manifest without downloading what is already correct.
- **Online copies:** the code is on GitHub (`msarmadsohail/personal-ai-kit`), the memory notes in a private GitHub repository, and every large file (models, runner, speech program, offline agent copies, about 15 GB) on Hugging Face at `msarmadsohail/personal-ai-kit-models`. That repository is public on purpose: it holds only open-source files, and restoring needs no login. `bash kit/backup.sh` refreshes all three.
- **To rebuild from nothing:** clone this repository and run the two set-up commands above. `kit/get-kit.sh` downloads from your own Hugging Face copy first and falls back to the original sources, checking every file against its checksum either way.
- **Installable copies of the agent program** for Windows and Linux are kept in `kit/offline/`, in case the package registry is not available.

## Tests

```sh
bash tests/bench.sh models/Qwen3.5-9B-Q4_K_M.gguf label    # 17 model tasks in three languages
AGENT=lite bash tests/agent-suite.sh models/Qwen3.5-9B-Q4_K_M.gguf label   # four agent tasks
bash tests/local-extras.sh                                   # memory and web search on the local model
bash tests/offline-drill.sh                                  # does it work with outside addresses blocked?
python tests/speech-bench.py --n 15                          # speech recognition, Urdu and English
```

The automatic checks are simple and overstate quality. Every answer is saved under `results/` so it can be read.

## Limits

- The local tier is for short tasks. Long multi-step work and several agents at once are not realistic on a processor with a small model.
- A small model writes Urdu less reliably than it reads it.
- The remote tiers depend on someone else's service and terms.
- Web search reads a public results page that can refuse automated requests at any time.
- Nothing here has been tried on a second machine yet.

## Parts used

OpenCode (agent program), llama.cpp (model runner), Qwen3.5 (models), whisper.cpp (speech recognition). Each is a separate project under its own licence; none is included in this repository.
