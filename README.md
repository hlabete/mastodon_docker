# Mastodon Docker Template (HTTP local)

Ce dépôt permet de déployer une instance Mastodon via Docker en quelques commandes.

## Prérequis

- Docker + Docker Compose
- Un nom de domaine local (ex: `mastodocker.local`)

## Installation

```bash
git clone <URL_DU_REPO> mastodon-instance
cd mastodon-instance

cp .env/env.example .env/.env.production
# Éditer .env/.env.production (mots de passe & secrets)

docker compose build web sidekiq
docker compose up -d db redis
docker compose run --rm web bash -lc 'RAILS_ENV=production bin/rails db:setup'
docker compose run --rm web bash -lc 'RAILS_ENV=production bin/rails assets:precompile'
docker compose up -d
