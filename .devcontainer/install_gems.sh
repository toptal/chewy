#!/usr/bin/env bash
# Installs the gems of the Gemfile. The repo tracks no Gemfile.lock, so the
# image has no gems from a lockfile and bundle resolves them here.
# post_create.sh calls it on a new container, and post_start.sh after a
# remote pod restart, which resets /opt/mise to the image.
set -euo pipefail

cd "$(dirname "$0")/.."

# post_create.sh and post_start.sh can both get here on the same start.
exec 9> /tmp/install_gems.lock
flock 9

bundle check > /dev/null 2>&1 || bundle install
