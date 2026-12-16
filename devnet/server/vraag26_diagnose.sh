#!/bin/bash
# ============================================================
# vraag26_diagnose.sh - demo voor evaluatievraag 26
# "Een app werkt via localhost, maar is extern onbereikbaar.
#  Hoe bepaal je op welk punt het verkeer vastloopt?"
# Waar:   CML-server ubuntu-te (stappen 1-5: de server zelf)
# Start:  bash ~/infracloud-2026-2027/devnet/server/vraag26_diagnose.sh
# Daarna: client-1 (intern), router-1 (NAT) en LABVM (extern) - zie de tips op het einde.
# ============================================================
CODE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
pauze() { echo; read -rp ">>> Enter voor de volgende stap..." _; echo; }

echo "== Stap 1: werkt de app op de server zelf (localhost)?"
curl -s  -m 5 -o /dev/null -w "   http://localhost:5050/health   -> HTTP %{http_code}\n" http://localhost:5050/health
curl -sk -m 5 -o /dev/null -w "   https://localhost:5555/health  -> HTTP %{http_code}\n" https://localhost:5555/health
pauze

echo "== Stap 2: luisteradres - 0.0.0.0 (alle netwerkkaarten) of enkel 127.0.0.1?"
ss -lnt | grep -E ':5050 |:5555 '
echo "   0.0.0.0 = ook van buiten bereikbaar; 127.0.0.1 = enkel localhost (fout)"
pauze

echo "== Stap 3: Docker - is de poort gekoppeld (-p)?"
sudo docker port flask-app 2>/dev/null       || echo "   (container flask-app draait niet - venv-versie?)"
sudo docker port flask-app-login 2>/dev/null || true
pauze

echo "== Stap 4: firewall op de server"
sudo ufw status | head -12
sudo iptables -L INPUT -n | head -5
pauze

echo "== Stap 5: IP-adres en route naar de router (gateway)"
ip -4 addr show | grep inet
ip route | grep default
ping -c 2 -W 2 10.123.0.1 | tail -2
pauze

echo "== Volgende stappen (buiten de server):"
echo "   6. client-1 (intern, CML-console): wget -qO- http://10.123.0.254:5050/health"
echo "   7. router-1: show ip nat translations"
echo "                show run | include ip nat inside source static"
echo "                show ip interface brief   (E0/0 = ip nat outside, E0/1 = ip nat inside)"
echo "   8. LABVM (extern): curl http://10.10.20.180:50505/health"
echo "   Waar het eerst faalt, zit het probleem."
