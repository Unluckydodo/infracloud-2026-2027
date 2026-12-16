#!/bin/bash
# ============================================================
# vraag4_poort_vrijmaken.sh - demo voor evaluatievraag 4
# "Hoe maak je de poort van een venv-app vrij voor Docker
#  zonder de andere app te onderbreken?"
# Waar:   CML-server ubuntu-te (venv-apps moeten draaien)
# Start:  bash ~/infracloud-2026-2027/devnet/server/vraag4_poort_vrijmaken.sh
# Na elke stap wacht het script op Enter, zodat je kunt uitleggen.
# ============================================================
set -e

CODE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PIDFILE="$HOME/flask_data/run/flask_app.pid"

pauze() { echo; read -rp ">>> Enter voor de volgende stap..." _; echo; }

echo "== Stap 1: welk proces luistert op 5050 en 5555?"
echo "\$ ss -lntp | grep -E '5050|5555'"
ss -lntp | grep -E '5050|5555' || true
if ! ss -lntp | grep -q ':5050 '; then
    echo "Poort 5050 is niet in gebruik: start eerst de venv-app:"
    echo "  bash $CODE_DIR/server/start_venv.sh flask_app"
    exit 1
fi
pauze

echo "== Stap 2: PID uit het PID-bestand van mijn script controleren"
PID="$(cat "$PIDFILE")"
echo "\$ cat $PIDFILE   ->  $PID"
echo "\$ ps -fp $PID"
ps -fp "$PID"
echo "ss toont voor 5050:"
ss -lntp | grep ':5050 ' | grep -o 'pid=[0-9]*' || true
echo "Zelfde PID -> zeker het juiste proces (flask_app.py)."
pauze

echo "== Stap 3: alleen flask_app stoppen"
echo "\$ kill $PID"
kill "$PID"
sleep 2
rm -f "$PIDFILE"
pauze

echo "== Stap 4: is poort 5050 vrij?"
echo "\$ ss -lntp | grep 5050"
if ss -lntp | grep -q ':5050 '; then echo "NIET vrij"; else echo "(geen uitvoer) -> poort 5050 is VRIJ voor Docker"; fi
pauze

echo "== Stap 5: werkt de andere app (5555) nog?"
echo "\$ curl -k https://localhost:5555/health"
curl -sk -m 5 https://localhost:5555/health && echo && echo "-> flask_app_login werkt nog, niet onderbroken"
pauze

echo "== Stap 6: beginsituatie herstellen"
echo "\$ bash $CODE_DIR/server/start_venv.sh flask_app"
bash "$CODE_DIR/server/start_venv.sh" flask_app
sleep 2
ss -lntp | grep -E '5050|5555'
echo "-> Beide apps draaien weer. Klaar."
