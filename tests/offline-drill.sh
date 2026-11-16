#!/usr/bin/env bash
# Does the kit work with no internet? Every outside address is sent to a dead proxy, the remote key is removed,
# and the agent gets a brand-new working folder and a throwaway memory folder.
#   bash tests/offline-drill.sh            # uses the kit's existing agent state
#   bash tests/offline-drill.sh fresh      # also starts from an empty agent state, as on a machine that never ran it
# This simulates being offline for programs that honour proxy settings. It does not disconnect the machine.
cd "$(dirname "$0")/.." || exit 1
KIT="$PWD"; MODE=${1:-kept}; D="$KIT/results/drill-$MODE"; rm -rf "$D"; mkdir -p "$D"
export HTTP_PROXY=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9 http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9
export NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost
unset OPENROUTER_API_KEY PAI_REMOTE_URL
export PAI_WORKDIR="$D/work" PAI_MEMORY_DIR="$D/memory"
[ "$MODE" = fresh ] && export PAI_STATE_DIR="$(cygpath -m "$D/state" 2>/dev/null || echo "$D/state")"
bash kit/stop.sh >/dev/null 2>&1
echo "mode: $MODE | outside world reachable through the proxy setting? $(curl -s -m 5 -o /dev/null -w '%{http_code}' https://example.com || true) (000 = no)"
echo "search with no internet says: $(python -X utf8 kit/search.py test 2>&1 | head -1 | cut -c1-90)"
ask() { n=$1; shift; t0=$(date +%s); timeout -k 5 1200 bash kit/start.sh local "$1" > "$D/$n.log" 2>&1; echo "$n: exit $?, $(( $(date +%s)-t0 )) s"; sed 's/\x1b\[[0-9;]*m//g' "$D/$n.log" | grep -v '^\s*$' | cut -c1-190 | tail -3; }
ask save "Remember this about me: my favourite circuit simulator is ngspice. Save it to memory."
echo "  notes written: $(ls "$D/memory" 2>/dev/null | grep -v MEMORY.md | tr '\n' ' ') | mentions ngspice: $(grep -lis ngspice "$D/memory"/*.md 2>/dev/null | wc -l) file(s)"
ask recall "Which circuit simulator do I like best? Look it up in memory before answering."
echo "  recall answer mentions ngspice: $(sed 's/\x1b\[[0-9;]*m//g' "$D/recall.log" | tail -5 | grep -ci ngspice)"
bash kit/stop.sh >/dev/null 2>&1
echo "network errors logged by the agent program: $(grep -hciE 'ECONNREFUSED|ConnectionRefused|fetch failed|Unable to connect|proxy' "${PAI_STATE_DIR:-$KIT/agent/state}"/data/opencode/log/*.log 2>/dev/null | tail -1)"
