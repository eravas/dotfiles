# Set up as root

What the desktop needs outside your home. `install.sh --apply` enables the services below, asking
before each; `--remove` disables only the ones it enabled. The list is fixed in `install.sh`: this
table explains it and is never executed.

```system-items
greetd | systemctl is-enabled --quiet greetd.service | sudo systemctl enable greetd.service | sudo systemctl disable greetd.service | the login manager: shows shellf's greeter on tty1 and starts your session
networkmanager | systemctl is-enabled --quiet NetworkManager.service | sudo systemctl enable --now NetworkManager.service | sudo systemctl disable --now NetworkManager.service | the network, and the bar's network tile
bluetooth | systemctl is-enabled --quiet bluetooth.service | sudo systemctl enable --now bluetooth.service | sudo systemctl disable --now bluetooth.service | Bluetooth, and the bar's tile for it
power-profiles | systemctl is-enabled --quiet power-profiles-daemon.service | sudo systemctl enable --now power-profiles-daemon.service | sudo systemctl disable --now power-profiles-daemon.service | power saver, balanced and performance in the battery panel
```

UPower, UDisks2 and PipeWire need nothing: they start on demand or are enabled by their packages.

## The login screen

Try it before you rely on it. On a spare console (`Ctrl+Alt+F3`), logged in as yourself:

```sh
cage -s -- qs -p /usr/share/shellf/greeter.qml
```

This is a preview: it draws the real login screen but logs nobody in. `Ctrl+Q` leaves.

Then write `/etc/greetd/config.toml`:

```toml
[terminal]
vt = 1

[default_session]
command = "cage -s -- qs -p /usr/share/shellf/greeter.qml"
user = "greeter"
```

- Keep `-s`: it lets you switch to another console with `Ctrl+Alt+F3` if anything goes wrong.
- For its messages in the journal, put `systemd-cat -t shellf-greeter --` before `cage`.
- If another login manager is enabled (`ly`, `sddm`…), disable it first.
- greetd is enabled but not started: starting it would end the session you are in. Reboot.

The greeter takes its theme, colours and wallpaper from `/var/cache/shellf-greeter`, which the
installer creates and your session keeps up to date.

**A laptop whose own screen is broken or off:** `cage -s -m last -- …` uses the external one, and
`video=eDP-1:d` on the kernel command line turns the internal one off.

## Optional

**More time to lock before sleep.** The default five seconds are enough for the four that locking may
take. On a very slow disk, in `/etc/systemd/logind.conf.d/10-sleep-delay.conf`:

```ini
[Login]
InhibitDelayMaxSec=8
```
