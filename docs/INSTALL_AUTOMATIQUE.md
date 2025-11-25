# Mastodon – Installation automatisée
### Docker • Debian 12 • Déploiement complet sans manipulation manuelle

Ce dépôt contient tout le nécessaire pour déployer une instance **Mastodon** via **Docker** sur un serveur **Debian 12**, même sans connaissance avancée du système.

L’installation est automatisée par un script interactif qui pose uniquement les questions indispensables (domaine, admin…).

---

## 🎯 1. Prérequis

Avant de lancer l'installation, assurez-vous que :

- Votre serveur tourne sous **Debian 12**
- **Docker** et **Docker Compose Plugin** sont installés  
  *(le script vérifie leur présence mais ne les installe pas)*
- Vous êtes connecté en **root**, ou utilisez **sudo**

---

## 📥 2. Récupération du dépôt

Sur votre serveur :

```bash
git clone https://gitlab.example.com/mastodon-docker.git /opt/mastodon
cd /opt/mastodon
```

*(Remplacez l’URL par celle de votre instance GitLab ou GitHub.)*

---

## 🚀 3. Installation automatisée

Le script d'installation est fourni à la racine du dépôt :

```bash
./install-mastodon.sh
```

Il vous guidera pas à pas.

### Étapes exécutées

- ✔ Vérification de Docker
- ✔ Questions simples :
  - Nom de domaine (ex : `social.example.org`)
  - IP d’écoute (ou vide pour `0.0.0.0`)
  - Email du compte admin
  - Nom d’utilisateur admin
  - Mot de passe admin
- ✔ Génération automatique des secrets :
  - `SECRET_KEY_BASE`
  - `OTP_SECRET`
  - Clés de chiffrement **Active Record** (3 variables)
- ✔ Création du fichier `.env` / `.env.production`
- ✔ Initialisation de la base Postgres
- ✔ Précompilation des assets (Vite)
- ✔ Démarrage complet des conteneurs
- ✔ Création du compte administrateur

Aucune manipulation manuelle n’est nécessaire.

---

## 📁 4. Emplacement des fichiers importants

| Type | Chemin |
|------|--------|
| Configuration Mastodon & Docker | `/opt/mastodon` |
| Variables d’environnement | `/opt/mastodon/.env/.env.production` |
| Assets publics (Nginx) | `/opt/mastodon/public/` |
| Données Postgres | `/opt/mastodon/postgres/` |
| Données Redis | `/opt/mastodon/redis/` |

---

## 🔧 5. Commandes utiles (post-installation)

### Voir l’état des services

```bash
docker compose ps
```

### Consulter les logs

```bash
docker logs mastodon-web-1
docker logs mastodon-sidekiq-1
docker logs mastodon-streaming-1
docker logs mastodon-nginx-1
```

### Redémarrer Mastodon

```bash
docker compose restart
```

### Mettre à jour Mastodon

```bash
docker compose pull
docker compose up -d
```

---

## 🔑 6. Accès administrateur

Le script crée automatiquement un compte admin selon vos réponses.

Une fois l’instance démarrée :

```text
http://votre-domaine/
```

Connectez-vous avec l’email et le mot de passe définis pendant l’installation.

---

## 🛠 7. Dépannage rapide

| Problème | Cause probable | Solution |
|----------|----------------|----------|
| 404 sur `/packs/manifest.json` | Assets non générés | `docker compose run --rm web rails assets:precompile` |
| 502 Gateway | Service web non démarré | `docker logs mastodon-web-1` |
| Streaming inactif | Port WebSocket bloqué / variable manquante | Vérifier `STREAMING_API_BASE_URL` |
| Rails force HTTPS | `FORCE_SSL` non appliqué | Vérifier `.env/.env.production` |

---

## 🔍 8. Vérifications après installation

```bash
curl -I http://votre-domaine/
curl -I http://votre-domaine/packs/manifest.json
curl -s http://votre-domaine/api/v1/instance
curl -I http://votre-domaine/api/v1/streaming/health
```

---

## 🧹 9. Suppression complète (attention)

```bash
cd /opt/mastodon
docker compose down
rm -rf /opt/mastodon
```

---

## 📦 10. Ce que fait exactement le script

Pour les curieux, l’installateur :

- génère tous les fichiers `.env`
- crée les secrets Rails
- génère les 3 clés de chiffrement ActiveRecord
- construit l’image Mastodon personnalisée
- initialise la base de données
- compile les assets (Vite)
- démarre tous les services Docker
- crée un compte administrateur complet
