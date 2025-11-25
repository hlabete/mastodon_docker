FROM ghcr.io/mastodon/mastodon:v4.4.8

USER root
SHELL ["/bin/sh","-lc"]

ENV NODE_VERSION=20.17.0 \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    NODE_ENV=production \
    CI=1

# Outils système + Node 20
RUN set -e; \
  if command -v apk >/dev/null 2>&1; then \
    apk add --no-cache curl ca-certificates xz build-base python3 pkgconfig git && update-ca-certificates; \
  else \
    apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      curl ca-certificates xz-utils build-essential python3 pkg-config git && \
    rm -rf /var/lib/apt/lists/*; \
  fi; \
  arch="$(uname -m)"; case "$arch" in x86_64) node_arch="x64";; aarch64) node_arch="arm64";; *) echo "Unsupported arch"; exit 1;; esac; \
  curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${node_arch}.tar.xz"; \
  tar -xJf "node-v${NODE_VERSION}-linux-${node_arch}.tar.xz" -C /usr/local --strip-components=1; \
  rm -f "node-v${NODE_VERSION}-linux-${node_arch}.tar.xz"; node -v && npm -v

RUN corepack enable && corepack -v

# Dossiers applis
RUN install -d -m 755 /opt/mastodon && \
    install -d -m 755 /opt/mastodon/public/{assets,packs,system} && \
    install -d -m 755 /opt/mastodon/.yarn/berry /opt/mastodon/.yarn/releases /opt/mastodon/.cache /opt/mastodon/tmp/yarn && \
    chown -R mastodon:mastodon /opt/mastodon

USER mastodon
WORKDIR /opt/mastodon
ENV HOME=/opt/mastodon \
    YARN_CACHE_FOLDER=/opt/mastodon/tmp/yarn \
    YARN_GLOBAL_FOLDER=/opt/mastodon/.yarn/berry

# Désactiver le forçage HTTPS selon l'env
RUN install -d -m 755 config/initializers && \
    printf '%s\n' 'Rails.application.config.force_ssl = (ENV["FORCE_SSL"] == "true")' \
      > config/initializers/99_force_ssl_override.rb

# Déps JS (code app présent dans l'image upstream)
RUN corepack prepare yarn@stable --activate && yarn -v && \
    YARN_ENABLE_IMMUTABLE_INSTALLS=1 yarn install --immutable
