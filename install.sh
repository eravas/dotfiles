#!/bin/bash
# One install for the whole desktop: packages, shellf, session configs, services.
#   ./install.sh [--with-aur]           dry run: print every action, change nothing
#   ./install.sh --apply [--with-aur]   install
#   ./install.sh --remove [--apply]     the reverse (dry run unless --apply)
#   ./install.sh --dev [--apply]        development machine: the configs plus a ~/.local/bin/shellf
#                                       shim for the live worktree; no packages, AUR or system steps
#   ./install.sh --dev --remove [--apply]   its reverse (never removes packages)
# Safe to run twice in either direction. README.md explains each layer.
#
# Install: 1 Arch, base-devel, git; 2 AUR packages (only with --with-aur, else the list is
# printed); 3 build shellf and shellf-session from the committed HEAD and install them with
# pacman (shellf from the shellf/ submodule, shellf-session from packages/); 4 link stow/*
# into $HOME with stow (a file in the way is moved to <name>.pre-shellf-<date>);
# 5 system/system.md's root commands, each after a prompt;
# 6 enable the session's user units (from the next login).
# Every change is recorded in $XDG_STATE_HOME/shellf-install/install.log; --remove undoes
# what that log records, newest first. It never touches what shellf itself writes
# (~/.local/state/shellf) and removes only links that point into this repository.
set -uo pipefail

usage() { sed -n '2,9s/^# \{0,1\}//p' "$0"; }
MODE=install; APPLY=0; AUR=0; DEV=0
for a in "$@"; do
    case $a in
        --apply) APPLY=1 ;;
        --remove) MODE=remove ;;
        --with-aur|--withAUR) AUR=1 ;;
        --dev) DEV=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "install.sh: unknown argument '$a'" >&2; usage >&2; exit 2 ;;
    esac
done

REPO=$(cd "$(dirname "$0")" && pwd)
SHELLF_REPO=$REPO/shellf
CONFIG=$REPO/stow
DEVDIR=$REPO/dev                       # stow packages for --dev only (the shim)
LIVE=${SHELLF_LIVE_TREE:-$HOME/.local/share/shellf-live}   # what the dev shim runs
PKGS_DIR=$REPO/packages
AURLIST=$PKGS_DIR/aur.txt
USER_UNITS=$REPO/system/user-units.txt
CONFLICTING_UNITS=(hyprpolkitagent.service)

STATE_DIR=${XDG_STATE_HOME:-$HOME/.local/state}/shellf-install
LOG=$STATE_DIR/install.log
STAMP=$(date +%Y%m%d-%H%M%S)
TMP_CLEANUP=()
cleanup_tmp() {
    local p
    for p in "${TMP_CLEANUP[@]:-}"; do [ -n "$p" ] && rm -rf -- "$p"; done
}
trap cleanup_tmp EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
trap 'exit 129' HUP

ok=(); todo=(); notes=()
say()     { printf '%s\n' "$*"; }
section() { printf '\n== %s\n' "$*"; }
inplace() { say "ok    $*"; ok+=("$*"); }
note()    { say "note  $*"; notes+=("$*"); }
# act <description> <command…>: a change. Dry run: print it. --apply: print and run it.
act() {
    local what=$1; shift
    todo+=("$what")
    if [ $APPLY = 1 ]; then say "do    $what"; say "      \$ $*"; "$@"
    else say "would $what"; say "      \$ $*"; fi
}
# ask <question>: yes/no on the terminal (default no). Dry run: says it would ask, answers yes
# so the dry run shows what follows.
ask() {
    if [ $APPLY = 0 ]; then say "      (would ask: $1 [y/N])"; return 0; fi
    local r
    read -r -p "      $1 [y/N] " r </dev/tty || return 1
    [ "$r" = y ] || [ "$r" = Y ]
}
record() { [ $APPLY = 1 ] || return 0; mkdir -p "$STATE_DIR" && printf '%s\t%s\n' "$STAMP" "$(IFS=$'\t'; echo "$*")" >> "$LOG"; }
logged() { [ -f "$LOG" ] && cut -f2- "$LOG" | grep -E "^$1"$'\t' ; }   # lines of one kind, without the date
die() { say "error $*" >&2; exit 1; }

