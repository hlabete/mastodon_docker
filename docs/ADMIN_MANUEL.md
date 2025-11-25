# Mastodon – Mise à jour (HTTP-only) & Installation complète (Docker, Debian 12)

## ✅ Mise à jour avec corrections (récap)

- **HTTP-only** (pas de redirection TLS)  
- `FORCE_SSL=false` **+ override** dans le **Dockerfile**  
- **Nginx** sert les statiques (plus de proxy pour `/packs` / `/system`)  
- **Manifest Vite** servi directement depuis `public/packs/.vite/manifest.json` (sans symlink)  
- **Bind-mount** `./public` **partagé** entre `web` et `nginx`  
- **Précompilation** des assets **écrit dans `./public`**  
- **Vérifs de santé** (Web / Streaming / DB / Redis)

---

# Installation complète de Mastodon (Docker, Debian 12, HTTP local)

## 0️⃣ Pré‑requis système

**Configuration minimale :**
- Docker Engine ≥ 24  
- Docker Compose Plugin ≥ 2  
- Nom de domaine local : `mastodocker.local`  
- Ports ouverts : **80 (HTTP)**  
- Ressources minimales : **4 vCPU / 6–8 Go RAM / 20–40 Go disque**

**Installation Docker :**
```bash
apt update && apt install -y ca-certificates curl gnupg
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo   "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg]   https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable"   > /etc/apt/sources.list.d/docker.list
apt update && apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
usermod -aG docker $SUDO_USER 2>/dev/null || true
```

---

## 1️⃣ Arborescence du projet
```bash
mkdir -p /opt/mastodon/{.env,nginx,postgres,redis,system,public}
cd /opt/mastodon
# Résolution locale
echo "192.168.1.119 mastodocker.local" >> /etc/hosts
```

Le dossier **`public/`** sera bind‑mounté dans **web** et **nginx** pour servir les assets.

---

## 2️⃣ Variables d’environnement et secrets

### 2.1 Mot de passe Postgres
```bash
openssl rand -hex 32
export DB_PASSWORD='<valeur_affichée>'
docker compose config | grep -E 'POSTGRES_PASSWORD|DB_PASS'
```

### 2.2 `.env/.env.production` (HTTP local, sans OpenSearch)

**Crée `/opt/mastodon/.env/.env.production` :**
```dotenv
# Domaine/host local (HTTP-only)
LOCAL_DOMAIN=mastodocker.local
WEB_DOMAIN=mastodocker.local
LOCAL_HTTPS=false
FORCE_SSL=false
SINGLE_USER_MODE=false

# Base de données
DB_HOST=db
DB_USER=mastodon
DB_NAME=mastodon
DB_PASS=<ton mot de passe>
DB_PORT=5432

# Redis
REDIS_HOST=redis
REDIS_PORT=6379
ES_ENABLED=false

# Secrets (générés plus bas)
SECRET_KEY_BASE=
OTP_SECRET=

# SMTP (exemple)
SMTP_SERVER=smtp.example.org
SMTP_PORT=25
SMTP_FROM_ADDRESS="Mastodon <noreply@mastodocker.local>"
SMTP_TLS=false

# Divers
RAILS_ENV=production
NODE_ENV=production
RAILS_LOG_LEVEL=info
TRUSTED_PROXY_IP=172.17.0.0/16,192.168.0.0/16,172.16.0.0/12,10.0.0.0/8
STREAMING_API_BASE_URL=ws://mastodocker.local
```

### 2.3 Secrets Rails + chiffrement
```bash
# SECRET_KEY_BASE
docker compose run --rm web bash -lc 'RAILS_ENV=production bin/rails secret'
# → colle la valeur dans SECRET_KEY_BASE, puis génère:
docker compose run --rm web bash -lc 'RAILS_ENV=production bin/rails secret'
# → colle la valeur dans OTP_SECRET

# (Optionnel) Clés chiffrement Active Record
docker compose run --rm web bin/rails db:encryption:init
# → ajoute les 3 variables retournées dans .env/.env.production
```

---

## 3️⃣ Dockerfile personnalisé (HTTP-only, override force_ssl)

