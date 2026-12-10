#!/usr/bin/env sh
# Rofi "Invoke" launcher. Rofi runs on its own; if shellf is running, accepting an entry
# also fires shellf's one-shot flash overlay (`shellf ipc call shellf invokeFlashAt`), which
# never blocks or fails the launch.
#   invoke.sh [rofi args]   default: -show combi (apps + files, as SUPER+SPACE always was)
# Rofi launches the entry itself and runs the --flash branch below through its
# on-entry-accepted hook. (-run-command can't carry it: rofi 2.1 starts desktop entries
# through GIO and never calls it for them.)
#
# The flash covers Rofi's box as it was at that moment. Rofi draws in a full-screen surface and
# is only as tall as its matches, so nothing outside knows the box; its debug log names it on
# every redraw. That log also has what is typed, so it goes through a FIFO to awk, which keeps
# only the last box ("x y w h surface-w surface-h") and drops the rest: no log reaches a file.
# The corner radius is the theme's (window { border-radius }, in px).

# Where the box is kept while Rofi runs; empty if it can't be.
box_dir() { mktemp -d "${XDG_RUNTIME_DIR:?}/shellf-invoke.XXXXXX" 2>/dev/null; }

flash() {
    box=$(cat "${1:-/nonexistent}/box" 2>/dev/null) || box=""
    if [ -n "$box" ]; then
        radius=$(rofi -dump-theme 2>/dev/null | awk '
            /^window[ \t]*\{/ { w = 1 } /^\}/ { w = 0 }
            w && /border-radius:/ { if (match($0, /[0-9]+px/)) print substr($0, RSTART, RLENGTH - 2); exit }')
        # shellcheck disable=SC2086  # six numbers, split on purpose
        set -- $box
        timeout 1 shellf ipc call shellf invokeFlashAt "$1 $2 $3 $4 ${radius:-0} $5 $6" 2>/dev/null | grep -qx ok && return
    fi
    timeout 1 shellf ipc call shellf invokeFlash
}

if [ "${1:-}" = "--flash" ]; then
    unset G_MESSAGES_DEBUG
    flash "$2" >/dev/null 2>&1
    exit 0
fi

[ $# -eq 0 ] && set -- -show combi
dir=$(box_dir) && mkfifo "$dir/log" 2>/dev/null || dir=""
if [ -z "$dir" ]; then
    exec rofi "$@" -on-entry-accepted "$0 --flash -"
fi
# Ends when Rofi does (end of file), then leaves the box a moment for flash() to read.
(
    awk -v out="$dir/box" '
        match($0, /surface=[0-9]+x[0-9]+ menu=[0-9]+x[0-9]+ pos=\([0-9]+,[0-9]+\)/) {
            split(substr($0, RSTART, RLENGTH), n, /[^0-9]+/)
            line = n[6] " " n[7] " " n[4] " " n[5] " " n[2] " " n[3]
            if (line != last) { print line > out; close(out); last = line }
        }' < "$dir/log"
    sleep 2
    rm -rf -- "${dir:?}"
) >/dev/null 2>&1 &
G_MESSAGES_DEBUG=View exec rofi "$@" -log "$dir/log" -on-entry-accepted "$0 --flash $dir"
