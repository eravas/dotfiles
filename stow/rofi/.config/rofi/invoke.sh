#!/usr/bin/env sh
# Decoupled Rofi "Invoke" launcher wrapper.
# Rofi runs 100% standalone; if shellf is active, triggers the optional
# translucent->opaque magic flash overlay on accept without blocking launch.
exec rofi -show drun -run-command 'sh -c "qs ipc call shellf invokeFlash >/dev/null 2>&1 & exec {cmd}"' "$@"
