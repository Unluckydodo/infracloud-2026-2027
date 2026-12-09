#!/usr/bin/env bash
# DEEL 2 - Preparation script (Docker) voor de Linux-server ubuntu-te in CML.
#   1. nodige folders creëren
#   2. Docker installeren indien nodig (+ git)
#   3. Docker-service activeren en starten
#   4. werking van Docker controleren (docker info + hello-world)
#   5. host-firewall (ufw) openzetten voor SSH, 5050 en 5555
# Wordt aangeroepen door deploy_docker.sh.  Manueel:  bash prep_docker.sh
set -euo pipefail

BASE="${BASE:-$HOME/flaskapps}"

echo "== [prep-docker] 1. Folders creëren in $BASE"
mkdir -p "$BASE/data"

echo "== [prep-docker] 2. Docker en git installeren indien nodig"
if ! command -v docker >/dev/null; then
  sudo apt-get update -y || echo "   (waarschuwing: apt-get update gaf fouten, ga verder)"
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y docker.io
else
  echo "   Docker is al geïnstalleerd: $(docker --version)"
fi
command -v git >/dev/null || sudo apt-get install -y git

echo "== [prep-docker] 3. Docker-service activeren en starten"
sudo systemctl enable --now docker
systemctl is-active docker

echo "== [prep-docker] 4. Werking van Docker controleren"
sudo docker info --format '   Docker {{.ServerVersion}} - {{.Containers}} containers, {{.Images}} images'
sudo docker run --rm hello-world | grep -m1 "Hello from Docker"

echo "== [prep-docker] 5. Firewall (ufw)"
if command -v ufw >/dev/null; then
  sudo ufw allow 22/tcp   >/dev/null
  sudo ufw allow 5050/tcp >/dev/null
  sudo ufw allow 5555/tcp >/dev/null
  sudo ufw --force enable >/dev/null
  echo "   ufw actief (let op: Docker-poorten gaan via iptables-regels van Docker)"
fi
echo "== [prep-docker] klaar"
