# Architecture

A personal assistant that keeps working whatever happens to outside services. Nothing here is written from scratch: it is existing open parts, wired together and stored so that no one can take them away.

## The idea in one picture

```
            you  (English, Urdu, Roman Urdu)
             |
        OpenCode  ............ the agent program: reads and edits files, runs commands, fetches web pages
             |
   +---------+-----------+----------------------+
   |                     |                      |
 remote service     own hosted session       local model
 (OpenRouter)       (Kaggle / HF Space)      (llama.cpp on a processor)
   best quality       free GPU, on demand     always available, offline
   can disappear      can disappear           cannot be taken away
             |
          memory/  ............ plain text notes, the same on every tier
```

One command, `bash kit/start.sh`, picks the best tier that is reachable. The agent program and the memory are the same on every tier; only the model address changes.

## Parts

| Part | What is used | Where it lives | Kept in git |
|---|---|---|---|
| Agent program | OpenCode 1.19.5 (npm package `opencode-ai`) | `agent/node_modules/` | no; `agent/package-lock.json` pins it |
| Agent settings | model addresses, permissions | `agent/opencode.json` | yes |
| Standing instructions | memory rules, languages | `agent/AGENTS.md` | yes |
| Short-instruction agent | for small local models | `agent/.opencode/agents/lite.md` | yes |
| Model runner | llama.cpp build b12438, processor-only | `runner/` | no; listed in `kit/manifest.tsv` |
| Models | Qwen3.5-9B and 4B, GGUF files | `models/` | no; listed in `kit/manifest.tsv` |
| Kit list | every download with its checksum | `kit/manifest.tsv` | yes |
| Download and verify | rejects a file that does not match its checksum | `kit/get-kit.sh` | yes |
| Start and stop | tier selection | `kit/start.sh`, `kit/stop.sh` | yes |
| Memory | index plus one small note per fact, written through `kit/remember.py` | `memory/` (its own private repository) | separately |
| Web search | keyless results page reader | `kit/search.py` | yes |
| Offline copies of the agent program | npm tarballs for Windows and Linux | `kit/offline/` | no |
| Working folder | where the agent acts | `workspace/` | no |
| Tests | 17 model tasks, agent tasks | `tests/` | yes |

## Tiers

| Tier | Address | Needs | If everything else is gone |
|---|---|---|---|
| Remote | OpenRouter, model set by `PAI_REMOTE_MODEL` | internet, `OPENROUTER_API_KEY` | gone |
| Own session | `PAI_REMOTE_URL`, any OpenAI-style address you start yourself | internet, a free GPU session | probably gone |
| Local | `http://127.0.0.1:8089/v1`, llama.cpp | this folder and any computer | still works |

`start.sh` tries them in that order. `start.sh local` forces the last one.

## Why these choices

- **OpenCode** talks to any OpenAI-style address, has file, shell and web tools, supports sub-agents and custom agents, and installs as one pinned package.
- **llama.cpp** runs the same model file on a processor, a GPU or a phone, and exposes an OpenAI-style address, so OpenCode needs no special support for it.
- **Qwen3.5-9B** was the best of the models tried offline (see Measurements). The 4B is the fallback for machines with less than about 6 GB of free memory.
- **A short-instruction agent for the local tier**, because OpenCode's built-in instructions are about 10,000 tokens and a processor needs minutes to read them.
- **Memory as plain text in its own repository**, so it survives a change of model, of agent program and of machine, and can stay private while the kit is public.

## Measurements so far

All on one laptop (Intel i5-14500HX, 32 GB memory), processor only, no internet. The machine was busy with other work during every run (48 to 76% load where it was recorded), so speeds are pessimistic. Pass and fail results are not affected.

**Model alone, 17 tasks** (questions, writing and translation, code, tool calls; English, Urdu script, Roman Urdu):

| Model file | Size | Passed | Median speed |
|---|---|---|---|
| Qwen3.5-4B Q4_K_M | 2.6 GB | 15 of 17 | 7.8 tokens/s |
| Qwen3.5-4B Q8_0 | 4.2 GB | 15 of 17 | 3.1 tokens/s |
| Qwen3.5-9B Q4_K_M | 5.7 GB | 16 of 17 | 6.2 tokens/s |

