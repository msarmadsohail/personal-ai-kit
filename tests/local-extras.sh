#!/usr/bin/env bash
# Local tier only: memory save, memory recall, and a web search question. Each is a separate one-shot session.
#   bash tests/local-extras.sh
cd "$(dirname "$0")/.." || exit 1
mkdir -p results; bash kit/stop.sh >/dev/null 2>&1
echo "load before: $(powershell.exe -NoProfile -Command "(Get-CimInstance Win32_Processor).LoadPercentage" | tr -d '\r')%"
ask() { n=$1; shift; t0=$(date +%s); timeout -k 5 1200 bash kit/start.sh local "$1" > results/local-$n.log 2>&1; echo "$n: exit $?, $(( $(date +%s)-t0 )) s"; sed 's/\x1b\[[0-9;]*m//g' results/local-$n.log | grep -v '^\s*$' | cut -c1-200 | tail -4; }
before=$(ls memory | wc -l)
ask save "Remember this about me: my favourite circuit simulator is ngspice. Save it to memory."
echo "  memory files before $before, after $(ls memory | wc -l); ngspice mentioned in: $(grep -lis ngspice memory/*.md | tr '\n' ' ')"
ask recall "Which circuit simulator do I like best? Check your memory before answering."
ask search "Search the web: what is the newest stable version of ngspice? Give the version number and the address of the page you used."
bash kit/stop.sh >/dev/null 2>&1
echo "load after: $(powershell.exe -NoProfile -Command "(Get-CimInstance Win32_Processor).LoadPercentage" | tr -d '\r')%"
