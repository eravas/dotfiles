#!/bin/sh
# Regenerate external app theme files in stow/ from shellf's tokens.json.
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
exec node "$REPO/shellf/scripts/gen-themes.mjs" "$@" "$REPO/stow"
