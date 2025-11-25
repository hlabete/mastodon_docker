Mastodon – Installation automatisée (Docker, Debian 12)

Ce dépôt contient tout le nécessaire pour déployer une instance Mastodon via Docker sur un serveur Debian 12, sans connaissance avancée du système.

L’installation est automatisée par un script interactif, qui pose uniquement les questions indispensables (domaine, compte admin…).

🎯 Prérequis

Avant de lancer l'installation, assurez-vous que :

Votre serveur tourne sous Debian 12

Docker et docker compose (plugin) sont installés

Le script vérifie leur présence, mais ne les installe pas automatiquement

Vous êtes connecté en root, ou utilisez sudo

📥 Récupération du dépôt

Sur votre serveur :

git clone https://gitlab.example.com/<votre-projet>/mastodon-docker.git /opt/mastodon

cd /opt/mastodon


(Remplacez l’URL par celle de votre instance GitLab.)

🚀 Installation automatisée

Le script d'installation est fourni à la racine du dépôt :

./install-mastodon.sh


Il vous guidera pas à pas.

Les étapes sont les suivantes :

Vérification de Docker

Questions simples :

Nom de domaine (ex. social.example.org)

IP d’écoute du serveur web (ou vide pour 0.0.0.0)

Email du compte admin

Nom d’utilisateur admin

Mot de passe admin

Création du fichier .env/.env.production depuis le template fourni

Génération automatique :

SECRET\_KEY\_BASE

OTP\_SECRET

Clés de chiffrement Active Record (3 variables)

Initialisation de la base de données

Précompilation des assets (Vite)

Démarrage complet des conteneurs

Création du compte administrateur

Aucune manipulation manuelle n’est nécessaire.

📁 Emplacement des fichiers importants

Configuration Mastodon & Docker : /opt/mastodon

Variables d’environnement : /opt/mastodon/.env/.env.production

Assets publics (servis via Nginx) : /opt/mastodon/public/

Données Postgres : /opt/mastodon/postgres/

Données Redis : /opt/mastodon/redis/

🔧 Commandes utiles (après installation)

Voir l’état des services

docker compose ps

Consulter les logs

docker logs mastodon-web-1

docker logs mastodon-sidekiq-1

docker logs mastodon-streaming-1

docker logs mastodon-nginx-1

Redémarrer Mastodon

docker compose restart

Mettre à jour l’image et relancer

docker compose pull

docker compose up -d

🔑 Accès administrateur

L’installation crée automatiquement un compte admin selon les informations fournies lors du script.

Une fois le serveur démarré, rendez-vous sur :

http://<votre-domaine>/


Connectez-vous avec l’email et le mot de passe définis.

🛠 Dépannage rapide

Problème	Cause probable	Solution

404 sur /packs/manifest.json	Assets non générés	Relancer la précompilation : docker compose run --rm web rails assets:precompile

502 Gateway	Le service web n’a pas démarré	docker logs mastodon-web-1 pour voir l’erreur

Streaming inactif	Port WebSocket bloqué ou config env manquante	Vérifier STREAMING\_API\_BASE\_URL

Rails force HTTPS	FORCE\_SSL non appliqué	Vérifier .env/.env.production

🔍 Vérifications après installation

Vous pouvez vérifier le bon fonctionnement :

curl -I http://<votre-domaine>/

curl -I http://<votre-domaine>/packs/manifest.json

curl -s http://<votre-domaine>/api/v1/instance

curl -I http://<votre-domaine>/api/v1/streaming/health

🧹 Supprimer l’installation (attention)

cd /opt/mastodon

docker compose down

rm -rf /opt/mastodon

📦 Ce que fait exactement le script

Pour les plus curieux :

génère tous les fichiers .env

crée les secrets Rails

génère les 3 clés de chiffrement ActiveRecord

build l’image Mastodon personnalisée

initialise la base de données

compile les assets (Vite)

démarre tous les services Docker

crée un compte administrateur complet
