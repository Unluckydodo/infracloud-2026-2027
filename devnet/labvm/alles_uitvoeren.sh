#!/bin/bash
# ============================================================
# alles_uitvoeren.sh - de volledige demo met één commando
# Waar:   op de LABVM (of laptop met Git Bash), in de map devnet
# Start:  bash labvm/alles_uitvoeren.sh                 -> alles na elkaar
#         bash labvm/alles_uitvoeren.sh --pauze         -> wacht op Enter na elke stap
#         bash labvm/alles_uitvoeren.sh --met-volume-rm -> ook het volume verwijderen
#                                                         en de backup terugzetten
# Stappen:
#   1. Deel 1: deployment met venv        (deploy_venv.sh)
#   2. Deel 1: testen van buitenaf        (test_e2e.sh, 13 tests)
#   3. Deel 2: deployment met Docker      (deploy_docker.sh)
#   4. Deel 2: testen van buitenaf        (test_e2e.sh, 13 tests)
#   5. Persistente data                   (test_persistentie.sh)
#   6. Gebruikers in de database          (show_db.sh)
#   7. Status: server en GitHub vergelijken (status.sh)
# set -e: stopt bij de eerste fout, zodat je meteen ziet welke stap faalt.
# ============================================================
set -e

# Altijd vanuit de map devnet werken, waar je het script ook start
cd "$(dirname "$0")/.."
source labvm/config.sh

PAUZE=0
PERS_OPTIE=""
for arg in "$@"; do
    case "$arg" in
        --pauze)         PAUZE=1 ;;
        --met-volume-rm) PERS_OPTIE="--met-volume-rm" ;;
    esac
done

START=$(date +%s)
stap() {
    echo
    echo "############################################################"
    echo "###  STAP $1"
    echo "############################################################"
    if [ "$PAUZE" = 1 ]; then read -r -p "Druk op Enter om te starten..." _; fi
}

stap "1/7  Deel 1 - deployment met venv"
bash labvm/deploy_venv.sh

stap "2/7  Deel 1 - testen van buitenaf (http://$ROUTER_IP:$EXT_APP_PORT, https://$ROUTER_IP:$EXT_LOGIN_PORT)"
sh labvm/test_e2e.sh "$ROUTER_IP" "$EXT_APP_PORT" "$EXT_LOGIN_PORT"

stap "3/7  Deel 2 - deployment met Docker (venv-apps worden eerst gestopt)"
bash labvm/deploy_docker.sh

stap "4/7  Deel 2 - testen van buitenaf"
sh labvm/test_e2e.sh "$ROUTER_IP" "$EXT_APP_PORT" "$EXT_LOGIN_PORT"

stap "5/7  Persistente data (account overleeft een nieuwe deployment)"
bash labvm/test_persistentie.sh $PERS_OPTIE

stap "6/7  Gebruikers in de database (wachtwoord-hash ingekort)"
bash labvm/show_db.sh

stap "7/7  Status: draait de server de laatste versie van GitHub?"
bash labvm/status.sh

echo
echo "============================================================"
echo "  ALLES GESLAAGD in $(( $(date +%s) - START )) seconden"
echo "  flask_app:       http://$ROUTER_IP:$EXT_APP_PORT"
echo "  flask_app_login: https://$ROUTER_IP:$EXT_LOGIN_PORT"
echo "============================================================"
