# Testresultaten

**Status op 15 december:**
- De lokale tests zijn uitgevoerd op de laptop (Windows, Git Bash, Python 3.13).
- De DevNet-sandbox (10.10.20.180) was op dat moment **niet bereikbaar**: de VPN was niet verbonden of de reservering was verlopen. De tests op de server en de externe tests met de **nieuwe** scripts staan daarom op "NOG UITVOEREN". De commando's staan erbij: vul het werkelijke resultaat zelf in.
- Op 9 december werkte de vorige versie van de scripts in dezelfde sandbox: extern 13/13 voor venv en Docker, en redeployment van versie 1.1 via GitHub.

| # | Test | Commando | Verwacht | Werkelijk | OK? |
|---|---|---|---|---|---|
| 1 | Syntax van alle scripts | `for f in labvm/*.sh server/*.sh; do bash -n $f; done` | geen uitvoer | geen fouten (16 scripts) | OK |
| 2 | `set -e`-test | `bash -c 'set -e; false; echo "dit zie je niet"'; echo $?` | niets geprint, exitcode 1 | niets geprint, exitcode 1 | OK |
| 3 | venv lokaal: pakketten | `python -m venv ...; python -m pip install -r requirements.txt` | Flask 3.1.3 geïnstalleerd | Flask 3.1.3 in beide venvs | OK |
| 4 | Beide apps lokaal (venv), 13 tests | `sh labvm/test_e2e.sh localhost 5050 5555` | 13 geslaagd | 13 geslaagd, 0 mislukt | OK |
| 5 | `debug=False` | log van de app | `Debug mode: off` | `Debug mode: off` (beide apps) | OK |
| 6 | Database via `DATABASE_PATH` | app starten met `DATABASE_PATH=.../data_login/users.db` | users.db wordt daar aangemaakt (map ook) | map + users.db aangemaakt | OK |
| 7 | Login geldig / ongeldig | `curl -sk -F username=blijver -F password=... https://localhost:5555/login/v2` | geldig: successful, fout: Invalid | "V2 login successful", "Invalid username or password" | OK |
| 8 | Persistentie lokaal (app herstart) | account aanmaken → app stoppen → opnieuw starten → login | login lukt nog | login lukt na herstart | OK |
| 9 | show_db-programma | Python-snippet uit `labvm/show_db.sh` op de lokale users.db | tabel met gebruikers, hash ingekort | 3 gebruikers, hash 12 tekens + "..." | OK |
| 10 | Docker lokaal | `docker build` / `docker run` | images bouwen | Docker staat niet op de laptop | NIET GETEST |
| 11 | SSH zonder wachtwoord | `bash labvm/setup_ssh_key.sh` | "OK: inloggen zonder wachtwoord werkt" | | NOG UITVOEREN |
| 12 | Deployment venv | `bash labvm/deploy_venv.sh` | blokken 1–6 zonder fout, HTTP 200 intern en extern, commit gelijk | | NOG UITVOEREN |
| 13 | 2e uitvoering venv | `bash labvm/deploy_venv.sh` (nog eens) | geen fouten ("bestaat al") | | NOG UITVOEREN |
| 14 | Extern venv | `sh labvm/test_e2e.sh 10.10.20.180 50505 55555` | 13 geslaagd | | NOG UITVOEREN |
| 15 | Eén app stoppen | `ssh -p 2222 cisco@10.10.20.180 'bash ~/infracloud-2026-2027/devnet/server/stop_venv.sh flask_app; sudo ss -lntp \| grep -E ":(5050\|5555) "'` | alleen 5555 luistert nog | | NOG UITVOEREN |
| 16 | Deployment Docker | `bash labvm/deploy_docker.sh` | images gebouwd, 2 containers "healthy", `docker port` correct, HTTP 200 | | NOG UITVOEREN |
| 17 | 2e uitvoering Docker | `bash labvm/deploy_docker.sh` (nog eens) | geen fout, containers vervangen | | NOG UITVOEREN |
| 18 | Extern Docker | `sh labvm/test_e2e.sh 10.10.20.180 50505 55555` | 13 geslaagd | | NOG UITVOEREN |
| 19 | Intern (Alpine client-1) | `apk add curl` + `sh test_e2e.sh 10.123.0.254` | 13 geslaagd | | NOG UITVOEREN |
| 20 | Persistentie Docker | `bash labvm/test_persistentie.sh` | "OK: account is bewaard gebleven", volume getoond | | NOG UITVOEREN |
| 21 | Volume verwijderen + backup terug | `bash labvm/test_persistentie.sh --met-volume-rm` | na volume rm: Invalid; na restore: successful | | NOG UITVOEREN |
| 22 | Update 1.1 → 1.2 | versie aanpassen, `git commit -am ...`, `git push`, `bash labvm/deploy_docker.sh`, `curl http://10.10.20.180:50505/health` | `"version":"1.2"`, login werkt nog | | NOG UITVOEREN |
| 23 | Status | `bash labvm/status.sh` | alle blokken gevuld, commit gelijk | | NOG UITVOEREN |
| 24 | Router NAT | `show ip nat translations` / `show ip nat statistics` | 3 static-regels + dynamische bij verkeer | | NOG UITVOEREN |
