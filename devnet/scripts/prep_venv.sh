#!/usr/bin/env bash
# DEEL 1 - Preparation script (Python venv) voor de Linux-server ubuntu-te in CML.
#   1. nodige Linux-pakketten installeren (git, python3, venv, pip)
#   2. nodige folders creëren
#   3. per Flask-app een Python virtual environment creëren
#   4. Flask en de overige dependencies installeren uit requirements.txt
#   5. host-firewall (ufw) openzetten voor SSH, 5050 en 5555
#   6. de werking controleren
# Wordt normaal aangeroepen door deploy_venv.sh (na het ophalen van de code).
# Manueel:  bash prep_venv.sh
set -euo pipefail

REPO_DIR="${REPO_DIR:-$HOME/infracloud-2026-2027}"
SUBDIR="${SUBDIR:-devnet}"
BASE="${BASE:-$HOME/flaskapps}"          # venvs, logs, pid-files, data: buiten de repo
APPS="flask_app flask_app_login"

echo "== [prep] 1. Linux-pakketten controleren"
MISSING=""
for p in git curl python3 python3-venv python3-pip; do
  dpkg -s "$p" >/dev/null 2>&1 || MISSING="$MISSING $p"
done
if [ -n "$MISSING" ]; then
  echo "   installeren:$MISSING"
  sudo apt-get update -y || echo "   (waarschuwing: apt-get update gaf fouten, ga verder)"
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y $MISSING
else
  echo "   alles aanwezig"
fi

echo "== [prep] 2. Folders creëren in $BASE"
mkdir -p "$BASE/venv" "$BASE/logs" "$BASE/run" "$BASE/data"

echo "== [prep] 3+4. venv + dependencies per app"
for APP in $APPS; do
  REQ="$REPO_DIR/$SUBDIR/$APP/requirements.txt"
  [ -f "$REQ" ] || { echo "   FOUT: $REQ niet gevonden (eerst de repo ophalen)"; exit 1; }
  if [ ! -x "$BASE/venv/$APP/bin/python" ]; then
    echo "   venv aanmaken: $BASE/venv/$APP"
    python3 -m venv "$BASE/venv/$APP"
  fi
  "$BASE/venv/$APP/bin/python" -m pip install --quiet --upgrade pip
  "$BASE/venv/$APP/bin/python" -m pip install --quiet -r "$REQ"
  echo "   $APP: $("$BASE/venv/$APP/bin/python" -m pip show flask | grep ^Version)  (Flask)"
done

echo "== [prep] 5. Firewall (ufw)"
if command -v ufw >/dev/null; then
  sudo ufw allow 22/tcp   >/dev/null
  sudo ufw allow 5050/tcp >/dev/null
  sudo ufw allow 5555/tcp >/dev/null
  sudo ufw --force enable >/dev/null
  sudo ufw status | grep -E "22|5050|5555" || true
else
  echo "   ufw niet aanwezig - overgeslagen"
fi

echo "== [prep] 6. Controle"
git --version
python3 --version
ls -d "$BASE"/venv/*
echo "== [prep] klaar"
