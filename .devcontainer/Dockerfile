# syntax=docker/dockerfile:1

# Ubuntu 24.04: maestro-runtime needs glibc >= 2.39.
FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

ARG MISE_VERSION=v2026.7.11
# The repo has no .ruby-version: this is the newest Ruby of the CI matrix
# (.github/workflows/ruby.yml).
ARG RUBY_VERSION=4.0.10
# The default of docker-compose.yml and the version of the CI service.
ARG ES_VERSION=8.19.13

# Maestro builds a new image only when the build block of devcontainer.json
# changes, not when this file changes. Bump the value there.
ARG DEVCONTAINER_REVISION

# Hooks run as vscode with no sudo, so the services are installed here and
# started by .devcontainer/start_services.sh as vscode.
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    build-essential \
    pkg-config \
    libssl-dev \
    # runtime libs of mise's precompiled ruby (psych, fiddle, openssl, bignum)
    libffi8 \
    libgmp10 \
    libssl3t64 \
    libyaml-0-2 \
    zlib1g \
    # headers for the ruby-build fallback: mise compiles ruby from source when
    # its precompiled-release lookup fails (for example a GitHub rate limit)
    libffi-dev \
    libyaml-dev \
    # the delayed_sidekiq specs
    redis-server \
    # start_services.sh runs Elasticsearch with it (see there)
    eatmydata \
  && rm -rf /var/lib/apt/lists/*

# The official tarball has its own JDK. Outside /home/vscode for the same
# reason as Ruby (see below), and owned by vscode, because Elasticsearch does
# not run as root and writes its keystore next to its config.
RUN arch="$(dpkg --print-architecture)" \
  && case "$arch" in \
    amd64) es_arch=x86_64 ;; \
    arm64) es_arch=aarch64 ;; \
    *) echo "No Elasticsearch tarball for $arch" >&2; exit 1 ;; \
  esac \
  && tarball="elasticsearch-${ES_VERSION}-linux-${es_arch}.tar.gz" \
  && cd /tmp \
  && curl -fsSLO "https://artifacts.elastic.co/downloads/elasticsearch/${tarball}" \
  && curl -fsSLO "https://artifacts.elastic.co/downloads/elasticsearch/${tarball}.sha512" \
  && sha512sum -c "${tarball}.sha512" \
  && install -d -o vscode -g vscode /opt/elasticsearch \
  && tar -xzf "$tarball" -C /opt/elasticsearch --strip-components=1 \
  # The machine learning binaries are most of the tarball. start_services.sh
  # turns machine learning off, and the specs do not use it.
  && rm -rf /opt/elasticsearch/modules/x-pack-ml/platform \
  && chown -R vscode:vscode /opt/elasticsearch \
  && rm -f "$tarball" "${tarball}.sha512"

RUN curl -fsSL https://mise.run \
  | MISE_VERSION="${MISE_VERSION}" MISE_INSTALL_PATH=/usr/local/bin/mise sh

# Ruby and the gems live outside /home/vscode: a remote session copies the
# image's home folder into a volume before the pod starts, and with ~56,000
# gem files there the copy took longer than the 420 s start limit. vscode owns
# the folder, so bundle install in the hooks can write to it without sudo.
ENV MISE_DATA_DIR=/opt/mise
RUN install -d -o vscode -g vscode "${MISE_DATA_DIR}"
ENV PATH=/opt/mise/shims:${PATH}

USER vscode

# Settings go to ~/.config/mise/config.toml (not ENV) so they also hold in ssh
# login shells. ruby.compile false: download the precompiled ruby instead of
# compiling it.
RUN mise settings set ruby.compile false \
  && mise use --global ruby@"${RUBY_VERSION}" \
  && rm -rf "$HOME/.cache/mise" \
  # fails the build if the precompiled ruby is broken (for example a missing
  # shared library) or is not RUBY_VERSION
  && [ "$(ruby -e 'print RUBY_VERSION')" = "${RUBY_VERSION}" ] \
  && ruby -ropenssl -ryaml -rzlib -e 'puts OpenSSL::OPENSSL_VERSION'

# Container entrypoints (maestro-runtime) need root. The session user is
# remoteUser=vscode from devcontainer.json.
USER root
