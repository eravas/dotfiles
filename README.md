# dotfiles

Personal Arch Linux + Wayland (MangoWC / Hyprland) desktop dotfiles with [`shellf`](shellf/) as a git submodule.

## Fresh install (one command)
```sh
git clone --recurse-submodules <your-dotfiles-repo-url> ~/dotfiles
cd ~/dotfiles
./install.sh          # dry run
./install.sh --apply  # install shellf, session packages, stow configs, enable units
```

## Updating shellf
```sh
git submodule update --remote shellf
git add shellf && git commit -m "Update shellf submodule"
./install.sh --apply
```

## Layout
- `shellf/` — `shellf` custom Quickshell desktop shell (git submodule)
- `stow/` — GNU Stow packages mirrored from `$HOME` (`mango`, `hypr`, `kitty`, `rofi`, `qt6ct`, `swaylock`, `swayidle`, `shellf`, etc.)
- `packages/` — `shellf-session` Arch meta-package (`PKGBUILD`, `aur.txt`)
- `system/` — system services (`system.md`) and enabled user units (`user-units.txt`)
- `dev/` — `--dev` shim for running `shellf` from a local live worktree
- `sync-themes.sh` — regenerate external app themes in `stow/` from `shellf/presentation/ui/tokens.json`
