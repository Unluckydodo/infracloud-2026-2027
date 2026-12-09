#!/usr/bin/env bash
# DEEL 2 - Geautomatiseerde deployment met Docker op ubuntu-te.
#   1. prep-script uitvoeren (Docker installeren/starten/testen)
#   2. laatste versie van de GitHub-repository ophalen
#   3. Docker-images bouwen
#   4. vorige versies van de containers stoppen en verwijderen
#   5. nieuwe containers starten met de juiste port mapping
#   6. controleren
# Starten vanuit LABVM:  bash scripts/deploy_from_labvm.sh docker <router-extern-IP>
# Of op de server zelf:  bash deploy_docker.sh
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/Unluckydodo/infracloud-2026-2027.git}"
BRANCH="${BRANCH:-main}"
REPO_DIR="${REPO_DIR:-$HOME/infracloud-2026-2027}"
SUBDIR="${SUBDIR:-devnet}"
export BASE="${BASE:-$HOME/flaskapps}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "== 1. Prep-script"
PREP="$SCRIPT_DIR/prep_docker.sh"
[ -f "$PREP" ] || PREP="$REPO_DIR/$SUBDIR/scripts/prep_docker.sh"
bash "$PREP"

echo "== 2. Laatste versie ophalen uit $REPO_URL"
if [ -d "$REPO_DIR/.git" ]; then
  git -C "$REPO_DIR" fetch --quiet origin
  git -C "$REPO_DIR" reset --quiet --hard "origin/$BRANCH"
else
  git clone --quiet --branch "$BRANCH" "$REPO_URL" "$REPO_DIR"
fi
git -C "$REPO_DIR" log -1 --format="   versie: %h  %s  (%cr)"
SRC="$REPO_DIR/$SUBDIR"

# venv-deployment van deel 1 stoppen: Docker kan een bezette poort niet publiceren
for APP in flask_app flask_app_login; do
  PIDFILE="$BASE/run/$APP.pid"
  if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    kill "$(cat "$PIDFILE")" && echo "   venv-versie van $APP gestopt"
  fi
  rm -f "$PIDFILE"
done

echo "== 3. Docker-images bouwen"
sudo docker build -q -t flask_app-image:latest       "$SRC/flask_app"
sudo docker build -q -t flask_app_login-image:latest "$SRC/flask_app_login"

echo "== 4. Vorige containers stoppen en verwijderen"
for C in flask_app flask_app_login; do
  if sudo docker container inspect "$C" >/dev/null 2>&1; then
    sudo docker rm -f "$C" >/dev/null && echo "   oude container $C verwijderd"
  fi
done

echo "== 5. Nieuwe containers starten (port mapping host:container)"
[ -f "$BASE/secret_key" ] || { python3 -c 'import secrets; print(secrets.token_hex(32))' > "$BASE/secret_key"; chmod 600 "$BASE/secret_key"; }

# Staat api.open-meteo.com vast in /etc/hosts van de server (bv. omdat de DNS
# van de CML-sandbox die naam blokkeert), geef dat dan ook aan de container.
ADD_HOST=()
OM_IP=$(awk '$2=="api.open-meteo.com"{print $1; exit}' /etc/hosts)
[ -n "$OM_IP" ] && ADD_HOST=(--add-host "api.open-meteo.com:$OM_IP")

sudo docker run -d --name flask_app --restart unless-stopped \
  -p 5050:5050 "${ADD_HOST[@]}" \
  flask_app-image:latest >/dev/null

sudo docker run -d --name flask_app_login --restart unless-stopped \
  -p 5555:5555 \
  -e SECRET_KEY="$(cat "$BASE/secret_key")" \
  -v login_data:/home/flask_app_login/data \
  flask_app_login-image:latest >/dev/null

echo "== 6. Controle"
sleep 5
sudo docker ps --filter "name=flask_app" --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"
curl -s  -o /dev/null -w "   flask_app        http://localhost:5050   -> HTTP %{http_code}\n" http://localhost:5050/health || true
curl -sk -o /dev/null -w "   flask_app_login  https://localhost:5555  -> HTTP %{http_code}\n" https://localhost:5555/health || true
curl -s http://localhost:5050/health || true; echo

IP=$(hostname -I | awk '{print $1}')
echo "== Deployment klaar: http://$IP:5050  en  https://$IP:5555"
