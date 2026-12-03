#!/usr/bin/env bash
# postStartCommand: runs in the background on every container start.
set -euo pipefail

cd "$(dirname "$0")/.."

# The services and the gems do not depend on each other: a failure of one must
# not skip the other.
status=0
.devcontainer/start_services.sh || status=$?

# A remote pod restart keeps the home and workspace volumes (so this marker and
# the Gemfile.lock of the first install), but resets /opt/mise to the image,
# without the gems.
if [[ -f "$HOME/.cache/devcontainer/post_create.done" ]] && ! bundle check > /dev/null 2>&1; then
  .devcontainer/install_gems.sh || status=$?
fi

exit "$status"
