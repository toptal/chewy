#!/usr/bin/env bash
# postCreateCommand: runs once per container, before the agent starts.
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ -n "${SKIP_INSTALL:-}" ]]; then
  echo "SKIP_INSTALL is set: no bundle install." \
    "Run 'SKIP_INSTALL= .devcontainer/post_create.sh' when ready."
  exit 0
fi

.devcontainer/install_gems.sh

# post_start.sh installs the gems again after a remote pod restart only when
# this file exists, so that it does not race the first install above. Written
# right after that install, so that a later failure here does not turn the
# reinstall off.
mkdir -p "$HOME/.cache/devcontainer"
touch "$HOME/.cache/devcontainer/post_create.done"

.devcontainer/start_services.sh
