#!/bin/bash
# ============================================================
# vraag21_dockerfiles.sh - demo voor evaluatievraag 21
# "Vergelijk de twee Dockerfiles. Welke instructies worden bij het
#  bouwen uitgevoerd en welk commando start de app?"
# Waar:   CML-server ubuntu-te
# Start:  bash ~/infracloud-2026-2027/devnet/server/vraag21_dockerfiles.sh
# Na elke stap wacht het script op Enter, zodat je kunt uitleggen.
# ============================================================
set -e
CODE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$CODE_DIR"
pauze() { echo; read -rp ">>> Enter voor de volgende stap..." _; echo; }
instructies() { grep -v '^ *#' "$1" | grep -v '^ *$'; }   # zonder commentaar

echo "== Stap 1: Dockerfile van flask_app (alleen de instructies)"
instructies flask_app/Dockerfile
pauze

echo "== Stap 2: Dockerfile van flask_app_login"
instructies flask_app_login/Dockerfile
pauze

echo "== Stap 3: de verschillen (< flask_app   > flask_app_login)"
diff <(instructies flask_app/Dockerfile) <(instructies flask_app_login/Dockerfile) || true
pauze

echo "== Stap 4: bouwen -> FROM, WORKDIR, COPY, RUN worden NU uitgevoerd"
echo "\$ sudo docker build -t flask-app-image flask_app"
sudo docker build -t flask-app-image flask_app
pauze

echo "== Stap 5: welk commando start de app? (CMD, pas bij docker run)"
sudo docker inspect -f '{{.Config.Cmd}}' flask-app-image flask-app-login-image
echo
echo "== Klaar: build = FROM/WORKDIR/COPY/RUN -> image; CMD = start van de container"
