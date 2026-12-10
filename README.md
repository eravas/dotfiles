# dotfiles

My Arch Linux Wayland desktop (MangoWC first, Hyprland supported) as one installable unit:
packages, configs, system services and the [shellf](https://github.com/eravas/shellf) shell
(a git submodule in `shellf/`).

## Why the split
shellf is the bar and its overlays. Everything the session needs to stay usable is a
standard program configured here, so if shellf crashes or is removed the desktop still
locks, authenticates, launches and shows a bar:

| Job | Program | When shellf is down |
|---|---|---|
| Launcher, clipboard picker | rofi (`stow/rofi/invoke.sh`), cliphist | unchanged; the invoke flash is skipped |
| Idle, lock | swayidle → hyprlock (`stow/hypr/hyprlock.conf`) | unchanged |
| Polkit agent | lxqt-policykit (shellf's own is off) | unchanged |
| Files, removable drives, LUKS | pcmanfm-qt + gvfs/udisks2 | unchanged |
| Notifications | shellf; mako only by D-Bus activation | mako takes the name |
| Bar | shellf | waybar (started by shellf.service's `OnFailure=`, stops when shellf is back) |
| Terminal, editor | foot (server; kitty, optional, as a fallback), Neovim | unchanged |

## Install
```sh
git clone --recurse-submodules https://github.com/eravas/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh                  # dry run: every package, link, root command and unit
./install.sh --apply          # install
./install.sh --apply --with-aur   # also the AUR list (packages/aur.txt); otherwise it is printed
./install.sh --remove [--apply]   # undo what the log recorded, newest first
./install.sh --dev [--apply]      # dev machine: configs + ~/.local/bin/shellf shim, no packages
```

What it does, in order: (1) official packages; (2) AUR only with `--with-aur`; (3) builds
`shellf` (from the submodule) and `shellf-session` (`packages/PKGBUILD`, a meta-package
whose `depends=` is the desktop) from their committed HEADs and installs them with pacman;
(4) links `stow/*` into `$HOME` with `stow --no-folding` (a file in the way is moved to
`<name>.pre-shellf-<date>`); (5) the root steps in `system/system.md` (greetd + cage
greeter, NetworkManager, Bluetooth…), each after a prompt; (6) enables the user units
(`stow/*/.config/systemd/user/*` with an `[Install]` section, plus `system/user-units.txt`).
Every change goes to `$XDG_STATE_HOME/shellf-install/install.log`; `--remove` undoes only
those. It never touches `~/.local/state/shellf` and removes only links into this repo.

**Dev mode:** `--dev` links the configs plus `dev/shellf-dev/.local/bin/shellf`, a shim that
runs the live worktree (`~/.local/share/shellf-live`, see shellf's docs/validation.md). The
configs only ever call `shellf <subcommand>` on PATH, so they work on both kinds of machine.
MangoWC needs `~/.local/bin` on the login PATH: put the export in `~/.bash_profile`.

## Layout
- `shellf/`: the shell (submodule).
- `stow/<tool>/`: one stow package per program, mirroring `$HOME`.
- `packages/`: `shellf-session` PKGBUILD, `aur.txt`, `unsorted.txt` (not yet sorted into a list).
- `system/`: `system.md` (root setup), `user-units.txt`.
- `dev/`: the `--dev` shim.
- `keybinds.toml` + `tools/build_keybinds.py`: one source for both compositors' binds
  (writes `stow/hypr/.config/hypr/keybinds.lua` and `stow/mango/.config/mango/keybinds.conf`;
  never edit those by hand).
- `sync-themes.sh`: **colours are edited in one file, `shellf/presentation/ui/tokens.json`**; this
  writes every copy from it (shellf's fallback; qt6ct, rofi, waybar, mango, hypr and hyprlock
  files; the marked parts of `foot.ini`, Neovim's `init.lua` and `hyprlock.conf`). `--check`
  compares. Then `./install.sh --apply` builds shellf with them.
- `tests/session-env.sh`: the session's static checks.

## Theme
shellf's `tokens.json` (the Grimoire palette, 19 colour roles per scheme) is the one source.
At runtime shellf regenerates the colour files in `$XDG_CONFIG_HOME` and switches them with
its light/dark toggle; `sync-themes.sh` keeps the committed copies in `stow/` the same. Two
are hand-mapped, not generated: `stow/foot/foot.ini` (`[colors-dark]` / `[colors-light]`
ANSI mapping) and `stow/nvim/init.lua`, which reads tokens.json itself (`$SHELLF_TOKENS` or
`$SHELLF_TOKENS_PATH`, else the path `shellf tokens` prints) and falls back to the same
palette built in. `<leader>ut` toggles Neovim's scheme.

## Keybinds (both compositors)
| Bind | Action |
|---|---|
| `SUPER+SPACE` | rofi Invoke (apps + files); `SUPER+R` kitty (fallback terminal) |
| `SUPER+Q` / `SUPER+E` / `SUPER+SHIFT+E` | foot / yazi / pcmanfm-qt |
| `SUPER+,` / `SUPER+/` | shellf Codex / cheat sheet |
| `SUPER+N` / `SUPER+B` / `SUPER+SHIFT+B` | notifications / focus bar / compact bar |
| `SUPER+SHIFT+Q` | power menu (shellf, else a rofi menu) |
| `SUPER+L` | lock |
| `SUPER+SHIFT+V` | clipboard history |
| `SUPER+SHIFT+R` / `SUPER+SHIFT+F` | region screenshot (flameshot) / full screenshot |
| `SUPER+C` / `SUPER+V` / `SUPER+M` | close / float / exit |
| `SUPER+1..0`, `SUPER+SHIFT+1..0` | workspace / move window |
| media keys | volume, mic, brightness via shellf (direct `wpctl`/`brightnessctl` if shellf is down), playerctl |

The full list is `keybinds.toml`; `SUPER+/` shows the live one.

## Updating shellf
```sh
git submodule update --remote shellf
./sync-themes.sh --check || ./sync-themes.sh   # if tokens changed
git add shellf stow && git commit -m "Update shellf"
./install.sh --apply
```

## Checks
`tests/session-env.sh` (session environment import, no hard-coded `XDG_SESSION_TYPE`, configs
call only `shellf <subcommand>`, unit wiring, portals, rofi files). From the shellf side,
`SHELLF_DOTFILES=$PWD shellf/tests/static.sh` checks the generated themes, sync-theme.sh
and the install script's managed-file list against this tree.
