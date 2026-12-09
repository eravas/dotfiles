#!/usr/bin/env sh
# Rofi "Invoke" launcher. Rofi runs on its own; if shellf is running, accepting an entry
# also fires shellf's one-shot flash overlay (`shellf ipc call shellf invokeFlash`), which
# never blocks or fails the launch.
#   invoke.sh [rofi args]   default: -show combi (apps + files, as SUPER+SPACE always was)
# Rofi substitutes {cmd} and splits it into arguments itself, so the command reaches the
# --run branch below as "$@" with its quoting intact (no nested sh -c string).
if [ "${1:-}" = "--run" ]; then
    shift
    (timeout 1 shellf ipc call shellf invokeFlash >/dev/null 2>&1 &)
    exec "$@"
fi
[ $# -eq 0 ] && set -- -show combi
exec rofi "$@" -run-command "$0 --run {cmd}"