**Crée `/opt/mastodon/Dockerfile` :**
```dockerfile
FROM ghcr.io/mastodon/mastodon:v4.4.8

USER root
SHELL ["/bin/sh", "-lc"]

# --- paramètres Node ---
ENV NODE_VERSION=20.17.0     COREPACK_ENABLE_DOWNLOAD_PROMPT=0     NODE_ENV=production     CI=1

# --- outils système + Node 20 (tarball officiel) ---
RUN set -e;   if command -v apk >/dev/null 2>&1; then     apk add --no-cache curl ca-certificates xz build-base python3 pkgconfig git &&     update-ca-certificates;   elif command -v apt-get >/dev/null 2>&1; then     apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends       curl ca-certificates xz-utils build-essential python3 pkg-config git &&     rm -rf /var/lib/apt/lists/*;   else     echo "Unsupported base image"; exit 1;   fi;   arch="$(uname -m)";   case "$arch" in     x86_64) node_arch="x64" ;;     aarch64) node_arch="arm64" ;;     *) echo "Unsupported arch: $arch"; exit 1 ;;   esac;   curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${node_arch}.tar.xz";   tar -xJf "node-v${NODE_VERSION}-linux-${node_arch}.tar.xz" -C /usr/local --strip-components=1;   rm -f "node-v${NODE_VERSION}-linux-${node_arch}.tar.xz";   node -v && npm -v

# --- corepack / yarn ---
RUN corepack enable && corepack -v

# --- préparer répertoires & ownership ---
RUN set -e;   install -d -m 755 /opt/mastodon;   install -d -m 755 /opt/mastodon/public/assets /opt/mastodon/public/packs /opt/mastodon/public/system;   install -d -m 755 /opt/mastodon/.yarn/berry /opt/mastodon/.yarn/releases /opt/mastodon/.cache /opt/mastodon/tmp/yarn;   chown -R mastodon:mastodon /opt/mastodon

# --- user app ---
USER mastodon
WORKDIR /opt/mastodon
ENV HOME=/opt/mastodon     YARN_CACHE_FOLDER=/opt/mastodon/tmp/yarn     YARN_GLOBAL_FOLDER=/opt/mastodon/.yarn/berry

# 👉 override force_ssl via env (FORCE_SSL=true/false)
RUN install -d -m 755 config/initializers &&     printf '%s
' 'Rails.application.config.force_ssl = (ENV["FORCE_SSL"] == "true")'       > config/initializers/99_force_ssl_override.rb

# --- deps JS (code app déjà présent dans l'image upstream) ---
RUN set -e;   corepack prepare yarn@stable --activate;   yarn -v;   YARN_ENABLE_IMMUTABLE_INSTALLS=1 yarn install --immutable

# NOTE: pas de assets:precompile ici — on l’exécute au run pour écrire dans le bind-mount ./public
```

---

## 4️⃣ `docker-compose.yml` (HTTP-only, statiques via Nginx, `public` partagé)

**Crée `/opt/mastodon/docker-compose.yml` :**
```yaml
version: "3"

services:
  db:
    image: postgres:15-alpine
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "pg_isready", "-U", "mastodon"]
      interval: 10s
      timeout: 5s
      retries: 5
    environment:
      POSTGRES_USER: mastodon
      POSTGRES_PASSWORD: ${DB_PASSWORD}
      POSTGRES_DB: mastodon
    volumes:
      - ./postgres:/var/lib/postgresql/data

  redis:
    image: redis:7-alpine
    command: redis-server --save "" --appendonly no
    restart: unless-stopped
    volumes:
      - ./redis:/data

  web:
    build:
      context: .
    image: mastodon-web-custom:4.4.8
    depends_on: [db, redis]
    env_file: [.env/.env.production]
    environment:
      FORCE_SSL: "false"   # ceinture & bretelles
    command: ["bash", "-lc", "bundle exec puma -C config/puma.rb"]
    restart: unless-stopped
    volumes:
      - ./public:/opt/mastodon/public
      - mastodon-system:/opt/mastodon/public/system
    expose: ["3000"]

  streaming:
    image: mastodon-web-custom:4.4.8
    depends_on: [db, redis]
    env_file: [.env/.env.production]
    environment:
      FORCE_SSL: "false"
    command: ["bash", "-lc", "node ./streaming/index.js"]
    restart: unless-stopped
    expose: ["4000"]

  sidekiq:
    image: mastodon-web-custom:4.4.8
    depends_on: [db, redis]
    env_file: [.env/.env.production]
    environment:
      FORCE_SSL: "false"
    command: ["bash", "-lc", "bundle exec sidekiq -C config/sidekiq.yml || bundle exec sidekiq"]
    restart: unless-stopped
    volumes:
      - mastodon-system:/opt/mastodon/public/system

  nginx:
    image: nginx:alpine
    depends_on: [web, streaming]
    restart: unless-stopped
    ports:
      - "192.168.1.119:80:80"
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro
      - ./public:/opt/mastodon/public:ro

volumes:
  mastodon-system:
```

