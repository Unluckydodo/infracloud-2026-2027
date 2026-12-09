# Automated Deployment of Flask Applications

Twee Flask-applicaties die vanuit GitHub automatisch gedeployed worden op de Linux-server **ubuntu-te** in CML:
**deel 1** met een Python virtual environment (venv), **deel 2** met Docker-containers.
Gebaseerd op de opdracht *Automated Deployment of Flask Applications*, de presentatie *Python VENV, Flask & Docker Experiments*
en [yroosel/PythonExperiments](https://github.com/yroosel/PythonExperiments/tree/main/flask_app).

## De applicaties

| App | Poort (server) | Extern (Static PAT) | Functionaliteit |
|---|---|---|---|
| `flask_app` | 5050 (HTTP) | **50505** | IP-gateway van de client, datum en tijd (live klok), landkaart (OpenStreetMap), actueel weerbericht (Open-Meteo API), versienummer. Pagina's: `/`, `/time`, `/map`, `/weather`, `/health` |
| `flask_app_login` | 5555 (HTTPS) | **55555** | API `/signup/v1`, `/login/v1` (plaintext, onveilig), `/signup/v2`, `/login/v2` (salted hash), `/delete/all`. Webapp: `/signup`, `/login`, `/account` (account_created, last_login, num_logins), `/password`, `/logout` |

## Netwerk (CML-lab "ThousandEyes-Splunk_Flask_App_Docker")

```
LABVM ── External Connector ── E0/0 (DHCP) router-1  Dynamic NAT (PAT) + Static PAT
                                       E0/1 10.123.0.1/24
                                            │
                                     SW2 10.123.0.251
                         ┌──────────────────┼──────────────────┐
                 server-1 .252      client-1 .253 (Alpine)   ubuntu-te .254 (Flask/Docker)
```

| Extern (router-1 E0/0) | Intern | Doel |
|---|---|---|
| `<router-IP>:50505` | `10.123.0.254:5050` | flask_app (5050 is gereserveerd in CML) |
| `<router-IP>:55555` | `10.123.0.254:5555` | flask_app_login (HTTPS) |
| `<router-IP>:2222` | `10.123.0.254:22` | SSH, voor de deployment vanuit LABVM |

### In de DevNet CML-sandbox (getest op 9 december)

De System Bridge van de sandbox geeft geen DHCP en blokkeert DNS naar 8.8.8.8/1.1.1.1. Daarom:

- **router-1 E0/0:** vast adres `10.10.20.180/24`, `ip route 0.0.0.0 0.0.0.0 10.10.20.254` (i.p.v. DHCP). **`<router-IP>` = `10.10.20.180`.**
- **ubuntu-te DNS:** `208.67.222.222` / `208.67.220.220` (OpenDNS) in `/etc/netplan/*.yaml`, daarna `sudo netplan apply`.
- **Weer-API:** OpenDNS blokkeert ook `api.open-meteo.com`. Oplossing: `echo "157.90.83.168 api.open-meteo.com" | sudo tee -a /etc/hosts`; `deploy_docker.sh` geeft die regel via `--add-host` door aan de container.
- **apt:** OpenDNS blokkeert `security.ubuntu.com`, dus `sudo sed -i 's#http://security.ubuntu.com#http://archive.ubuntu.com#g' /etc/apt/sources.list.d/*.sources`.

Testresultaat vanaf de pc (via VPN, extern via de router): `sh scripts/test_e2e.sh 10.10.20.180 50505 55555` → **13 geslaagd, 0 mislukt**.

## Inhoud van de repository

```
devnet/
├── flask_app/          flask_app.py, templates/, static/, requirements.txt, Dockerfile, .dockerignore
├── flask_app_login/    flask_app_login.py, templates/, static/, requirements.txt, Dockerfile, .dockerignore
│                       test_script_flask_app_login.sh (curl)  test_client_flask_app_login.py (requests)
├── scripts/
│   ├── run_venv_local.sh     LABVM: beide apps lokaal in een venv starten
│   ├── prep_venv.sh          DEEL 1 prep-script (folders, venv, dependencies)
│   ├── deploy_venv.sh        DEEL 1 deployment (GitHub → prep → apps starten in venv)
│   ├── prep_docker.sh        DEEL 2 prep-script (Docker installeren, starten, testen)
│   ├── deploy_docker.sh      DEEL 2 deployment (prep → GitHub → build → oude containers weg → run)
│   ├── deploy_from_labvm.sh  start deel 1 of deel 2 VANUIT LABVM via SSH
│   └── test_e2e.sh           end-to-end test (intern en extern)
├── network/
│   ├── router_config.ios     router-1: Dynamic NAT (PAT) + Static PAT
│   └── server_netplan.yaml   IP-configuratie ubuntu-te (ter controle)
└── docker-compose.yml        alternatief: beide containers met één commando
```
Niet in GitHub (`.gitignore`): `venv/`, databases (`*.db`), `.env` en sleutels.

---

# Deel 1: Python venv

## 1. Voorbereiden en testen in LABVM

Manuele deployment in een Python venv:
```bash
git clone https://github.com/Unluckydodo/infracloud-2026-2027.git
cd infracloud-2026-2027/devnet/flask_app
python3 -m venv venv                 # virtual environment aanmaken
source venv/bin/activate             # activeren (enkel voor de huidige shell)
pip install -r requirements.txt      # dependencies installeren
python flask_app.py                  # → http://localhost:5050
deactivate
```
Doe hetzelfde in `flask_app_login`: `python flask_app_login.py` start op `https://localhost:5555`. Je krijgt een certificaatwaarschuwing (self-signed), die mag je accepteren.

Je kunt beide apps ook in één keer starten:
```bash
bash scripts/run_venv_local.sh
```
De login-app testen terwijl ze draait:
```bash
bash flask_app_login/test_script_flask_app_login.sh      # curl
python flask_app_login/test_client_flask_app_login.py    # Python requests
```

## 2. GitHub-repository

https://github.com/Unluckydodo/infracloud-2026-2027, map `devnet/`. De repository bevat de bronbestanden, de templates en static-bestanden, de `requirements.txt` per app, de scripts en deze README.

## 3. Preparation script: `scripts/prep_venv.sh`

1. installeert git, python3, python3-venv en python3-pip als ze ontbreken
2. maakt de folders `~/flaskapps/{venv,logs,run,data}`
3. maakt per app een venv in `~/flaskapps/venv/<app>` (buiten de repo)
4. installeert Flask en de overige dependencies uit `requirements.txt`
5. zet de firewall (ufw) open voor 22, 5050 en 5555
6. controleert het resultaat (versies, venvs)

Testen op de server: `bash prep_venv.sh`

## 4. Netwerkinfrastructuur

Het geïmporteerde lab heeft op router-1 al Dynamic NAT (PAT) en Static PAT voor 5050→50505 en 22→2222. Enkel 5555→55555 moet nog toegevoegd worden: zie [network/router_config.ios](network/router_config.ios). Kijk eerst met `show running-config | include nat` wat al ingesteld is.
- **Dynamic NAT (PAT):** `ip nat inside source list NAT_INSIDE interface Ethernet0/0 overload` geeft het LAN internettoegang.
- **Static PAT:** `ip nat inside source static tcp 10.123.0.254 5050 interface Ethernet0/0 50505` (en 55555 en 2222).

Controleren:
- op de router: `show ip nat translations` en `show ip interface brief`, waar je ook het externe IP vindt
- op ubuntu-te: `ping 8.8.8.8` en `curl -I https://github.com`

## 5. Deployment automatiseren (vanuit LABVM)

```bash
bash scripts/deploy_from_labvm.sh venv <router-extern-IP>        # via Static PAT 2222
# of als LABVM rechtstreeks in het LAN zit:
bash scripts/deploy_from_labvm.sh venv 10.123.0.254 22
```
Dit kopieert `prep_venv.sh` en `deploy_venv.sh` naar de server en voert ze uit via SSH:
1. de **laatste versie** ophalen uit GitHub (`git clone`, of bij een volgende keer `git fetch` + `reset`)
2. het **prep-script** uitvoeren
3. een eventuele vorige versie stoppen (via de PID-files)
4. **beide apps starten in hun venv** met `nohup … &`, met de logs in `~/flaskapps/logs/` en de PID in `~/flaskapps/run/`
5. controleren met `ss -lntp` en `curl /health`

Stoppen: `kill $(cat ~/flaskapps/run/flask_app.pid)`.
`nohup` zorgt dat de app blijft draaien als je de SSH-sessie sluit. Een venv hoeft niet "actief" te blijven: het script start de Python van de venv rechtstreeks.

## 6. End-to-end testing

| Test | Commando |
|---|---|
| Apps actief op de server | `ss -lntp \| grep -E '5050\|5555'`, `cat ~/flaskapps/logs/flask_app.log` |
| Intern (vanaf ubuntu-te) | `curl http://localhost:5050` |
| Intern (vanaf client-1, Alpine) | `sudo apk add curl lynx`, dan `sh test_e2e.sh 10.123.0.254` of `lynx http://10.123.0.254:5050` |
| Extern (vanaf LABVM) | `sh scripts/test_e2e.sh <router-extern-IP> 50505 55555` of in de browser `http://<router-IP>:50505` |

`test_e2e.sh` doet 13 controles:
- flask_app: bereikbaarheid, weer en kaart
- de API: v1 en v2 signup en login, en een fout wachtwoord
- de webapp: signup, login, account, wachtwoord wijzigen en toegang zonder login

---

# Deel 2: Docker

## 1. Voorbereiden en testen: Docker in LABVM

Elke app heeft een eigen `Dockerfile` en `.dockerignore`. Manueel:
```bash
cd devnet/flask_app
docker build -t flask_app-image .                        # mind the dot
docker run -d --name flask_app -p 5050:5050 flask_app-image

cd ../flask_app_login
docker build -t flask_app_login-image .
docker run -d --name flask_app_login -p 5555:5555 -e SECRET_KEY=test \
       -v login_data:/home/flask_app_login/data flask_app_login-image

docker ps                       # beide containers actief?
curl http://localhost:5050/health
curl -k https://localhost:5555/health
docker logs flask_app ; docker image history flask_app-image
docker rm -f flask_app flask_app_login                  # opruimen
```
Een alternatief voor beide containers samen is `SECRET_KEY=test docker compose up -d --build`.

**Uitleg bij de Dockerfile:**
- `FROM python:3.12-slim`: een licht basisimage met Python.
- `WORKDIR`: de werkmap in de container.
- `COPY requirements.txt` + `RUN pip install --no-cache-dir -r requirements.txt`: eerst de dependencies, zodat die laag gecachet wordt.
- `COPY` van de code, templates en static.
- `USER appuser`: de container draait niet als root.
- `EXPOSE`: documenteert de poort, maar publiceert ze niet. Dat doet `-p`.
- `CMD ["python", "flask_app.py"]`: het commando dat de container start.

## 2. GitHub-repository aanpassen

Dezelfde repository als deel 1, aangevuld met de Dockerfiles, de `.dockerignore`-bestanden, `docker-compose.yml`, `prep_docker.sh`, `deploy_docker.sh` en deze README.

## 3. Preparation script: `scripts/prep_docker.sh`

1. maakt de folders aan
2. installeert Docker (`docker.io`) en git als ze ontbreken
3. activeert en start de Docker-service (`systemctl enable --now docker`)
4. controleert of Docker werkt met `docker info` en `docker run --rm hello-world`
5. zet de firewall (ufw) open

## 4. Netwerkinfrastructuur

- **Router:** dezelfde Dynamic NAT (PAT) en Static PAT als in deel 1. Omdat we dezelfde poorten gebruiken, blijft de router ongewijzigd.
- **Port mapping op de server:** `-p 5050:5050` en `-p 5555:5555` (hostpoort:containerpoort).
- **De keten:** `<router-IP>:50505` → Static PAT → `10.123.0.254:5050` → Docker port mapping → container:5050.

## 5. Deployment automatiseren (vanuit LABVM)

```bash
bash scripts/deploy_from_labvm.sh docker <router-extern-IP>
```
Wat het script op de server doet:
1. het **prep-script** uitvoeren
2. de **laatste versie** ophalen uit GitHub
3. de **Docker-images bouwen** (`flask_app-image`, `flask_app_login-image`)
4. de **vorige containers stoppen en verwijderen**, en ook de venv-versie van deel 1, omdat die dezelfde poort bezet
5. de **nieuwe containers starten** met `-p` (port mapping), `--restart unless-stopped`, de `SECRET_KEY` en een volume voor de database
6. controleren met `docker ps` en `curl /health`

Het script kun je zo vaak uitvoeren als je wilt: elke run vervangt de containers door de nieuwste versie.

## 6. End-to-end testing

1. **Containers actief:** `sudo docker ps`, `sudo docker logs flask_app`, `sudo docker container port flask_app`
2. **Intern:** vanaf client-1 `sh test_e2e.sh 10.123.0.254`
3. **Extern:** vanaf LABVM `sh scripts/test_e2e.sh <router-IP> 50505 55555`
4. **Wijzigen → pushen → opnieuw deployen:**
   ```bash
   # in LABVM, in de map devnet van je clone
   sed -i 's/APP_VERSION = "1.0"/APP_VERSION = "1.1"/' flask_app/flask_app.py
   git commit -am "flask_app versie 1.1" && git push
   bash scripts/deploy_from_labvm.sh docker <router-extern-IP>
   curl http://<router-extern-IP>:50505/health    # → "version": "1.1"
   ```
   De nieuwe versie staat ook bovenaan elke pagina ("flask_app versie 1.1").

---

## Vergelijking venv en Docker

| Handeling | Python venv | Docker |
|---|---|---|
| Omgeving maken | `python3 -m venv` | `docker build` |
| Dependencies | `pip install -r requirements.txt` | `RUN pip install` in de Dockerfile |
| Isolatie | enkel Python-pakketten | bestandssysteem, processen, netwerk, dependencies |
| Starten op de achtergrond | `nohup python app.py &` | `docker run -d` |
| Logs | logbestand | `docker logs` |
| Stoppen | `kill PID` | `docker stop` / `docker rm -f` |
| Poort | rechtstreeks op de server | port mapping `-p 5050:5050` |
| Portabiliteit | beperkt | hoog |

## Security-maatregelen

| Laag | Maatregel |
|---|---|
| Router | NAT verbergt het interne netwerk; alleen de nodige poorten worden doorgestuurd. Een optionele ACL staat in `router_config.ios` |
| Server | ufw laat alleen 22, 5050 en 5555 binnen. **Let op:** Docker schrijft eigen iptables-regels, waardoor gepubliceerde poorten ufw omzeilen |
| Docker | containers draaien als `appuser` (niet root); slim base image; healthcheck |
| App | HTTPS voor de login-app; v2-wachtwoorden met een **random salt per gebruiker + PBKDF2-HMAC-SHA256 (200 000 iteraties)**; `hmac.compare_digest`; **geparametriseerde SQL-queries**; HttpOnly-cookies; `SECRET_KEY` en database niet in GitHub |

**Is de code uit de les veilig tegen SQL-injectie?**
De slide bouwt de query met `.format()`: `"... VALUES ('{0}', '{1}')".format(username, password)`. Dat is **niet veilig**: invoer zoals `' OR '1'='1` of `x'); DROP TABLE USER_PLAIN; --` verandert de query. Deze code gebruikt overal placeholders (`?`), waardoor de invoer altijd als data behandeld wordt.

**Waarom een salt en niet enkel SHA-256?** Met gewone SHA-256 krijgen gelijke wachtwoorden dezelfde hash, en die zijn op te zoeken in rainbow tables. Een salt per gebruiker en PBKDF2 met veel iteraties maken dat onmogelijk en brute force traag.

---

## Afsluitende reflectievragen

**1. Wat zijn de verschillen tussen een virtual environment en een container?**
Een venv isoleert enkel de **Python-pakketten**. Het OS, de Python-interpreter (een symlink naar die van de host), systeembibliotheken, het netwerk en het bestandssysteem worden gedeeld met de host.
Een container isoleert een **volledige userspace** via Linux-**namespaces** (pid, net, mnt, uts, ipc, user) en beperkt resources via **cgroups**. Hij heeft een eigen bestandssysteem (image-lagen), een eigen Python-versie en systeembibliotheken, en een eigen IP-adres. Alleen de kernel wordt gedeeld.
Een venv werkt alleen voor Python; een container werkt voor elke toepassing.

**2. Welke voordelen biedt Docker voor een reproduceerbare deployment?**
- Het image bevat alles: OS-laag, interpreter, dependencies en code. Bouw één keer en draai het overal.
- De Dockerfile is infrastructure as code, onder versiebeheer in GitHub.
- Images zijn versieerbaar (tags), immutable en te delen via een registry, en terugrollen is eenvoudig.
- Er zijn geen conflicten tussen apps op dezelfde host.
- `docker run -d`, `--restart`, `docker logs` en `docker stop` geven standaard lifecycle management, zonder `nohup` en PID-files.

**3. Welke software moet op de Linux-server geïnstalleerd zijn?**
- venv: `git`, `python3`, `python3-venv`, `python3-pip`. Flask, requests en cryptography komen in de venv.
- Docker: `git` en de **Docker Engine** (`docker.io`). Python en Flask zitten in het image.
- Voor beide: `openssh-server` voor de deployment vanuit LABVM, en optioneel `ufw` en `curl`.

**4. Hoe verloopt het netwerkverkeer van een externe client tot de Flask-applicatie in een container?**
1. De client stuurt een request naar `http://<router-1 extern IP>:50505`.
2. router-1 (Static PAT) vertaalt het doeladres naar `10.123.0.254:5050` en stuurt het via E0/1 en SW2 naar ubuntu-te.
3. Docker (iptables DNAT, port mapping `-p 5050:5050`) vertaalt het naar het container-IP `172.17.x.x:5050` op de `docker0`-bridge.
4. Via een veth-paar komt het pakket aan in de **net namespace** van de container, waar Flask luistert op `0.0.0.0:5050`.
5. Het antwoord gaat dezelfde weg terug: Docker MASQUERADE en de NAT-terugvertaling op router-1.

**5. Welke deploymentmethode is het meest geschikt om meerdere applicaties op verschillende servers te deployen?**
**Docker (containers)**, met automatisering. Images worden één keer gebouwd en naar een registry gepusht, en elke server doet `docker pull` en `docker run`.
- Op één host: **Docker Compose**.
- Over meerdere servers: een orchestrator zoals **Kubernetes** (of Docker Swarm) voor scheduling, scaling, load balancing en self-healing.
- Daarbij komt een CI/CD-pipeline (GitHub Actions) of Ansible.

Venv-deployments vragen per server dezelfde OS- en Python-versie, en zijn moeilijker te reproduceren.
