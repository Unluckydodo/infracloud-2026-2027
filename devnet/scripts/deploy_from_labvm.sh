#!/usr/bin/env bash
# Deployment automatiseren VANUIT LABVM naar ubuntu-te in CML (via SSH).
# Kopieert het prep- en deployscript naar de server en voert ze daar uit.
#
# Gebruik:
#   bash scripts/deploy_from_labvm.sh venv   <host> [ssh-poort]     # deel 1
#   bash scripts/deploy_from_labvm.sh docker <host> [ssh-poort]     # deel 2
#
#   <host>       extern IP van router-1 (Static PAT 2222 -> 10.123.0.254:22)
#                of 10.123.0.254 als LABVM rechtstreeks in het LAN zit
#   [ssh-poort]  standaard 2222 (via router-1); gebruik 22 voor rechtstreeks
#   SSH_USER     standaard "cisco"
#
# Tip: eenmalig een SSH-sleutel plaatsen, dan hoeft het SSH-wachtwoord niet telkens:
#   ssh-keygen -t ed25519      (Enter, Enter)
#   ssh-copy-id -p 2222 cisco@<host>
set -euo pipefail

MODE="${1:?Gebruik: $0 venv|docker <host> [ssh-poort]}"
HOST="${2:?Geef het IP-adres van router-1 (extern) of van de server op}"
PORT="${3:-2222}"
USER_NAME="${SSH_USER:-cisco}"
DIR="$(cd "$(dirname "$0")" && pwd)"

case "$MODE" in
  venv)   FILES="$DIR/prep_venv.sh $DIR/deploy_venv.sh" ;;
  docker) FILES="$DIR/prep_docker.sh $DIR/deploy_docker.sh" ;;
  *) echo "Onbekende modus '$MODE' (venv of docker)"; exit 1 ;;
esac

echo ">> Scripts kopiëren naar $USER_NAME@$HOST:$PORT"
scp -P "$PORT" $FILES "$USER_NAME@$HOST:~/"

echo ">> deploy_$MODE.sh uitvoeren op de server (sudo kan om het wachtwoord vragen)"
ssh -t -p "$PORT" "$USER_NAME@$HOST" "bash ~/deploy_$MODE.sh"
