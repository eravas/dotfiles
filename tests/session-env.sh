#!/bin/sh
# Both compositors' session configs pass the whole session environment into the systemd user
# manager and D-Bus activation (Stage 10e), with real values (nothing hard-coded).
#   tests/session-env.sh     Exit 0 = pass, 1 = a check failed.
# Hyprland: the names on its dbus-update-activation-environment --systemd line(s).
# MangoWC: what mango imports itself (the "# mango imports itself:" line, read from its
# source) plus its exec_once import lines.
set -u
cd "$(dirname "$0")/.." || exit 2
NEED="WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP"
HYPR=stow/hypr/.config/hypr/hyprland.lua
MANGO=stow/mango/.config/mango/config.conf
fail=0; n=0
ok()  { n=$((n + 1)); printf 'ok   %s\n' "$1"; }
bad() { n=$((n + 1)); fail=1; printf 'FAIL %s\n' "$1"; }
words() { tr -c 'A-Z_\n' ' ' | tr ' ' '\n' | grep -E '^[A-Z][A-Z_]+$'; }
covers() {   # $1 what, $2 text holding the names; every name in NEED among them
    have=$(printf '%s\n' "$2" | words | sort -u); miss=""
    for v in $NEED; do printf '%s\n' "$have" | grep -qx "$v" || miss="$miss $v"; done
    if [ -z "$miss" ]; then ok "$1 passes all of: $NEED"; else bad "$1 is missing:$miss"; fi
}
covers "hyprland.lua" "$(grep -E 'dbus-update-activation-environment --systemd' "$HYPR" | grep -v '^\s*--')"
covers "mango config.conf (its own list + exec_once)" "$(sed -n 's/^# mango imports itself://p' "$MANGO"
    grep -E '^exec(_once)?=.*(dbus-update-activation-environment --systemd|systemctl --user import-environment)' "$MANGO")"
hits=$(grep -rnE 'XDG_SESSION_TYPE[=,] *wayland|XDG_SESSION_TYPE=' stow packages system | grep -vE ':\s*(#|--)' )
if [ -z "$hits" ]; then ok "XDG_SESSION_TYPE is never hard-coded (stow/, packages/, system/: no env=, Environment=, environment.d)"
else bad "XDG_SESSION_TYPE hard-coded: $hits"; fi
# Stage 10e: the configs call `shellf <subcommand>` on PATH (the package's or the dev shim),
# never a path inside a tree.
hits=$(grep -rnE '/usr/share/shellf|shellf-live|qs ipc' stow | grep -vE ':\s*(#|--)' )
if [ -z "$hits" ]; then ok "the session configs call only \`shellf <subcommand>\`"; else bad "a session config names a path in the tree or qs directly: $hits"; fi

# Externalized MangoWM session wiring: Qt6 platform theme, PATH, startup guards, unit conflicts,
# and session shellf JSON validity.
ENVD=stow/environment/.config/environment.d/10-shellf.conf
if grep -qx 'QT_QPA_PLATFORMTHEME=qt6ct' "$ENVD" &&
   grep -qx 'PATH=\$HOME/\.local/bin:\$PATH' "$ENVD" &&
   grep -qx 'env=QT_QPA_PLATFORMTHEME,qt6ct' "$MANGO" &&
   grep -v '^\s*--' "$HYPR" | grep -qE 'hl\.env\("QT_QPA_PLATFORMTHEME",\s*"qt6ct"\)' &&
   grep -v '^\s*--' "$HYPR" | grep -q '\.local/bin'; then
    ok "QT_QPA_PLATFORMTHEME=qt6ct and ~/.local/bin PATH exported across environment.d and compositors"
else
    bad "missing QT_QPA_PLATFORMTHEME=qt6ct or ~/.local/bin PATH in environment.d / compositor configs"
fi

