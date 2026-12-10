# Upkeep

## Two repos

`shellf/` is a submodule: its own repository, pinned here to one commit. Change both in this order,
or a fresh clone can't find the commit it is pinned to:

```sh
cd shellf && git commit … && git push
cd ..     && git add shellf stow && git commit … && git push
```

`install.sh` builds from **commits**. An uncommitted change to the bar is not installed.

## After editing…

| | run |
|---|---|
| `keybinds.toml` | `tools/build_keybinds.py` |
| `shellf/presentation/ui/tokens.json` or `shellf/config/*.mjs` | `shellf/scripts/refresh` |
| a program, service or QML import shellf uses | add it to `shellf/dist/arch/PKGBUILD` (a test tells you) |
| a program the configs call | add it to `packages/PKGBUILD` |

## Checks

```sh
tests/session-env.sh                          # these configs, and the installer in dry run: 20 s
SHELLF_DOTFILES=$PWD shellf/tests/static.sh   # shellf and the colours here: 20 s
shellf/tests/headless/run.sh --changed        # shellf for real, in the background: what your change touches
```

The headless tests don't open windows on your screen or touch your settings. More in
[shellf/docs/development.md](../shellf/docs/development.md#tests).

## Now and then

- **After a Qt update** check `journalctl --user -b -u shellf | grep 'built against'`, and rebuild
  `quickshell` if it speaks up.
- **After a MangoWC or Hyprland update** `mango -c ~/.config/mango/config.conf -p` checks the config;
  Hyprland shows errors on screen.
- `find ~/.config -name '*.pre-shellf-*'` lists files moved aside by installs. Delete what you don't miss.
- `packages/unsorted.txt` has packages not yet decided on.

## Conventions

- Programs are called by name, on PATH. Nothing in `stow/` names a path inside shellf.
- A service belongs in a systemd user unit, not in a compositor's startup list.
- Never set `XDG_SESSION_TYPE` by hand; the login manager knows the real value.
- No colour is written in `stow/` by hand.
