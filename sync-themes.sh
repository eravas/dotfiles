#!/bin/sh
# shellf's presentation/ui/tokens.json is the one place colours are edited. This writes every copy:
# shellf's built-in fallback, the per-scheme theme files in stow/, and the marked parts of foot.ini,
# init.lua and hyprlock.conf. --check compares only.
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
node "$REPO/shellf/scripts/gen-tokens.mjs" "$@"
exec node "$REPO/shellf/scripts/gen-themes.mjs" "$@" "$REPO/stow"