> **Différence clé vs doc précédente :** `./public` est monté dans **web** et **nginx** (sinon 403/404), et **pas de proxy** des statiques.

---

## 5️⃣ Nginx (HTTP, statiques, manifest Vite)

**Crée `/opt/mastodon/nginx/nginx.conf` :**
```nginx
events {}
http {
  sendfile on;
  server_tokens off;

  include /etc/nginx/mime.types;
  default_type application/octet-stream;

  map $http_upgrade $connection_upgrade { default upgrade; '' close; }

  # (Optionnel mais propre)
  upstream mastodon_web       { server web:3000; }
  upstream mastodon_streaming { server streaming:4000; }

  server {
    listen 80;
    server_name mastodocker.local _;
    root /opt/mastodon/public;

    client_max_body_size 80m;
    keepalive_timeout 70;

    # --- statiques servis en direct ---
    location /packs/     { try_files $uri =404; }
    location /assets/    { try_files $uri =404; }
    location /system/    { try_files $uri =404; }
    location /robots.txt { try_files $uri =404; }

    # manifest Vite (évite le blocage des dotfiles)
    location = /packs/manifest.json {
      default_type application/json;
      try_files /packs/.vite/manifest.json =404;
    }

    # --- streaming (SSE / WebSocket) ---
    location /api/v1/streaming {
      proxy_pass http://mastodon_streaming;
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header X-Forwarded-Proto http;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header Upgrade $http_upgrade;
      proxy_set_header Connection $connection_upgrade;
      proxy_buffering off;
    }

    # --- appli Rails ---
    location / { try_files $uri @proxy; }
    location @proxy {
      proxy_pass http://mastodon_web;
      proxy_set_header Host $host;
      proxy_set_header X-Forwarded-Proto http;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Host $host;
    }
  }
}
```

**À supprimer (ancien bloc) :**
```nginx
location ~ ^/(system|packs|assets)/ { proxy_pass http://web:3000; ... }
```
> Servez directement depuis `root /opt/mastodon/public`.

---

## 6️⃣ Build & initialisation
```bash
# Droits pour écrire les assets dans ./public
chown -R 991:991 ./public   # (UID/GID user 'mastodon' dans le conteneur)

# Build image
docker compose build web

# Lancer DB/Redis
docker compose up -d db redis

# Init DB (première fois)
docker compose run --rm web bash -lc 'RAILS_ENV=production bin/rails db:setup'

# Précompiler les assets (écrit dans ./public/packs/.vite)
docker compose run --rm web bash -lc '
  export HOME=/opt/mastodon
  corepack prepare yarn@stable --activate
  YARN_ENABLE_IMMUTABLE_INSTALLS=1 yarn install --immutable
  RAILS_ENV=production bin/rails assets:precompile
'
```

**Sortie attendue :** `Build with Vite complete: /opt/mastodon/public/packs`

---

## 7️⃣ Démarrage & vérifications
```bash
docker compose up -d
docker compose ps
```

**Tests HTTP (Nginx → Web)**
```bash
curl -I  http://mastodocker.local/                      # 200/302 (mais pas 301→https)
curl -sS http://mastodocker.local/api/v1/instance | head
curl -I  http://mastodocker.local/packs/manifest.json   # 200
curl -I  http://mastodocker.local/api/v1/streaming/health  # 200
```

**Santé interne**
```bash
# Web
docker exec -it mastodon-web-1 bash -lc 'curl -sf http://localhost:3000/health && echo WEB OK'

# DB (active après requête)
docker exec -it mastodon-web-1 bash -lc 'bin/rails runner "ActiveRecord::Base.connection.execute(%{SELECT 1}); puts ActiveRecord::Base.connection.active?"'

# Redis (utilise la conf Sidekiq -> redis:6379)
docker exec -it mastodon-web-1 bash -lc 'bin/rails runner "Sidekiq.redis { |c| puts c.ping }"'

# File de jobs
docker exec -it mastodon-web-1 bash -lc 'bin/rails runner "puts Sidekiq::Stats.new.enqueued"'
```

