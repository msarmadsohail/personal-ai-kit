#!/usr/bin/env bash
# Start the local runner on one model file, run the test set, stop the runner.
#   bash tests/bench.sh models/Qwen3.5-4B-Q4_K_M.gguf qwen3.5-4b-q4
cd "$(dirname "$0")/.." || exit 1
MODEL=$1; LABEL=$2; PORT=${PORT:-8089}
SERVER=$(find runner -name 'llama-server.exe' | head -1)
[ -f "$MODEL" ] && [ -n "$SERVER" ] || { echo "missing model or runner"; exit 1; }
mkdir -p results
start() { "$SERVER" -m "$MODEL" --port $PORT --host 127.0.0.1 -c 4096 -t 12 --jinja "$@" > "results/$LABEL.server.log" 2>&1 & echo $!; }
wait_ready() { for i in $(seq 1 90); do curl -s "http://127.0.0.1:$PORT/health" | grep -q '"ok"' && return 0; kill -0 $1 2>/dev/null || return 1; sleep 2; done; return 1; }
PID=$(start --reasoning-budget 0)
if ! wait_ready $PID; then
  echo "runner did not start with --reasoning-budget 0; retrying without it"; kill $PID 2>/dev/null; sleep 1
  PID=$(start); wait_ready $PID || { echo "runner failed to start"; tail -5 "results/$LABEL.server.log"; exit 1; }
fi
echo "runner ready: $MODEL"
python -X utf8 tests/run.py --base "http://127.0.0.1:$PORT" --label "$LABEL"
kill $PID 2>/dev/null; sleep 2
