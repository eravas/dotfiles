# Change things

Files under `stow/` are linked into your home, so editing `~/.config/…` and editing the repo are the
same thing. Commit what you want to keep.

## Which file

| To change | Edit | Takes effect |
|---|---|---|
| the bar: edge, what is on it, how it behaves | `stow/shellf/.config/shellf/config.json` | on save |
| the bar's edge, without a file | Codex → Binding | at once, remembered until `bar.edge` is edited |
| colours, from the wallpaper | pick a wallpaper: Codex → Illumination | at once |
| colours, sizes, fonts, motion by hand | `shellf/presentation/ui/tokens.json` | see [below](#colours-sizes-and-type-by-hand) |
| light or dark | the sun/moon on the bar, or the Codex | at once, remembered |
| keys | `keybinds.toml`, then `tools/build_keybinds.py` | MangoWC: `SUPER+CTRL+R`; Hyprland: on save |
| gaps, borders, animations, monitors, touchpad | `stow/mango/.config/mango/config.conf`, `stow/hypr/.config/hypr/hyprland.lua` | same |
| idle, lock and sleep times | `stow/swayidle/.config/swayidle/config` | `systemctl --user restart swayidle` |
| lock screen layout | `stow/hypr/.config/hypr/hyprlock.conf` | next lock |
| terminal font, padding | `stow/foot/.config/foot/foot.ini` | `systemctl --user restart foot-server` (closes its windows) |
| launcher | `stow/rofi/.config/rofi/config.rasi` (behaviour), `theme.rasi` (looks) | next open |
| shell prompt, aliases | `stow/zsh/.zshrc` | next terminal |
| editor | `stow/nvim/.config/nvim/init.lua` | restart |
| which program opens what | `stow/yazi/.config/mimeapps.list` | at once |
| file dialogs, screen sharing | `stow/xdg-desktop-portal/…/portals.conf` | next login |
| which packages belong to the desktop | `packages/PKGBUILD` (`depends`), `packages/aur.txt` | `./install.sh --apply` |
| what starts at login | a unit in `stow/<program>/.config/systemd/user/`, or `system/user-units.txt` | `./install.sh --apply` |

Don't edit these, they are written for you: `keybinds.lua`, `keybinds.conf`, and every file named
`colors*`, `hyprlock-colors*` or `shellf-*.conf`.

## The bar

`config.json` holds only what differs from the defaults. [shellf/docs/config.md](../shellf/docs/config.md)
lists every key. Mistakes are safe: a bad value falls back by itself and is named on the bar, and a
file that doesn't parse leaves the last good one in force.

What is on the bar is one list:

```jsonc
"bar": {
  "edge": "top",
  "tiles": [
    "clock", "workspaces", "windows",
    "decor",                                              // takes the free room, with an ornament
    { "type": "system", "items": ["battery", "volume"] }, // a group with just these rows
    "network", "power"
  ]
}
```

Tiles can repeat, come in any order and be left out. `decor` tiles share the free space by `weight`
and give it up first when something opens. Two things are not tiles: the window layout switch is a
button in the workspaces panel, and wallpapers are in the Codex under Illumination.

## Colours from the wallpaper

With `"palette": "wallpaper"` under `appearance`, 21 colours are made again whenever the wallpaper
changes, for the bar, terminal, launcher, lock screen, greeter, Qt apps and window borders.

The accent is the picture's most striking colour, even a small one, and the backgrounds take a trace of its mood. What
means something keeps its meaning: errors are red (or
orange or crimson, if the accent is already red), "ok" is green, warnings are amber. Text is made
readable on any wallpaper. `"harmony"` next to it decides the second colour (workspaces):

| | |
|---|---|
| `wallpaper-pair` | the picture's own second colour; if it has none, as below |
| `equilateral` | a third of the colour wheel from the accent |
| `monochrome` | black and white taken from the picture; only errors, warnings and the like have colour. A grey picture gets this by itself |

```sh
shellf palette                      # make them again from the current wallpaper
shellf palette ~/pic.jpg            # from another picture, until the wallpaper changes
shellf palette --show ~/pic.jpg     # only look at what it would give
shellf tokens                       # which file is in use
```

**A theme of your own for one wallpaper.** Put `<name>-tokens.json` next to `<name>.jpg` in
`~/.config/wallpapers` and its colours are used as they are, whenever that picture is up:

```sh
shellf palette --save ~/.config/wallpapers/forest.jpg   # writes forest-tokens.json to start from
```

Edit it and the desktop follows. Delete it and the colours come from the picture again.

`"palette": "tokens"` goes back to the design's own colours. How it works, what each colour is for
and how to make a wallpaper's colours the design's own: [shellf/docs/palette.md](../shellf/docs/palette.md).

## Colours, sizes and type by hand

Everything visual is in one file, `shellf/presentation/ui/tokens.json`: 21 colours per scheme, sizes,
fonts, motion, patterns, icons. Nothing else has a colour or size of its own.

To try something out without installing, run a second bar from the checkout. It reloads when you save:

```sh
cd shellf && SHELLF_DRY_RUN=1 SHELLF_NOTIFICATIONS=off SHELLF_POLKIT=off qs -p .
```

To keep it: `shellf/scripts/refresh` (writes the copies other programs use), commit shellf, commit
here, `./install.sh --apply`. With the wallpaper palette on, the new sizes apply at once and the
colours are made again from the new design.

## Another program

1. `mkdir -p stow/<program>/.config/<program>` and put its files there, laid out like `$HOME`.
2. Add its package to `packages/PKGBUILD`.
3. `./install.sh --apply`.

To give it shellf's colours as well, add a target to `THEME_TARGETS` in
`shellf/model/externalThemes.mjs`; the tests then name the two other places that must know about it.