unit_has() {   # $1: file, $2: section ([Unit] etc.), $3: exact line
    awk -v sec="$2" -v want="$3" '
        /^[[:space:]]*\[/ { in_sec = ($0 == sec); next }
        in_sec && $0 == want { found = 1; exit }
        END { exit !found }
    ' "$1"
}

if unit_has shellf/dist/arch/shellf.service '[Unit]' 'ConditionEnvironment=WAYLAND_DISPLAY' &&
   unit_has shellf/dist/shellf.service '[Unit]' 'ConditionEnvironment=WAYLAND_DISPLAY' &&
   unit_has stow/swayidle/.config/systemd/user/swayidle.service '[Unit]' 'ConditionEnvironment=WAYLAND_DISPLAY' &&
   unit_has stow/cliphist/.config/systemd/user/cliphist.service '[Unit]' 'ConditionEnvironment=WAYLAND_DISPLAY' &&
   unit_has stow/waybar/.config/systemd/user/waybar.service '[Unit]' 'ConditionEnvironment=WAYLAND_DISPLAY'; then
    ok "ConditionEnvironment=WAYLAND_DISPLAY present under [Unit] in shellf, swayidle, cliphist, and waybar units"
else
    bad "ConditionEnvironment=WAYLAND_DISPLAY missing under [Unit] in a shellf, swayidle, cliphist, or waybar unit"
fi

if unit_has shellf/dist/arch/shellf.service '[Unit]' 'OnFailure=waybar.service' &&
   unit_has shellf/dist/arch/shellf.service '[Unit]' 'Conflicts=waybar.service' &&
   unit_has shellf/dist/shellf.service '[Unit]' 'OnFailure=waybar.service' &&
   unit_has shellf/dist/shellf.service '[Unit]' 'Conflicts=waybar.service' &&
   unit_has stow/waybar/.config/systemd/user/waybar.service '[Unit]' 'Conflicts=shellf.service' &&
   ! grep -qE '^\s*\[Install\]\s*$' stow/waybar/.config/systemd/user/waybar.service &&
   ! grep -q 'waybar\.service' system/user-units.txt; then
    ok "waybar failover wired via [Unit] OnFailure=/Conflicts= and waybar.service is never enabled at login"
else
    bad "waybar failover wiring or login-disabled check failed"
fi

if unit_has stow/lxqt-policykit/.config/systemd/user/lxqt-policykit.service '[Unit]' 'Conflicts=hyprpolkitagent.service' &&
   ! grep -qx 'hyprpolkitagent.service' system/user-units.txt; then
    ok "lxqt-policykit conflicts with hyprpolkitagent.service under [Unit] and hyprpolkitagent is not in user-units.txt"
else
    bad "polkit unit conflict or user-units.txt check failed"
fi

if grep -v '^\s*--' "$HYPR" | grep -q 'systemctl --user unset-environment MANGO_INSTANCE_SIGNATURE' &&
   grep -qE '^exec_once=systemctl --user unset-environment HYPRLAND_INSTANCE_SIGNATURE$' "$MANGO"; then
    ok "compositor startups unset opposite instance signatures in systemd --user"
else
    bad "missing opposite-compositor signature unset-environment in hyprland.lua or mango/config.conf"
fi

if node --input-type=module -e '
import { readFileSync, existsSync } from "node:fs";
import { parseConfig } from "./shellf/config/parse.mjs";
const r = parseConfig(readFileSync("stow/shellf/.config/shellf/config.json", "utf8"));
if (!r.ok || r.errors.length || r.config.notifications.enabled !== true || r.config.storage.enabled !== false || r.config.polkit.enabled !== false) process.exit(1);
if (existsSync("stow/swaync")) process.exit(1);
const units = readFileSync("system/user-units.txt", "utf8");
if (/(swaync|mako)\.service/.test(units)) process.exit(1);
const parseIni = (txt) => {
  const m = new Map();
  for (const raw of txt.split("\n")) {
    const line = raw.trim();
    if (!line || line.startsWith("#") || line.startsWith("[")) continue;
    const eq = line.indexOf("=");
    if (eq > 0) m.set(line.slice(0, eq).trim(), line.slice(eq + 1).trim());
  }
  return m;
};
const portals = parseIni(readFileSync("stow/xdg-desktop-portal/.config/xdg-desktop-portal/portals.conf", "utf8"));
const hyprPortals = parseIni(readFileSync("stow/xdg-desktop-portal/.config/xdg-desktop-portal/hyprland-portals.conf", "utf8"));
const onlySettingsGtk = (m) => {
  for (const [k, v] of m.entries()) {
    if (k !== "org.freedesktop.impl.portal.Settings" && /\bgtk\b/.test(v)) return false;
  }
  return m.get("org.freedesktop.impl.portal.FileChooser") === "lxqt"
    && m.get("org.freedesktop.impl.portal.Access") === "lxqt"
    && m.get("org.freedesktop.impl.portal.Settings") === "gtk";
};
if (portals.get("default") !== "wlr" || !onlySettingsGtk(portals)) process.exit(1);
if (hyprPortals.get("default") !== "hyprland;wlr" || !onlySettingsGtk(hyprPortals)) process.exit(1);
'; then
    ok "session config (native notifications, storage/polkit off), no swaync/mako unit, and lxqt+wlr+Settings=gtk portals.conf are valid"
else
    bad "session config, user-units.txt, or portals.conf failed validation"
fi

if ! grep -vE '^\s*#' "$MANGO" | grep -qE 'swaync-client|satty|fuzzel' &&
   ! grep -vE '^\s*#' stow/mango/.config/mango/power-menu.sh | grep -qE 'fuzzel' &&
   ! grep -vE '^\s*--' "$HYPR" | grep -qE 'swaync-client|satty|fuzzel' &&
   [ ! -e stow/fuzzel ]; then
    ok "mango, power-menu.sh, and hyprland.lua do not invoke swaync-client, satty, or fuzzel"
else
    bad "mango, power-menu.sh, or hyprland.lua still references swaync-client, satty, or fuzzel"
fi

if [ -f stow/rofi/.config/rofi/config.rasi ] && [ -f stow/rofi/.config/rofi/theme.rasi ] &&
   { ! command -v rofi >/dev/null 2>&1 || {
       rofi -config stow/rofi/.config/rofi/config.rasi -dump-config >/dev/null 2>&1 &&
       rofi_out=$(rofi -no-config -theme stow/rofi/.config/rofi/theme.rasi -dump-theme 2>&1) &&
       ! printf '%s\n' "$rofi_out" | grep -qE 'WARNING|Error|Failed';
   }; }; then
    ok "rofi config.rasi and theme.rasi present and parse cleanly"
else
    bad "rofi config.rasi or theme.rasi missing or failed validation"
fi

if grep -q '^greetd | systemctl is-enabled --quiet greetd\.service' system/system.md &&
   ! grep -q '^ly |' system/system.md &&
   grep -q 'command = "cage -s -- qs -p /usr/share/shellf/greeter\.qml"' system/system.md &&
   grep -q '\-m last' system/system.md &&
   grep -q 'video=eDP-1:d' system/system.md &&
   grep -q 'Ctrl+Alt+F3' system/system.md; then
    ok "system/system.md configures greetd + cage greeter, rescue TTY, display flags, and test checklist"
else
    bad "system/system.md missing greetd/cage configuration or test checklist"
fi

# install.sh's dry runs change nothing, so they are run for real: every mode reaches its summary, and
# nothing in it is a name that doesn't exist (bash -n can't tell).
for mode in "" --remove --dev "--dev --remove"; do
    # shellcheck disable=SC2086  # one or two options, split on purpose
    out=$(timeout 60 ./install.sh $mode 2>&1 </dev/null); rc=$?
    if [ $rc = 0 ] && printf '%s\n' "$out" | grep -q '^== summary' && ! printf '%s\n' "$out" | grep -qE 'command not found|install\.sh: line [0-9]+:'; then
        ok "install.sh $mode (dry run) runs to its end"
    else
        bad "install.sh $mode (dry run): exit $rc: $(printf '%s\n' "$out" | grep -E 'install\.sh: line|^error' | head -n 2)"
    fi
done

printf '%s checks, %s\n' "$n" "$([ $fail = 0 ] && echo pass || echo FAIL)"
exit $fail