pkgrel_of() {
    local pb="$SHELLF_REPO/dist/arch/PKGBUILD"
    [ "${1:-shellf}" = shellf-session ] && pb="$PKGS_DIR/PKGBUILD"
    awk -F= '/^pkgrel=/{ v=$2; sub(/#.*/, "", v); gsub(/["'"'"'[:space:]]/, "", v); print v; exit }' "$pb"
}
pkgver_of() { local r="$SHELLF_REPO"; [ "${1:-shellf}" = shellf-session ] && r="$REPO"; printf 'r%s.%s-%s' "$(git -C "$r" rev-list --count HEAD)" "$(git -C "$r" rev-parse --short=7 HEAD)" "$(pkgrel_of "${1:-shellf}")"; }
installed_ver() { pacman -Q "$1" 2>/dev/null | awk '{print $2}'; }
# Parse depends=(...) statically so dry runs never execute shell code from PKGBUILD.
session_depends() {
    awk '
        /^[[:space:]]*depends=\(/ { in_dep = 1; sub(/^[[:space:]]*depends=\(/, "") }
        in_dep {
            sub(/#.*/, "")
            if (index($0, ")")) { sub(/\).*/, ""); done = 1 }
            n = split($0, a, /[[:space:]]+/)
            for (i = 1; i <= n; i++) {
                gsub(/^["'\'']|["'\'']$/, "", a[i])
                if (a[i] != "") print a[i]
            }
            if (done) exit
        }
    ' "$PKGS_DIR/PKGBUILD"
}
aur_entries() { grep -vE '^\s*(#|$)' "$AURLIST" || true; }   # "name  note"
# Stow package directories: stow/ always, dev/ with --dev (install), both
# when removing (a dev shim is unlinked whichever way it was installed).
stow_dirs() { echo "$CONFIG"; if [ "$MODE" = remove ] || [ $DEV = 1 ]; then echo "$DEVDIR"; fi; }
stow_pkgs() { find "$1" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort; }   # $1: a stow dir
pkg_files() { (cd "$1/$2" && find . -type f -o -type l | sed 's|^\./||' | sort); }   # $1 dir, $2 package
links_here() { [ -L "$1" ] && [ "$(readlink -f "$1")" = "$(readlink -f "$2")" ]; }   # target is a link to source
ours_link() { [ -L "$1" ] && case $(readlink -f "$1") in "$CONFIG"/*|"$DEVDIR"/*) true ;; *) false ;; esac; }   # a link into stow/ or dev/
# Theme files that model/lib/sync-theme.sh switches or regenerates at runtime under
# $HOME/.config: keep them idempotent on re-install and remove them cleanly on --remove.
managed_theme_file() {
    local f=$1 target=$2 dest
    case $f in
        .config/rofi/colors.rasi)
            [ -L "$target" ] || return 1
            dest=$(readlink "$target")
            [ "$dest" = colors-light.rasi ] || [ "$dest" = colors-dark.rasi ] ;;
        .config/waybar/colors.css)
            [ -L "$target" ] || return 1
            dest=$(readlink "$target")
            [ "$dest" = colors-light.css ] || [ "$dest" = colors-dark.css ] ;;
        .config/mango/colors.conf)
            [ -L "$target" ] || return 1
            dest=$(readlink "$target")
            [ "$dest" = colors-light.conf ] || [ "$dest" = colors-dark.conf ] ;;
        .config/hypr/colors.lua)
            [ -L "$target" ] || return 1
            dest=$(readlink "$target")
            [ "$dest" = colors-light.lua ] || [ "$dest" = colors-dark.lua ] ;;
        .config/hypr/hyprlock-colors.conf)
            [ -L "$target" ] || return 1
            dest=$(readlink "$target")
            [ "$dest" = hyprlock-colors-light.conf ] || [ "$dest" = hyprlock-colors-dark.conf ] ;;
        .config/foot/colors.ini)
            [ -L "$target" ] || return 1
            dest=$(readlink "$target")
            [ "$dest" = colors-light.ini ] || [ "$dest" = colors-dark.ini ] ;;
        .config/qt6ct/qt6ct.conf|.config/qt6ct/qss/shellf.qss|\
        .config/qt6ct/colors/shellf-light.conf|.config/qt6ct/colors/shellf-dark.conf|\
        .config/rofi/colors-light.rasi|.config/rofi/colors-dark.rasi|\
        .config/waybar/colors-light.css|.config/waybar/colors-dark.css|\
        .config/mango/colors-light.conf|.config/mango/colors-dark.conf|\
        .config/hypr/colors-light.lua|.config/hypr/colors-dark.lua|\
        .config/hypr/hyprlock-colors-light.conf|.config/hypr/hyprlock-colors-dark.conf|\
        .config/foot/colors-light.ini|.config/foot/colors-dark.ini)
            [ -f "$target" ] && [ ! -L "$target" ] && grep -q "Generated by scripts/gen-themes.mjs" "$target" ;;
        *) return 1 ;;
    esac
}
# The folder the session's config names (wallpaper.dir), else shellf's default.
wallpaper_dir() {
    local d
    d=$(sed -n 's/^[[:space:]]*"dir"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG/shellf/.config/shellf/config.json" | head -n 1)
    d=${d:-${XDG_CONFIG_HOME:-$HOME/.config}/shellf/wallpapers}
    printf '%s\n' "${d/#\~/$HOME}"
}
units() {
    { local uf
      while IFS= read -r uf; do
          grep -q '^\[Install\]' "$uf" && basename "$uf"
      done < <(find "$CONFIG"/*/.config/systemd/user -maxdepth 1 -name '*.service' 2>/dev/null | sort)
      grep -vE '^\s*(#|$)' "$USER_UNITS" | awk '{print $1}'; } | awk '!seen[$0]++'
}
# Hardcoded allowlist of system units (id|unit|now|why); never execute shell strings from system.md.
SYSTEM_UNIT_SPECS=(
    "greetd|greetd.service|0|the login manager (runs cage + shellf's Quickshell greeter on tty1; starts Hyprland and MangoWC sessions)"
    "networkmanager|NetworkManager.service|1|networking; shellf's network item and the nmtui hand-off talk to it"
    "bluetooth|bluetooth.service|1|BlueZ; shellf's Bluetooth item talks to it"
    "power-profiles|power-profiles-daemon.service|1|the power profile in shellf's battery popover (starts at boot)"
)
path_under_home() {
    local p=$1 home_real p_real
    home_real=$(realpath -ms -- "$HOME" 2>/dev/null) || return 1
    p_real=$(realpath -ms -- "$p" 2>/dev/null) || return 1
    case "$p_real" in "$home_real"/*) return 0 ;; *) return 1 ;; esac
}

DEVTAG=; [ $DEV = 1 ] && DEVTAG=" --dev"
if [ $APPLY = 1 ]; then say "shellf install.sh: $MODE$DEVTAG (applying changes)"
else say "shellf install.sh: $MODE$DEVTAG, dry run (nothing changes; --apply to act)"; fi

# ---------------------------------------------------------------- install
do_install() {
    section "1. Arch, base-devel, git"
    if [ ! -f /etc/arch-release ] || ! command -v pacman >/dev/null; then die "this is not Arch Linux (no /etc/arch-release or pacman)"; fi
    inplace "Arch Linux with pacman"
    if [ $DEV = 1 ]; then
        [ -f "$LIVE/dist/shellf" ] && inplace "live worktree $LIVE (the dev shim runs its dist/shellf)" ||
            note "no live worktree at $LIVE (no dist/shellf): the shim will say so until one is promoted"
        say "      --dev: steps 2 (AUR), 3 (packages) and 5 (system) are skipped; the machine already runs the desktop"
        do_stow; dev_path; do_units; do_colours; return
    fi
    local missing=(); mapfile -t missing < <(pacman -T base-devel git)
    if [ ${#missing[@]} = 0 ]; then inplace "base-devel and git installed"
    else act "install ${missing[*]}" sudo pacman -S --needed "${missing[@]}" || die "pacman failed"; fi
    if [ ! -f "$SHELLF_REPO/shell.qml" ]; then
        if [ -d "$REPO/.git" ] && [ -f "$REPO/.gitmodules" ]; then
            act "initialize shellf submodule" git -C "$REPO" submodule update --init --recursive || die "submodule init failed"
        else
            die "shellf submodule not found at $SHELLF_REPO (run: git submodule update --init --recursive)"
        fi
    fi
    git -C "$REPO" rev-parse HEAD >/dev/null 2>&1 || die "$REPO is not a git checkout (the packages are built from its HEAD)"
    [ -z "$(git -C "$REPO" status --porcelain)" ] || note "the checkout has uncommitted changes: the packages are built from the committed HEAD only"

    section "2. AUR packages (packages/aur.txt)"
    local name rest absent=() all=()
    while read -r name rest; do
        [ -n "${name:-}" ] || continue
        all+=("$name")
        if pacman -Qq "$name" >/dev/null 2>&1; then inplace "AUR $name installed. For: $rest"
        else absent+=("$name"); say "      AUR $name not installed. For: $rest"; fi
    done < <(aur_entries)
    if [ ${#all[@]} -eq 0 ]; then
        inplace "no AUR packages configured"
    elif [ $AUR = 0 ]; then
        say "      Without --with-aur nothing comes from the AUR. To install these yourself:"
        say "        yay -S --needed ${all[*]}"
        say "      (no yay? git clone https://aur.archlinux.org/yay.git && cd yay && makepkg -si)"
        [ ${#absent[@]} = 0 ] || note "AUR packages not installed: ${absent[*]}; what needs them stays missing (their configs are still linked)"
    else
        if [ ${#absent[@]} -eq 0 ]; then
            inplace "every AUR package in aur.txt is installed"
        elif ! command -v yay >/dev/null; then
            die "yay is not installed; install and inspect yay manually before running --with-aur (refusing unpinned AUR clone+makepkg)"
        else
            inplace "yay installed"
            act "install from the AUR: ${absent[*]}" yay -S --needed "${absent[@]}" || die "yay failed"
        fi
    fi

    section "3. shellf and shellf-session (built from HEAD, installed with pacman)"
    local build=()
    for p in shellf shellf-session; do
        local want have
        want=$(pkgver_of "$p")
        have=$(installed_ver "$p")
        if [ "$have" = "$want" ]; then inplace "$p $have installed (HEAD)"
        else build+=("$p"); say "      $p: ${have:-not installed}; HEAD is $want"; fi
    done
    local deps=(); mapfile -t deps < <(session_depends | grep -vx shellf | xargs -r -d '\n' pacman -T)
    if [ ${#deps[@]} -gt 0 ]; then say "      pacman will also install from the repositories: ${deps[*]}"
    else inplace "every repository package shellf-session depends on is installed"; fi
    if [ ${#build[@]} -gt 0 ]; then
        local out=${TMPDIR:-/tmp}/shellf-packages-dry files=()
        if [ $APPLY = 1 ]; then
            out=$(mktemp -d "${TMPDIR:-/tmp}/shellf-packages.XXXXXX") || die "mktemp failed"
            TMP_CLEANUP+=("$out")
        fi
        for p in "${build[@]}"; do
            local want; want=$(pkgver_of "$p")
            if [ "$p" = shellf-session ]; then
                act "build $p $want into $out" env DOTFILES_SRC="$REPO" sh "$SHELLF_REPO/scripts/build-package" --pkgbuild "$PKGS_DIR" "$out" || die "building $p failed"
            else
                act "build $p $want into $out" sh "$SHELLF_REPO/scripts/build-package" "$out" || die "building $p failed"
            fi
            files+=("$out/$p-$want-any.pkg.tar.zst")
        done
        # makepkg.conf's PKGEXT may not be .zst (or signing adds .sig): install the built packages.
        if [ $APPLY = 1 ]; then
            files=()
            local pkgf
            while IFS= read -r -d '' pkgf; do files+=("$pkgf"); done < <(find "$out" -maxdepth 1 -type f \( -name '*.pkg.tar' -o -name '*.pkg.tar.*' \) ! -name '*.sig' -print0)
            [ ${#files[@]} -gt 0 ] || die "no package archives found in $out"
        fi
        act "install ${build[*]} (pacman also installs their repository dependencies)" sudo pacman -U "${files[@]}" || die "pacman -U failed"
        for p in "${build[@]}"; do record pkg "$p"; done
    fi

    do_stow
    do_system
    do_units
    do_colours
}

do_stow() {
    section "4. configs (stow, from $( [ $DEV = 1 ] && echo 'stow/ and dev/' || echo 'stow/'))"
    command -v stow >/dev/null || [ $APPLY = 0 ] || die "stow isn't installed (shellf-session depends on it)"
    command -v stow >/dev/null || note "stow isn't installed yet: it comes with shellf-session (step 3)"
    local dir pkg f
    while IFS= read -r dir; do while IFS= read -r pkg; do
        local need=0
        while IFS= read -r f; do
            local target=$HOME/$f src=$dir/$pkg/$f
            if links_here "$target" "$src" || managed_theme_file "$f" "$target"; then continue; fi
            need=1
            if [ -e "$target" ] || [ -L "$target" ]; then
                local same=; [ ! -L "$target" ] && cmp -s "$target" "$src" && same=" (same content as the repository's)"
                act "move ~/$f$same aside to ~/$f.pre-shellf-$STAMP" mv -- "$target" "$target.pre-shellf-$STAMP" || die "mv failed"
                record backup "$target" "$target.pre-shellf-$STAMP"
            fi
        done < <(pkg_files "$dir" "$pkg")
        if [ $need = 0 ]; then inplace "$pkg: every file linked"; continue; fi
        local mdir="" mf="" moved=()
        while IFS= read -r mf; do
            if managed_theme_file "$mf" "$HOME/$mf"; then
                if [ -z "$mdir" ]; then
                    if [ $APPLY = 1 ]; then
                        mdir=$(mktemp -d "${TMPDIR:-/tmp}/shellf-managed.XXXXXX") || die "mktemp failed"
                        TMP_CLEANUP+=("$mdir")
                    else
                        mdir="dry"
                    fi
                fi
                act "preserve runtime-synced theme file ~/$mf across stow" sh -c 'mkdir -p "$(dirname "$2")" && mv -f -- "$1" "$2"' sh "$HOME/$mf" "$mdir/$mf" || die "mv failed"
                moved+=("$mf")
            fi
        done < <(pkg_files "$dir" "$pkg")
        if ! act "link $pkg: $(pkg_files "$dir" "$pkg" | sed 's|^|~/|' | tr '\n' ' ')" stow --no-folding -d "$dir" -t "$HOME" -S "$pkg"; then
            for mf in "${moved[@]:-}"; do
                [ -n "$mf" ] || continue
                [ -e "$mdir/$mf" ] && sh -c 'mkdir -p "$(dirname "$2")" && mv -f -- "$1" "$2"' sh "$mdir/$mf" "$HOME/$mf" || true
            done
            die "stow $pkg failed"
        fi
        for mf in "${moved[@]:-}"; do
            [ -n "$mf" ] || continue
            act "restore runtime-synced theme file ~/$mf" sh -c 'mkdir -p "$(dirname "$2")" && mv -f -- "$1" "$2"' sh "$mdir/$mf" "$HOME/$mf" || die "mv failed"
        done
        record stow "$pkg"
    done < <(stow_pkgs "$dir"); done < <(stow_dirs)
    # qt6ct does not expand literal '~' in color_scheme_path or stylesheets: replace the
    # stowed symlink with a managed regular file holding resolved XDG_CONFIG_HOME paths so
    # Qt6 apps launched before shellf's first sync-theme.sh run still pick up palette/QSS.
    local qt_cfg=${XDG_CONFIG_HOME:-$HOME/.config}
    local qt_conf=$qt_cfg/qt6ct/qt6ct.conf
    if { [ -f "$qt_conf" ] && grep -q 'Generated by scripts/gen-themes\.mjs' "$qt_conf" && grep -qE '^(color_scheme_path|stylesheets)=~/' "$qt_conf"; } ||
       { [ $APPLY = 0 ] && [ ! -e "$qt_conf" ] && [ ! -L "$qt_conf" ]; }; then
        act "resolve absolute paths in ~/.config/qt6ct/qt6ct.conf" sh -c '
            cfg=$1; conf=$2
            tmp=$(mktemp "${conf}.XXXXXX") || exit 1
            if P="color_scheme_path=$cfg/qt6ct/colors/shellf-light.conf" Q="stylesheets=$cfg/qt6ct/qss/shellf.qss" \
                awk '\''BEGIN { p = ENVIRON["P"]; q = ENVIRON["Q"] } /^color_scheme_path=~\// { print p; next } /^stylesheets=~\// { print q; next } { print }'\'' "$conf" > "$tmp"; then
                mv -f -- "$tmp" "$conf"
            else
                rm -f -- "$tmp"; exit 1
            fi
        ' sh "$qt_cfg" "$qt_conf" || die "resolving paths in $qt_conf failed"
    fi
    local missing_tools=() pair bin pkgname
    for pair in mango:mangowm hyprlock:hyprlock swayidle:swayidle mako:mako \
                lxqt-policykit-agent:lxqt-policykit pcmanfm-qt:pcmanfm-qt qt6ct:qt6ct awww-daemon:awww \
                rofi:rofi cliphist:cliphist wl-paste:wl-clipboard waybar:waybar; do
        bin=${pair%%:*}; pkgname=${pair#*:}
        command -v "$bin" >/dev/null || missing_tools+=("$bin ($pkgname)")
    done
    [ ${#missing_tools[@]} = 0 ] || note "session tools not on PATH (configs still linked): ${missing_tools[*]}"
    # The wallpapers: every image in this folder is an option in shellf's wallpaper switcher
    # (the first by name is the default). Created empty; --remove deletes it only if empty.
    local wp; wp=$(wallpaper_dir)
    if [ -d "$wp" ]; then inplace "wallpapers folder $wp ($(find "$wp" -maxdepth 1 -type f | wc -l) files)"
    else act "create the wallpapers folder $wp" mkdir -p -- "$wp" && record dir "$wp"; fi
    if [ ! -d "$wp" ] || [ -z "$(ls -A -- "$wp" 2>/dev/null)" ]; then
        note "no wallpapers yet: put images in $wp (plain black fallback is shown in the meantime; the first by name is used automatically, and the Codex switches, under Illumination)"
    fi
}

prime_greeter_cache() {
    local greeter_dir=/var/cache/shellf-greeter
    local greeter_bg=$greeter_dir/wallpaper.png
    local greeter_theme=$greeter_dir/theme
    local cache_bg=${XDG_CACHE_HOME:-$HOME/.cache}/shellf/lock-wallpaper.png
    local cache_meta=${XDG_CACHE_HOME:-$HOME/.cache}/shellf/lock-wallpaper.meta
    local state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/shellf
    local state_json=$state_dir/wallpaper.json
    local theme_json=$state_dir/theme.json
    local cfg_json=${XDG_CONFIG_HOME:-$HOME/.config}/shellf/config.json
    local me grp
    me=$(id -un)
    grp=$(id -gn)

    # Refuse symlinked cache directory; ensure real directory owned by the invoking user.
    if [ -L "$greeter_dir" ]; then
        note "refusing to use symlinked greeter cache directory $greeter_dir"
        return 0
    fi
    if [ ! -d "$greeter_dir" ] || [ ! -O "$greeter_dir" ] || [ ! -w "$greeter_dir" ]; then
        act "prepare greeter cache $greeter_dir" \
            sudo install -d -m 0755 -o "$me" -g "$grp" "$greeter_dir" || return 0
    fi

    # Read theme, wallpaper.dir, and saved wallpaper in a single python3 invocation.
    local scheme="light" wp_dir="" saved=""
    if command -v python3 >/dev/null 2>&1; then
        local _meta=()
        mapfile -t _meta < <(python3 -c '
import json, os, sys
def load(p):
    try:
        with open(p) as f:
            v = json.load(f)
            return v if isinstance(v, dict) else {}
    except Exception:
        return {}
th, cfg, st = load(sys.argv[1]), load(sys.argv[2]), load(sys.argv[3])
s = th.get("scheme", "")
if s not in ("light", "dark"):
    app = cfg.get("appearance", {})
    s = app.get("scheme", "") if isinstance(app, dict) else ""
print(s if s in ("light", "dark") else "light")
wp = cfg.get("wallpaper", {})
d = wp.get("dir", "") if isinstance(wp, dict) else ""
print(os.path.expanduser(d) if isinstance(d, str) and d else "")
cur = st.get("current", "")
print(cur if isinstance(cur, str) else "")
' "$theme_json" "$cfg_json" "$state_json" 2>/dev/null)
        scheme=${_meta[0]:-light}
        wp_dir=${_meta[1]:-}
        saved=${_meta[2]:-}
    fi
    case "$scheme" in light|dark) ;; *) scheme="light" ;; esac

    # 1. Prime greeter theme (theme.json -> config.json appearance.scheme -> light).
    if [ -d "$greeter_dir" ] && [ ! -L "$greeter_dir" ] && [ -O "$greeter_dir" ] && [ -w "$greeter_dir" ]; then
        if [ -r "$greeter_theme" ] && [ "$(tr -d '\r\n' < "$greeter_theme" 2>/dev/null || true)" = "$scheme" ]; then
            inplace "greeter theme already up to date ($scheme)"
        else
            act "prime greeter theme ($scheme) at $greeter_theme" sh -c '
                tmp=$(mktemp "$1/.theme.XXXXXX") || exit 1
                if printf "%s\n" "$2" > "$tmp" && chmod 644 "$tmp" && mv -f -- "$tmp" "$3"; then
                    exit 0
                fi
                rm -f -- "$tmp"; exit 1
            ' sh "$greeter_dir" "$scheme" "$greeter_theme" || true
        fi
    elif [ $APPLY = 0 ]; then
        act "prime greeter theme ($scheme) at $greeter_theme" true
    fi

    # 2. Prime greeter wallpaper (config wallpaper.dir -> ~/.config/shellf/wallpapers -> ~/.config/wallpapers).
    if [ -z "$wp_dir" ]; then
        if [ -d "${XDG_CONFIG_HOME:-$HOME/.config}/shellf/wallpapers" ]; then
            wp_dir=${XDG_CONFIG_HOME:-$HOME/.config}/shellf/wallpapers
        else
            wp_dir=${XDG_CONFIG_HOME:-$HOME/.config}/wallpapers
        fi
    fi

    # Pick saved selection only if it is a plain basename inside wp_dir; else first image sorted by name.
    local chosen="" wp_real=""
    [ -d "$wp_dir" ] && wp_real=$(realpath -- "$wp_dir" 2>/dev/null || true)
    if [ -n "$wp_real" ]; then
        case "$saved" in
            ""|.|..|*/*) saved="" ;;
        esac
        if [ -n "$saved" ] && [ -f "$wp_dir/$saved" ]; then
            local cand_real
            cand_real=$(realpath -- "$wp_dir/$saved" 2>/dev/null || true)
            case "$cand_real" in
                "$wp_real"/*) chosen="$cand_real" ;;
            esac
        fi
    fi
    if [ -z "$chosen" ] && [ -d "$wp_dir" ]; then
        chosen=$(find "$wp_dir" -maxdepth 1 -type f \
            \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
            | LC_ALL=C sort | head -n 1)
    fi

    if [ -z "$chosen" ]; then
        note "greeter wallpaper not primed (no images found in $wp_dir)"
        return 0
    fi

    local bg_stat bg_stamp
    bg_stat=$(stat -L -c '%Y:%s' -- "$chosen" 2>/dev/null || echo 0:0)
    bg_stamp="v1|$chosen|$bg_stat"
    if [ -r "$cache_bg" ] && [ -r "$cache_meta" ] && [ "$(cat "$cache_meta" 2>/dev/null || true)" = "$bg_stamp" ]; then
        inplace "lock/greeter wallpaper cache already up to date ($(basename "$chosen"))"
    else
        local sync_script="" cand
        for cand in /usr/share/shellf/model/lib/sync-lock-bg.sh \
                    "$HOME/src/shellf/model/lib/sync-lock-bg.sh" \
                    "$SHELLF_REPO/model/lib/sync-lock-bg.sh"; do
            [ -r "$cand" ] && sync_script="$cand" && break
        done

        if [ -n "$sync_script" ]; then
            act "render blurred lock/greeter wallpaper from $(basename "$chosen")" sh "$sync_script" "$chosen" || true
        elif command -v ffmpeg >/dev/null 2>&1; then
            act "render blurred lock/greeter wallpaper from $(basename "$chosen")" sh -c '
                mkdir -p -- "$(dirname "$2")" &&
                ffmpeg -nostdin -v error -y -i "$1" -vf "scale=min(1920\,iw):-2,gblur=sigma=8" -frames:v 1 "$2"
            ' sh "$chosen" "$cache_bg" || true
        fi
    fi
    if [ -r "$cache_bg" ] && [ -d "$greeter_dir" ] && [ ! -L "$greeter_dir" ] && [ -O "$greeter_dir" ] && [ -w "$greeter_dir" ]; then
        if [ -r "$greeter_bg" ] && cmp -s "$cache_bg" "$greeter_bg"; then
            inplace "greeter wallpaper already up to date ($greeter_bg)"
        else
            act "preload greeter wallpaper at $greeter_bg" sh -c '
                tmp=$(mktemp "$1/.wallpaper.XXXXXX") || exit 1
                if cp -f -- "$2" "$tmp" && chmod 644 "$tmp" && mv -f -- "$tmp" "$3"; then
                    exit 0
                fi
                rm -f -- "$tmp"; exit 1
            ' sh "$greeter_dir" "$cache_bg" "$greeter_bg" || true
        fi
    fi
}

do_system() {
    section "5. system-level setup (allowlisted systemd units)"
    local spec id unit now why
    for spec in "${SYSTEM_UNIT_SPECS[@]}"; do
        IFS='|' read -r id unit now why <<<"$spec"
        if systemctl is-enabled --quiet "$unit" 2>/dev/null; then inplace "system: $id ($why)"; continue; fi
        say "      system: $id — $why"
        local cmd=(sudo systemctl enable)
        [ "$now" = 1 ] && cmd+=(--now)
        cmd+=("$unit")
        if ask "run: ${cmd[*]} ?"; then
            if act "system: $id" "${cmd[@]}"; then record system "$id"
            else note "system: $id failed (${cmd[*]})"; fi
        else note "system: $id skipped (you said no)"; fi
    done
    prime_greeter_cache
}

# The palette from the wallpaper (config appearance.palette "wallpaper"). The running shell makes it,
# now; without one it is made at the next login, before anything is drawn in other colours for long.
do_colours() {
    section "7. colours from the wallpaper"
    if ! grep -qE '^[[:space:]]*"palette"[[:space:]]*:[[:space:]]*"wallpaper"' "${XDG_CONFIG_HOME:-$HOME/.config}/shellf/config.json" 2>/dev/null; then
        inplace "appearance.palette isn't \"wallpaper\": the design's own colours are used"
    elif ! command -v shellf >/dev/null || ! shellf ipc show >/dev/null 2>&1; then
        note "shellf isn't running: its colours are made from the wallpaper at the next login"
    else
        act "make the colours from the current wallpaper" shellf palette || note "no colours from the wallpaper yet (shellf palette makes them)"
    fi
}

do_units() {
    section "6. user units (enabled for the next login)"
    local u reload=0
    for u in "${CONFLICTING_UNITS[@]}"; do
        if systemctl --user is-enabled --quiet "$u" 2>/dev/null; then
            act "disable conflicting user unit $u (replaced by lxqt-policykit.service)" systemctl --user disable "$u" &&
                record disabled_unit "$u"
        fi
    done
    for u in $(units); do
        if [ "$u" = shellf.service ] && [ $DEV = 1 ] && [ ! -e /usr/lib/systemd/user/shellf.service ] && [ ! -e "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/shellf.service" ]; then
            note "shellf.service is not installed (with --dev and no shellf package, copy dist/shellf.service to ~/.config/systemd/user/ if needed)"
        fi
        if systemctl --user is-enabled --quiet "$u" 2>/dev/null; then inplace "user unit $u enabled"; continue; fi
        [ $reload = 1 ] || { act "reload the user manager (new unit files)" systemctl --user daemon-reload; reload=1; }
        if act "enable user unit $u" systemctl --user enable "$u"; then record unit "$u"
        else note "could not enable user unit $u (enable after login: systemctl --user enable $u)"; fi
    done
}

# --dev: the configs call `shellf <subcommand>`; the shim is found only where ~/.local/bin is
# on PATH. hyprland.lua prepends it (and Hyprland imports PATH into
# the user manager); environment.d/10-shellf.conf sets it for user services, and MangoWC's
# config.conf prepends it on shellf binds and dbus-update-activation-environment.
dev_path() {
    section "dev: ~/.local/bin on PATH where shellf is called"
    inplace "Hyprland: hyprland.lua puts ~/.local/bin first (binds; imported into the user manager)"
    local pid; pid=$(pgrep -xo Hyprland || pgrep -xo mango)
    if [ -n "$pid" ] && tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep -q "^PATH=.*$HOME/.local/bin"; then
        inplace "the running compositor (pid $pid) has ~/.local/bin on PATH"
    elif [ -n "$pid" ]; then
        note "the running compositor (pid $pid) lacks ~/.local/bin on PATH: Hyprland's binds see the shim after its config reloads with the linked hyprland.lua (or the next login)"
    fi
    inplace "MangoWC: config.conf binds and environment.d/10-shellf.conf put ~/.local/bin first on PATH"
}

# ---------------------------------------------------------------- remove
do_remove() {
    if [ -f "$LOG" ]; then say "state: $LOG ($(wc -l < "$LOG") entries)"
    else say "state: no $LOG (nothing recorded; only links into this repository are removed)"; fi

    section "1. user units"
    local u
    remove_err=0
    for u in $( { logged unit | cut -f2; units; } | awk '!seen[$0]++'); do
        local ours=0; logged unit | cut -f2 | grep -qxF "$u" && ours=1
        local file=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/$u
        ours_link "$file" && ours=1
        if [ $ours = 0 ]; then say "      $u: not enabled by install.sh, left alone"; continue; fi
        if systemctl --user is-enabled --quiet "$u" 2>/dev/null; then act "disable user unit $u" systemctl --user disable "$u" || remove_err=1
        else inplace "$u not enabled"; fi
    done
    for u in $(logged disabled_unit | cut -f2 | tac | awk '!seen[$0]++'); do
        if ! systemctl --user is-enabled --quiet "$u" 2>/dev/null; then
            act "re-enable previously disabled user unit $u" systemctl --user enable "$u" || remove_err=1
        fi
    done

    section "2. configs (unlink; put back what install moved aside)"
    local dir pkg f any
    while IFS= read -r dir; do while IFS= read -r pkg; do
        any=0
        while IFS= read -r f; do links_here "$HOME/$f" "$dir/$pkg/$f" && any=1; done < <(pkg_files "$dir" "$pkg")
        if [ $any = 1 ]; then
            if command -v stow >/dev/null; then
                act "unlink $pkg" stow --no-folding -d "$dir" -t "$HOME" -D "$pkg" || remove_err=1
            else
                note "stow isn't installed: can't unlink $pkg"
                remove_err=1
            fi
        else inplace "$pkg: nothing linked"; fi
        while IFS= read -r f; do
            if managed_theme_file "$f" "$HOME/$f"; then
                act "remove runtime-synced theme file ~/$f" rm -f -- "$HOME/$f" || remove_err=1
            fi
        done < <(pkg_files "$dir" "$pkg")
    done < <(stow_pkgs "$dir"); done < <(stow_dirs)
    local target backup
    while IFS=$'\t' read -r _ target backup; do
        if ! path_under_home "$target" || ! path_under_home "$backup" || [[ "$(basename "$backup")" != *.pre-shellf-* ]]; then
            note "skipping unsafe backup log entry ($target <- $backup)"; continue
        fi
        if [ ! -e "$backup" ] && [ ! -L "$backup" ]; then note "backup $backup is gone: $target not restored"; continue; fi
        if { [ -e "$target" ] || [ -L "$target" ]; } && ! ours_link "$target"; then
            # Something new is there (not our link): keep both.
            note "$target exists again: kept it; the original stays at $backup"; continue
        fi
        act "restore $target from $(basename "$backup")" mv -- "$backup" "$target" || remove_err=1
    done < <(logged backup | tac)
    # Folders install.sh created (the wallpapers): removed only when empty; images are yours.
    local d
    while IFS=$'\t' read -r _ d; do
        if ! path_under_home "$d"; then note "skipping unsafe dir log entry ($d)"; continue; fi
        [ -d "$d" ] || continue
        if [ -z "$(ls -A -- "$d" 2>/dev/null)" ]; then act "remove the empty folder $d" rmdir -- "$d" || remove_err=1
        else note "kept $d: it has files (yours)"; fi
    done < <(logged dir | tac)

    section "3. system-level setup (only what install.sh applied)"
    local id spec sid unit now why n=0
    for id in $(logged system | cut -f2 | tac | awk '!seen[$0]++'); do
        n=1
        unit=""; now=0
        for spec in "${SYSTEM_UNIT_SPECS[@]}"; do
            IFS='|' read -r sid unit now why <<<"$spec"
            [ "$sid" = "$id" ] && break
            unit=""
        done
        [ -n "$unit" ] || { note "system: $id is not in install.sh's allowlist: undo it by hand"; continue; }
        local cmd=(sudo systemctl disable)
        [ "$now" = 1 ] && cmd+=(--now)
        cmd+=("$unit")
        if ask "undo system: $id with: ${cmd[*]} ?"; then act "undo system: $id" "${cmd[@]}" || remove_err=1
        else note "system: $id kept (you said no)"; fi
    done
    [ $n = 1 ] || inplace "no system-level change recorded"

    section "4. packages"
    local rm=()
    [ $DEV = 1 ] || for p in shellf-session shellf; do [ -n "$(installed_ver $p)" ] && rm+=("$p"); done
    if [ $DEV = 1 ]; then inplace "--dev: packages are left as they are"
    elif [ ${#rm[@]} -gt 0 ]; then
        if ask "remove ${rm[*]} and what they pulled in that nothing else needs (pacman -Rns)?"; then
            act "remove ${rm[*]} (pacman -Rns; pacman lists what goes and asks again)" sudo pacman -Rns "${rm[@]}" || remove_err=1
        else note "packages kept (you said no)"; fi
    else inplace "shellf and shellf-session not installed"; fi
    local name rest
    while read -r name rest; do
        pacman -Qq "$name" >/dev/null 2>&1 && note "AUR package left installed: $name (yay -Rns $name to remove it)"
    done < <(aur_entries)
    command -v yay >/dev/null && note "yay left installed"

    if [ $APPLY = 1 ] && [ -f "$LOG" ]; then
        if [ $remove_err = 0 ]; then mv "$LOG" "$LOG.removed-$STAMP"; say "      state moved to $LOG.removed-$STAMP"
        else note "some removal steps failed; kept $LOG so you can retry --remove --apply"; fi
    fi
}

remove_err=0
if [ "$MODE" = install ]; then do_install; else do_remove; fi

section "summary"
say "in place: ${#ok[@]}"
if [ ${#todo[@]} -gt 0 ]; then
    if [ $APPLY = 1 ]; then say "done: ${#todo[@]}"; else say "to do: ${#todo[@]}"; fi
    printf '  - %s\n' "${todo[@]}"
else say "nothing to do"; fi
[ ${#notes[@]} -gt 0 ] && { say "notes:"; printf '  - %s\n' "${notes[@]}"; }
if [ "$MODE" = install ]; then
    wp_dir=$(wallpaper_dir)
    say "next steps:"
    if [ ! -d "$wp_dir" ] || [ -z "$(ls -A -- "$wp_dir" 2>/dev/null)" ]; then
        say "  - wallpapers (asset needed): drop images into $wp_dir (plain black fallback is shown until then)"
    fi
    say "  - optional config: edit ~/.config/shellf/config.json (every key: /usr/share/doc/shellf/config.md; docs/customize.md says what is tweaked where)"
    say "  - theme sync: toggling dark/light updates shellf, foot, hyprlock, rofi, waybar, and qt6ct (reopen already-open Qt6 apps like pcmanfm-qt to pick up palette changes)"
    say "  - activation: log out and back in to start the newly enabled user units (or reboot for greetd)"
fi
[ $APPLY = 1 ] || say "(dry run: nothing changed)"
if [ "$MODE" = remove ] && [ $remove_err != 0 ]; then exit 1; fi
exit 0