---

## 8️⃣ Création d’un compte admin (option)
```bash
docker exec -it mastodon-web-1 bash -lc "bin/tootctl accounts create admin --email admin@mastodocker.local --confirmed --role Owner"
```

---

## 9️⃣ Dépannage express

| Problème | Cause | Correctif |
|---|---|---|
| 301 → https | Rails force SSL | `FORCE_SSL=false` + initializer dans Dockerfile ; rebuild & recreate web/streaming/sidekiq |
| 403/404 `/packs/manifest.json` | Assets non générés / `./public` non monté / bloc Nginx manquant | Refaire `assets:precompile` ; vérifier les volumes ; ajouter le bloc `location = /packs/manifest.json` |
| 502 depuis Nginx | Web KO | `docker logs mastodon-web-1` ; `curl http://localhost:3000/health` |
| ActiveRecord … active? = false | Aucune requête faite | Faire `SELECT 1` (voir commande) |
| Redis.current → 127.0.0.1 | API dépréciée | `Sidekiq.redis { … }.ping` ou `Redis.new(url: "redis://redis:6379/0").ping` |
| Streaming conteneur “muet” | Pas de wget/curl dedans | Test via Nginx `/api/v1/streaming/health` |

---

## 🔟 Post‑boot check (bloc prêt à coller)
```bash
curl -I  http://mastodocker.local/
curl -sS http://mastodocker.local/api/v1/instance | jq '.uri,.version'
curl -I  http://mastodocker.local/packs/manifest.json
curl -I  http://mastodocker.local/api/v1/streaming/health

docker compose ps
docker logs --tail=80 mastodon-nginx-1   | egrep -i 'error|warn|crit' || echo "Nginx OK"
docker logs --tail=80 mastodon-web-1     | egrep -i 'error|fatal|exception' || echo "Web OK"
docker logs --tail=80 mastodon-sidekiq-1 | egrep -i 'error|fatal|exception|retrying' || echo "Sidekiq OK"
```

---

## ➕ Création de l’admin (sans validations d’email)
```bash
docker exec -it mastodon-web-1 bash -lc '
RAILS_ENV=production bin/rails runner "
email    = "admin@mastodocker.local"
username = "admin"
password = "root123"

# Nettoyage d éventuels résidus incomplets
User.where(email: email, account_id: nil).delete_all

# 1) Créer/obtenir le compte local
a = Account.find_or_initialize_by(username: username, domain: nil)
a.save!(validate: false) unless a.persisted()

# 2) Créer/obtenir l utilisateur en le rattachant au compte
u = User.find_or_initialize_by(email: email)
u.account = a
u.agreement = true
u.confirmed_at ||= Time.now
u.password = password
u.password_confirmation = password
u.save!(validate: false)

# 3) S assurer du lien inverse si la colonne existe
if a.respond_to?(:user_id) && a.user_id != u.id
  a.update_columns(user_id: u.id)
end

# 4) Donner les droits Owner / admin selon la version
if defined?(UserRole)
  if (owner = UserRole.find_by(name: "Owner") || UserRole.first)
    u.update!(role: owner)
  end
elsif u.respond_to?(:admin=)
  u.update!(admin: true)
end

role =
  if u.respond_to?(:role) && u.role
    u.role.name
  elsif u.respond_to?(:admin?) && u.admin?
    "admin"
  else
    "user"
  end

puts({user_id: u.id, email: u.email, account_id: a.id, username: a.username, role: role}.inspect)
"
'
```

## ➕ Vérification
```bash
docker exec -it mastodon-web-1 bash -lc 'RAILS_ENV=production bin/rails runner "
a = Account.find_by(username: "admin", domain: nil)
role =
  if a&.user&.respond_to?(:role) && a.user.role
    a.user.role.name
  elsif a&.user&.respond_to?(:admin?) && a.user.admin?
    "admin"
  else
    "user"
  end
puts [a&.username, a&.user&.email, role].inspect
"'
