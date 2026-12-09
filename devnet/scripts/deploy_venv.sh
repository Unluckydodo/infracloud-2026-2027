#!/usr/bin/env bash
# DEEL 1 - Geautomatiseerde deployment met Python venv op ubuntu-te.
#   1. laatste versie ophalen uit GitHub
#   2. prep-script uitvoeren (folders, venv, dependencies)
#   3. vorige versie stoppen
#   4. beide Flask-apps starten in hun venv (nohup, op de achtergrond)
#   5. controleren of ze luisteren
# Starten vanuit LABVM:  bash scripts/deploy_from_labvm.sh venv <router-extern-IP>
# Of op de server zelf:  bash deploy_venv.sh
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/Unluckydodo/infracloud-2026-2027.git}"
BRANCH="${BRANCH:-main}"
export REPO_DIR="${REPO_DIR:-$HOME/infracloud-2026-2027}"
export SUBDIR="${SUBDIR:-devnet}"
export BASE="${BASE:-$HOME/flaskapps}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# git is nodig om de code op te halen (prep installeert de rest)
command -v git >/dev/null || { sudo apt-get update -y || true; sudo apt-get install -y git; }

echo "== 1. Laatste versie ophalen uit $REPO_URL"
if [ -d "$REPO_DIR/.git" ]; then
  git -C "$REPO_DIR" fetch --quiet origin
  git -C "$REPO_DIR" reset --quiet --hard "origin/$BRANCH"
else
  git clone --quiet --branch "$BRANCH" "$REPO_URL" "$REPO_DIR"
fi
git -C "$REPO_DIR" log -1 --format="   versie: %h  %s  (%cr)"

echo "== 2. Prep-script"
PREP="$SCRIPT_DIR/prep_venv.sh"
[ -f "$PREP" ] || PREP="$REPO_DIR/$SUBDIR/scripts/prep_venv.sh"
bash "$PREP"

echo "== 3. Vorige versie stoppen"
for APP in flask_app flask_app_login; do
  PIDFILE="$BASE/run/$APP.pid"
  if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    kill "$(cat "$PIDFILE")" && echo "   $APP gestopt (PID $(cat "$PIDFILE"))"
  fi
  rm -f "$PIDFILE"
done
# Docker-containers van deel 2 gebruiken dezelfde poorten
if command -v docker >/dev/null; then
  sudo docker rm -f flask_app flask_app_login >/dev/null 2>&1 || true
fi
sleep 1

echo "== 4. Apps starten in de virtual environment"
# Geheime sleutel voor de login-sessies: eenmalig genereren, niet in GitHub
[ -f "$BASE/secret_key" ] || { python3 -c 'import secrets; print(secrets.token_hex(32))' > "$BASE/secret_key"; chmod 600 "$BASE/secret_key"; }
export SECRET_KEY="$(cat "$BASE/secret_key")"
export DB_PATH="$BASE/data/user.db"

for APP in flask_app flask_app_login; do
  cd "$REPO_DIR/$SUBDIR/$APP"
  # nohup: blijft draaien na het sluiten van de SSH-sessie; setsid: eigen sessie
  setsid nohup "$BASE/venv/$APP/bin/python" "$APP.py" > "$BASE/logs/$APP.log" 2>&1 < /dev/null &
  echo $! > "$BASE/run/$APP.pid"
  echo "   $APP gestart (PID $(cat "$BASE/run/$APP.pid"), log: $BASE/logs/$APP.log)"
done

echo "== 5. Controle"
sleep 4
ss -lntp 2>/dev/null | grep -E ":(5050|5555) " || echo "   WAARSCHUWING: poorten niet gevonden - zie logs"
curl -s  -o /dev/null -w "   flask_app        http://localhost:5050   -> HTTP %{http_code}\n" http://localhost:5050/health || true
curl -sk -o /dev/null -w "   flask_app_login  https://localhost:5555  -> HTTP %{http_code}\n" https://localhost:5555/health || true

IP=$(hostname -I | awk '{print $1}')
echo "== Deployment klaar: http://$IP:5050  en  https://$IP:5555"
echo "   Stoppen:  kill \$(cat $BASE/run/flask_app.pid) \$(cat $BASE/run/flask_app_login.pid)"
