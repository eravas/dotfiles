#!/usr/bin/env sh
# The launcher behind SUPER+SPACE: apps and files in one list. Arguments replace the default.
[ $# -eq 0 ] && set -- -show combi
exec rofi "$@"
