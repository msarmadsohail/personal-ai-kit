#!/usr/bin/env bash
# Start the assistant on the best tier that is available right now.
#   bash kit/start.sh                 # auto: remote if reachable, otherwise local
#   bash kit/start.sh local           # force the offline model
#   bash kit/start.sh remote          # force the remote service
#   bash kit/start.sh auto "question" # one-shot instead of the interactive screen
# Settings (environment variables, all optional):
#   PAI_REMOTE_MODEL   remote model id for OpenCode (default: openrouter/moonshotai/kimi-k3.1-pro)
#   PAI_REMOTE_URL     an OpenAI-style address of your own (a Kaggle or Hugging Face session); used before OpenRouter
#   PAI_LOCAL_MODEL    model file under models/ (default: Qwen3.5-9B-Q4_K_M.gguf)
#   PAI_WORKDIR        folder the agent works in (default: ./workspace)
#   PAI_MEMORY_DIR     memory folder (default: ./memory)
#   PAI_STATE_DIR      where the agent program keeps its own state (default: ./agent/state)
KIT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$KIT" || exit 1
. "$KIT/kit/env.sh"
MODE=${1:-auto}; shift 2>/dev/null; PROMPT="$*"
OC="$KIT/agent/node_modules/.bin/opencode"; PORT=8089
WORK=${PAI_WORKDIR:-$KIT/workspace}; export MEMORY_DIR="${PAI_MEMORY_DIR:-$KIT/memory}"
mkdir -p "$WORK"; cp -n agent/opencode.json "$WORK/" 2>/dev/null; MEMW=$(cygpath -m "$MEMORY_DIR" 2>/dev/null || echo "$MEMORY_DIR"); sed -e "s#{MEMORY_DIR}#$MEMW#g" -e "s#{KIT_DIR}#$KIT_W#g" agent/AGENTS.md > "$WORK/AGENTS.md"; cp agent/opencode.json "$WORK/opencode.json"; cp -rn agent/.opencode "$WORK/" 2>/dev/null
online() { curl -s -m 6 -o /dev/null "$1"; }
pick() {
  if [ "$MODE" != local ]; then
    if [ -n "$PAI_REMOTE_URL" ] && online "$PAI_REMOTE_URL/models"; then echo own; return; fi
    if [ -n "$OPENROUTER_API_KEY" ] && [ "$(curl -s -m 8 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $OPENROUTER_API_KEY" https://openrouter.ai/api/v1/auth/key)" = 200 ]; then echo openrouter; return; fi
    [ "$MODE" = remote ] && { echo none; return; }
  fi
  echo local
}
TIER=$(pick)
case $TIER in
  own)        MODEL=own/default; AGENT=""; export PAI_REMOTE_URL ;;
  openrouter) MODEL=${PAI_REMOTE_MODEL:-openrouter/moonshotai/kimi-k3.1-pro}; AGENT="" ;;
  local)
    MODEL=local/qwen3.5-9b; AGENT=lite
    if ! curl -s "http://127.0.0.1:$PORT/health" | grep -q '"ok"'; then
      SERVER=$(find runner -name 'llama-server.exe' -o -name 'llama-server' | head -1)
      FILE="models/${PAI_LOCAL_MODEL:-Qwen3.5-9B-Q4_K_M.gguf}"
      [ -n "$SERVER" ] && [ -f "$FILE" ] || { echo "local tier is not installed: run  bash kit/get-kit.sh"; exit 1; }
      "$SERVER" -m "$FILE" --port $PORT --host 127.0.0.1 -c 32768 -t 12 --jinja --reasoning-budget 0 > results/local-server.log 2>&1 &
      echo "starting the local model (it keeps running; stop it with: bash kit/stop.sh)"
      for i in $(seq 1 120); do curl -s "http://127.0.0.1:$PORT/health" | grep -q '"ok"' && break; sleep 2; done
    fi ;;
  none) echo "no remote tier reachable"; exit 1 ;;
esac
echo "tier: $TIER   model: $MODEL   memory: $MEMORY_DIR   folder: $WORK" >&2
cd "$WORK" || exit 1
if [ -n "$PROMPT" ]; then exec "$OC" run ${AGENT:+--agent $AGENT} -m "$MODEL" "$PROMPT" < /dev/null; else exec "$OC" ${AGENT:+--agent $AGENT} -m "$MODEL"; fi