Reading the answers: the 4B understands Urdu but writes it badly (wrong day of the week, invented text, misspellings). The 9B wrote Urdu correctly in these examples and made one translation error. No Hindi script appeared. The automatic checks are simple and overstate quality.

**Agent, one task** (read a buggy file, fix it, run it, explain the bug):

| Setup | Result | Time |
|---|---|---|
| 9B, OpenCode's own instructions | fixed | 501 s, of which 386 s reading instructions |
| 4B, OpenCode's own instructions | fixed | 510 s |
| 9B, short-instruction agent | fixed | 313 s |
| 4B, short-instruction agent | fixed | 225 s |

With short instructions both models patched the file with shell commands instead of the edit tool, and the 4B needed four attempts.

**Agent, four tasks in a row** (9B, short-instruction agent, skill tool off, machine at 100% load when it started):

| Task | Result | Time |
|---|---|---|
| Fix the bug and run the program | passed | hit the 15-minute limit after the fix was made |
| Write a three-bullet notes file and a two-assert test file, run the test | passed | 710 s, 15 tool steps |
| Fetch a web page and save its heading | passed | 48 s |
| Roman Urdu request: add a function and check its answer | failed | hit the 15-minute limit after 19 tool steps |

An earlier attempt at the same four tasks passed only the web task: the model kept loading unrelated skills (OpenCode also reads the Claude skills folder in the user profile), each of which put more than 5,000 tokens into its context. Turning the skill tool off for the local agent fixed that.

**Memory across two sessions** (remote tier, Kimi K3.1 Pro through OpenRouter, both requests in Roman Urdu):

| Session | What happened | Time |
|---|---|---|
| 1: "remember that I like short answers and often write in Roman Urdu" | wrote one note file, added one line to the index, confirmed in Roman Urdu | 185 s |
| 2: "what kind of answers do I like? check memory" | read the index and the note, answered correctly in Roman Urdu | 29 s |


**Offline drill** (`tests/offline-drill.sh`): every outside address sent to a dead proxy, the remote key removed, a brand-new working folder and a throwaway memory folder, local 9B model.

| Starting point | Save a fact to memory | Recall it in a second session |
|---|---|---|
| The kit's existing agent state | saved, 369 s | correct, 285 s |
| Empty agent state, as on a machine that never ran it | saved, 746 s | correct, 203 s |

In the empty-state run the agent program logged that it could not fetch its online model catalogue, and carried on. The search command reported that it had no connection. This simulates being offline for programs that honour proxy settings; the machine itself was not disconnected.

**Memory on the local tier.** A first attempt failed: the 9B model tried shell commands instead of the file tools to reach the notes, and those were blocked. Memory now goes through one command (`kit/remember.py`), and the drill above is the retest.

**Web search on the local tier** (9B, machine at 100% load): asked for the newest stable ngspice, it ran the search command, fetched one page and answered with the version and the page address, in 422 s.

## Two faults found and fixed while testing

- **One-shot mode waited for input that never came.** `opencode run` reads its standard input when that is not a terminal, and stalled before creating a session. The start script now closes standard input in one-shot mode.
- **OpenCode kept its database, logs and settings in the user profile**, outside the kit. `kit/env.sh` now points all four of its state folders into `agent/state/`, so the kit is self-contained.

## Known limits

- The local tier is for short tasks. Long multi-step work and several agents at once are not realistic on a processor with a small model.
- Speed has not been measured on an idle machine.
- Web search (as opposed to fetching a known page) has no free source wired in yet. Fetching a known page works on the local tier.
- It is not confirmed that OpenCode has stopped reading the Claude skills folder in the user profile; the setting meant to stop it has not been verified.
- The own-session tier is designed but not built or tested. Whether Kaggle's terms allow it has not been checked.
- Speech is not started.
- The remote and own-session tiers can be withdrawn by their providers at any time. Only the local tier and the memory are permanent.
- The kit has only been run on Windows. The scripts are written for Git Bash.

## Not decided

- What may be stored in memory on a hosted service, and where the private memory repository lives.
- Which personal machine the kit finally lives on. So far it has only run on a bench laptop.
