# Progress log

Append one entry per task. Never rewrite an earlier entry; correct it with a new one.

```
## YYYY-MM-DD — task <id> — done | blocked
What was done:
Command that proves it:
Result:
Surprises or open points:
```

## 2026-11-17 — initial build — done
What was done: everything listed under "Already built and measured" in `TASKS.md`, built and tested in one stretch. The measurements, the two faults found, and the known limits are in `ARCHITECTURE.md`.
Command that proves it: `git log --oneline`; `bash tests/offline-drill.sh fresh`.
Result: the offline drill passed from an empty agent state with outside addresses blocked (memory saved in 746 s, recalled correctly in 203 s, local 9B model).
Surprises or open points: every timing was taken on a machine 48 to 100% busy with other work. The Roman Urdu agent task failed in both runs of the four-task suite; its log shows the model looping on `python3`, backslash paths and multi-line code inside one shell command, and the local agent's instructions were tightened afterwards but not yet retested.
