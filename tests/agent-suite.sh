#!/usr/bin/env bash
# Four agent tasks in a row on one running model: fix a bug, write files and a test, read a web page, a Roman Urdu request.
#   AGENT=lite bash tests/agent-suite.sh models/Qwen3.5-9B-Q4_K_M.gguf label
cd "$(dirname "$0")/.." || exit 1
KIT="$PWD"; . "$KIT/kit/env.sh"
MODEL=$1; LABEL=${2:-suite}; PORT=8089; SB=agent/sandbox; OC="$PWD/agent/node_modules/.bin/opencode"
SERVER=$(find runner -name 'llama-server.exe' | head -1)
rm -rf $SB; mkdir -p $SB results; cp agent/opencode.json $SB/; cp -r agent/.opencode $SB/ 2>/dev/null; sed -i "s/\"bash\": \"ask\"/\"bash\": \"allow\"/" $SB/opencode.json
cat > $SB/calc.py <<'PY'
def total(prices, tax_rate):
    subtotal = 0
    for p in prices:
        subtotal = p
    return subtotal * (1 + tax_rate)

if __name__ == "__main__":
    print(round(total([10, 20, 5], 0.2)))
PY
"$SERVER" -m "$MODEL" --port $PORT --host 127.0.0.1 -c 32768 -t 12 --jinja --reasoning-budget 0 > results/suite.$LABEL.server.log 2>&1 &
PID=$!
for i in $(seq 1 120); do curl -s "http://127.0.0.1:$PORT/health" | grep -q '"ok"' && break; sleep 2; done
ask() { n=$1; shift; t0=$(date +%s); ( cd $SB && timeout 900 "$OC" run ${AGENT:+--agent $AGENT} -m local/qwen3.5-9b "$1" < /dev/null ) > results/suite.$LABEL.$n.log 2>&1; echo "task $n: exit $?, $(( $(date +%s)-t0 )) s, tool steps $(grep -cE '^\S*(\$|→|←) ' results/suite.$LABEL.$n.log)"; }
verdict() { if eval "$2" >/dev/null 2>&1; then echo "  PASS  $1"; else echo "  FAIL  $1"; fi; }
ask fix "The file calc.py should print 42 when run with python, but it has a bug. Read the file, fix the bug, then run 'python calc.py' to confirm it prints 42."
verdict "calc.py prints 42" "[ \"\$(cd $SB && python calc.py)\" = 42 ]"
ask write "Read calc.py. Create notes.md with exactly three bullet points saying what the code does. Then create test_calc.py containing two assert statements that test the total function, and run it with python to confirm it passes."
verdict "notes.md has three bullets" "[ \$(grep -cE '^\s*[-*] ' $SB/notes.md) -eq 3 ]"
verdict "test_calc.py runs clean and has two asserts" "(cd $SB && python test_calc.py) && [ \$(grep -c 'assert' $SB/test_calc.py) -ge 2 ]"
ask web "Fetch the web page https://example.com and write its main heading, and nothing else, into a file called heading.txt."
verdict "heading.txt holds the heading" "grep -qi 'Example Domain' $SB/heading.txt"
ask urdu "calc.py mein aik naya function discount(price, percent) add karo jo discount ke baad ki qeemat wapas kare. Phir python chala kar check karo ke discount(200, 25) ka jawab 150 aata hai."
verdict "discount(200, 25) == 150" "(cd $SB && python -c 'from calc import discount; assert discount(200,25)==150')"
verdict "calc.py still prints 42" "[ \"\$(cd $SB && python calc.py)\" = 42 ]"
kill $PID 2>/dev/null
echo "load at end: $(powershell.exe -NoProfile -Command "(Get-CimInstance Win32_Processor).LoadPercentage" | tr -d '\r')%"
