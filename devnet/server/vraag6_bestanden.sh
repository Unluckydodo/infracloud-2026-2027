#!/bin/bash
# ============================================================
# vraag6_bestanden.sh - demo voor evaluatievraag 6
# "Welke bestanden heeft iemand nodig om jouw toepassingen op een
#  nieuwe server te installeren? Toon ze in GitHub."
# Waar:   CML-server ubuntu-te (of LABVM), in de kloon van de repo
# Start:  bash ~/infracloud-2026-2027/devnet/server/vraag6_bestanden.sh
# Daarna dezelfde bestanden tonen op GitHub:
#   https://github.com/Unluckydodo/infracloud-2026-2027/tree/main/devnet
# ============================================================
set -e
CODE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$CODE_DIR"
pauze() { echo; read -rp ">>> Enter voor de volgende stap..." _; echo; }

echo "== Stap 1: de README beschrijft de installatie"
grep -n "^## " README.md
pauze

echo "== Stap 2: broncode, templates en statische bestanden (wat in GitHub staat)"
for app in flask_app flask_app_login; do
    echo "-- $app"
    git ls-files "$app" | grep -E '\.py$|templates/|static/' | sed 's/^/   /'
done
pauze

echo "== Stap 3: dependencies (requirements.txt)"
for app in flask_app flask_app_login; do
    echo "-- $app/requirements.txt"; sed 's/^/   /' "$app/requirements.txt"
done
pauze

echo "== Stap 4: Docker (Dockerfile + .dockerignore) en configuratie"
git ls-files | grep -E 'Dockerfile|\.dockerignore|labvm/config.sh' | sed 's/^/   /'
pauze

echo "== Stap 5: de scripts die de installatie automatiseren"
git ls-files server labvm | grep '\.sh$' | sed 's/^/   /'
pauze

echo "== Stap 6: wat bewust NIET in GitHub staat (.gitignore)"
grep -v '^#' .gitignore | grep -v '^$' | sed 's/^/   /'
echo
echo "   Op de server bestaan ze wel, maar git negeert ze:"
ls -d ~/venvs ~/flask_data/login/users.db ~/flask_data/secret_key 2>/dev/null | sed 's/^/   /' || true
echo
echo "== Versie: $(git log -1 --format='%h %s')"
echo "   Zelfde bestanden op GitHub: https://github.com/Unluckydodo/infracloud-2026-2027/tree/main/devnet"
