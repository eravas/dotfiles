# dotfiles

An Arch Linux Wayland desktop you can install with one script: MangoWC (or Hyprland), a bar and
overlays written for it ([shellf](shellf/README.md), in this repo as a submodule), and ordinary
programs for everything else.

## Get it running

You need an installed Arch system with `git`, a network connection and a user with sudo.

```sh
git clone --recurse-submodules https://github.com/eravas/dotfiles ~/src/dotfiles
cd ~/src/dotfiles
./install.sh                     # shows everything it would do, changes nothing
./install.sh --apply --with-aur  # does it, asking before each root step
```

Put at least one picture in `~/.config/wallpapers`, reboot, and log in at the greeter.
[docs/install.md](docs/install.md) has the details, the login manager step and how to undo it all.

First keys to know (`SUPER+/` shows all of them, read from your live config):

| | |
|---|---|
| `SUPER+SPACE` | launch an app or find a file |
| `SUPER+Q` | terminal |
| `SUPER+,` | the Codex: calendar, network, Bluetooth, sound, colours and wallpaper |
| `SUPER+B` | walk the bar by keyboard |
| `SUPER+L` / `SUPER+SHIFT+Q` | lock / power menu |

## Find your way

| I want to… | |
|---|---|
| install, update or remove it | [docs/install.md](docs/install.md) |
| change something: colours, bar, keys, programs | [docs/customize.md](docs/customize.md) |
| understand what runs and why | [docs/how-it-works.md](docs/how-it-works.md) |
| fix something that broke | [docs/troubleshooting.md](docs/troubleshooting.md) |
| keep it healthy, commit changes, run the checks | [docs/maintenance.md](docs/maintenance.md) |
| know what each colour is for, and how the wallpaper makes them | [shellf/docs/palette.md](shellf/docs/palette.md) |
| look up a shellf setting | [shellf/docs/config.md](shellf/docs/config.md) |
| work on the bar itself | [shellf/docs/architecture.md](shellf/docs/architecture.md), [shellf/docs/development.md](shellf/docs/development.md) |
| see what is planned | [TODO.md](TODO.md) |

## What is where

```
install.sh        packages, links, services; dry run unless --apply; --remove undoes it
stow/<program>/   one folder per program, laid out like $HOME; install.sh links the files
shellf/           the bar (git submodule, its own repo)
keybinds.toml     the keys of both compositors; tools/build_keybinds.py writes their files
sync-themes.sh    writes the colours in stow/ from shellf's tokens.json
packages/         shellf-session, the package whose dependencies are this desktop; AUR list
system/           what has to be set up as root, and which user services start at login
dev/              the shim that runs shellf from a checkout (install.sh --dev)
tests/            checks on the session's files
```
