#!/usr/bin/env bash
# Multi-step agent test: OpenCode driving a local model must read a file, fix a bug and run the program.
#   bash tests/agent-bench.sh models/Qwen3.5-9B-Q4_K_M.gguf
cd "$(dirname "$0")/.." || exit 1
KIT="$PWD"; . "$KIT/kit/env.sh"
MODEL=$1; PORT=8089; SB=agent/sandbox; OC="$PWD/agent/node_modules/.bin/opencode"
SERVER=$(find runner -name 'llama-server.exe' | head -1)
rm -rf $SB; mkdir -p $SB results; cp agent/opencode.json $SB/opencode.json; cp -r agent/.opencode $SB/ 2>/dev/null; sed -i "s/\"bash\": \"ask\"/\"bash\": \"allow\"/" $SB/opencode.json
cat > $SB/calc.py <<'PY'
def total(prices, tax_rate):
    subtotal = 0
    for p in prices:
        subtotal = p
    return subtotal * (1 + tax_rate)

if __name__ == "__main__":
    print(round(total([10, 20, 5], 0.2)))
PY
"$SERVER" -m "$MODEL" --port $PORT --host 127.0.0.1 -c 32768 -t ${THREADS:-12} --jinja --reasoning-budget 0 > results/agent.${LABEL:-run}.server.log 2>&1 &
PID=$!
for i in $(seq 1 120); do curl -s "http://127.0.0.1:$PORT/health" | grep -q '"ok"' && break; sleep 2; done
echo "runner ready"; T0=$(date +%s)
( cd $SB && timeout 1500 "$OC" run ${AGENT:+--agent $AGENT} -m local/qwen3.5-9b "The file calc.py should print 42 when run with python, but it has a bug. Read the file, fix the bug, then run 'python calc.py' to confirm it prints 42. Reply with one line saying what the bug was." ) > results/agent.${LABEL:-run}.log 2>&1
RC=$?; T1=$(date +%s)
kill $PID 2>/dev/null
echo "opencode exit code: $RC, wall time: $((T1-T0)) s"
echo "--- program output after the agent ran ---"; (cd $SB && python calc.py 2>&1 | head -3)
echo "--- file after the agent ran ---"; cat $SB/calc.py
echo "--- last lines of the agent log ---"; tail -25 results/agent.${LABEL:-run}.log | cut -c1-300
echo "--- model server: prompt sizes ---"; grep -oE 'prompt eval time.*|n_prompt_tokens[^,]*|tokens per second\)' results/agent.${LABEL:-run}.server.log | tail -8
