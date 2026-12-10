# Install, update, remove

## Before you start

- **Arch Linux**, booted, with your user in `wheel` and sudo working.
- `git` and `base-devel`.
- For `--with-aur`: `yay`, already installed. The script won't fetch an AUR helper for you.
- One network manager. If `iwd` or `systemd-networkd` is enabled, decide which one stays: this
  desktop expects NetworkManager.

## Install

```sh
git clone --recurse-submodules https://github.com/eravas/dotfiles ~/src/dotfiles
cd ~/src/dotfiles
./install.sh            # dry run: read this first
./install.sh --apply    # add --with-aur to also install packages/aur.txt
```

The clone can live anywhere, but it has to stay there: your configs become links into it.

What happens, in order:

1. Checks for Arch, `base-devel` and `git`.
2. AUR packages, only with `--with-aur`; otherwise it lists them.
3. Builds two packages from the **committed** state of the repos and installs them with pacman:
   `shellf` (the bar) and `shellf-session` (no files, only dependencies: the whole desktop).
4. Links everything in `stow/` into your home. A file that is in the way is moved to
   `<name>.pre-shellf-<date>`, never overwritten.
5. Root steps, each after a prompt: the login manager, NetworkManager, Bluetooth, power profiles.
6. Enables the user services for your next login.
7. Makes the colours from your wallpaper, if the bar is already running; otherwise that happens at
   your first login.

Every change is written to `~/.local/state/shellf-install/install.log`. Running it again is safe:
what is already right is reported as `ok`.

### The login manager

Enabling greetd is one of the prompts, but its config is yours to write. Follow
[system/system.md](../system/system.md): it has the file, and a way to try the greeter on a spare
console first.

### First login

1. Put pictures in `~/.config/wallpapers`. The first by name is used until you choose another in the
   Codex (`SUPER+,`, then `5`).
2. Reboot and log in. MangoWC and Hyprland are both offered.
3. `SUPER+/` lists the keys.

Machine-specific bits you will want to look at: the monitor line at the top of
`stow/hypr/.config/hypr/hyprland.lua` (Hyprland) or a `monitorrule` in
`stow/mango/.config/mango/config.conf` (MangoWC), and the keyboard layout (`xkb_rules_layout` in
MangoWC, `kb_layout` in Hyprland).

## Update

```sh
cd ~/src/dotfiles
git pull --recurse-submodules
./install.sh            # what changed?
./install.sh --apply
```

The running bar reloads itself when its package is replaced. If it looks odd afterwards:
`systemctl --user restart shellf`.

## Remove

```sh
./install.sh --remove           # dry run
./install.sh --remove --apply
```

It goes back through the log, newest first: removes the links and packages it added, puts your moved
files back, disables only the services it enabled. Your pictures and shellf's saved state
(`~/.local/state/shellf`) stay.

## Working on shellf on the same machine

`./install.sh --dev --apply` links the configs but installs no packages. `shellf` on your PATH is
then a small shim that runs a checkout instead of the package. How that checkout is kept safe to use
every day is in [shellf/docs/development.md](../shellf/docs/development.md#running-your-own-build-every-day).
