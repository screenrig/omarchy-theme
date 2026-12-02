# screenRIG for Omarchy

A complete desktop theme in the screenRIG brand register: slate ground, one
amber, Agave everywhere, and the agent itself living on your desktop.

![screenRIG desktop](preview.png)

## What it includes

| Layer | What you get |
| --- | --- |
| **Palette** | `colors.toml` and `shell.toml` from `screenrig.brand/v1`: ground `#2A3547`, surface `#3D4B5F`, well `#202A38`, ink `#D3D8E0`, amber `#F8B334`. Lines are the foreground at low alpha, never a grey. Amber marks focus and attention only. The ANSI hues the brand does not name are derived and measured at 4.4:1 or better on the ground. |
| **Windows** | Hard, quiet edges: a 2 px amber border on the focused window, surface tone on the rest, 4 px card radius. |
| **The agent** | `plugins/screenrig.agent`, a shell plugin. The logomark's face, alive, in place of the Omarchy menu button in the bar: it blinks, glances around, gets bored and dozes, falls asleep with the screensaver and smiles when you unlock. Left-click opens the Omarchy menu, right-click a terminal, as before. |
| **Screensaver** | When Omarchy's screensaver starts, the agent draws its own over it: the agent asleep and breathing above the time, drifting to a new spot every minute, now and then opening its eyes to look around. Omarchy still decides when it starts and ends. |
| **Sounds** | `sounds/screenrig`, a freedesktop sound theme in the family of the Player startup film and the operator panel: login and logout, lock and unlock, notification, warning, error, complete, capture, volume, device and power. The agent plays lock, unlock and notification sounds itself (respecting Do Not Disturb). See `sounds/README.md` for levels. |
| **Lock screen** | The stock lock takes the theme through `shell.toml`. `lock/ScreenRIG.qml` is an animated design for the Lock Screen Explorer plugin, where the agent watches the field as you type and shakes its head at a wrong password. |
| **Boot and login** | On Omarchy 4.6 and later, `splash/` puts the living mark in place of Omarchy's wordmark on its own boot splash, drive unlock prompt and login screen, and the mark asleep on the shutdown screen; under any other theme they keep Omarchy's logo. On older Omarchy, `plymouth/` and `sddm/screenrig` are full Plymouth and SDDM themes. Both are opt-in because they need root. |
| **Wallpapers** | Eight 4K plates: the agent as a desk object, a lobby wall of displays, a grid of screens, a kiosk at blue hour, a macro of the frame, an engineering drawing, the agent asleep, and the plain mark. |
| **Type** | Agave Nerd Font, the brand face, set system-wide while the theme is on. |
| **About** | The logomark as block art for `omarchy launch about`. |

## Install

```sh
git clone https://github.com/screenrig/omarchy-theme.git ~/.local/share/screenrig-omarchy-theme
~/.local/share/screenrig-omarchy-theme/install.sh
```

`install.sh` links the repository as the `screenrig` theme, installs the two
hooks below, and applies the theme. Add `--with-boot` to install the boot
splash and login screen too (it asks for sudo and rebuilds the boot image).

## Boot, unlock, login and shutdown on Omarchy 4.6

Omarchy 4.6 draws the boot splash and unlock prompt itself, with Quickshell in
the boot image (the `omarchy-splash` hook), and the login screen with the same
code under greetd. `sudo boot/install-boot.sh` adds to them without changing
Omarchy's files:

- `/etc/initcpio/install/screenrig-splash`, put right after `omarchy-splash`
  by `/etc/mkinitcpio.conf.d/zz-screenrig-splash.conf`, replaces only the
  splash's `Logo.qml` in the boot image.
- `/usr/local/lib/screenrig-splash/greeter`, which greetd's login screen
  command points at, runs Omarchy's own login screen from a copy of its UI
  with that `Logo.qml`. `omarchy-system-login` writes that command back to
  Omarchy's; run the installer again afterwards.
- `screenrig-shutdown-icon.path` keeps the sleeping mark as
  `/var/lib/omarchy/login/shutdown.png`, which Omarchy rewrites at every
  theme change and draws on the shutdown screen.

`Logo.qml` shows the mark only when the splash's accent is screenRIG amber, so
other themes get Omarchy's wordmark with no rebuild. Before replacing the logo,
the boot hook and the login screen check that Omarchy still uses it the way
`Logo.qml` supports (`splash/logo-fits`); after an Omarchy update that changes
that, they keep Omarchy's logo rather than risk the screen with the unlock
prompt on it, and should the mark itself ever fail to load, `Logo.qml` shows
Omarchy's wordmark in its place. The installer takes a Snapper snapshot first,
builds one boot image with the system's own configuration and checks it before
touching `/boot`, and prints the way out: `plymouth.enable=0` on the kernel
command line (E in the Limine menu) skips the splash and asks for the
passphrase as plain text. The desktop's startup cover, shown for a second or
two while the desktop loads, loads Omarchy's logo from Omarchy's own files and
keeps it.

Tested in a QEMU VM with a LUKS2 disk and the screen as the console: the boot
image built through mkinitcpio's drop-ins with the hook after
`omarchy-splash`; the mark animating above the unlock field; a wrong passphrase
and the right one, which unlocked the disk; a deliberately broken mark, which
showed Omarchy's wordmark with a working prompt; and `plymouth.enable=0` with a
broken `Logo.qml`, which asked for the passphrase as plain text and unlocked.

## Switching away

`hooks/screenrig-theme-sync` runs on every theme change. Switching to
screenRIG saves what it changes first: the screensaver and About art, the sound
theme, the font, and whether the Omarchy menu button was in the bar. Switching
to any other theme puts all of that back and turns the agent off; edits you
made to the bar in the meantime stay. `hooks/screenrig-login-sound` plays the
login sound when the desktop starts, only under this theme.

Remove everything with `omarchy theme set <another theme>`, then
`./install.sh --uninstall`, and `sudo boot/install-boot.sh --uninstall` if you
installed the boot screens.

## Agent settings

On the `screenrig.agent` entry in `~/.config/omarchy/shell.json`:

| Key | Default | Meaning |
| --- | --- | --- |
| `sounds` | `true` | Its sounds |
| `screensaver` | `true` | Draw the screenRIG screensaver |

From a terminal: `omarchy-shell screenrig.agent celebrate`, `sleep`, `wake`,
`play <sound>`, `screensaver true|false` (a preview).

## Rebuilding assets

- Boot and login images: `python3 boot/build-assets.py`, previews with
  `boot/render-previews.py`.
- Sounds: `python3 sounds/generate.py` (needs numpy and matplotlib).
- The agent's motion is `plugins/screenrig.agent/LogoCharacter.qml`, the same
  spring-driven character the screenRIG Omarchy plugin uses, with hooks for
  following, glancing, denying and sleeping on demand.

## Known limits

- The Lock Screen Explorer plugin's custom designs fall back to its Card
  design in the version this was built against, so the theme installs
  `ScreenRIG.qml` but does not select it.
- The Plymouth splash (older Omarchy) has only been checked as mockups;
  Plymouth runs at boot.
