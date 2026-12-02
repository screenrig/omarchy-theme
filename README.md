# screenRIG for Omarchy

A complete desktop theme in the screenRIG brand register: slate ground, one
amber, Agave everywhere, and the agent itself living on your desktop.

![screenRIG desktop](preview.png)

## What it includes

| Layer | What you get |
| --- | --- |
| **Palette** | `colors.toml` and `shell.toml` from `screenrig.brand/v1`: ground `#2A3547`, surface `#3D4B5F`, well `#202A38`, ink `#D3D8E0`, amber `#F8B334`. Lines are the foreground at low alpha, never a grey. Amber marks focus and attention only. The ANSI hues the brand does not name are derived and measured at 4.4:1 or better on the ground. |
| **Windows** | Hard, quiet edges: a 2 px amber border on the focused window, surface tone on the rest, 4 px card radius. |
| **The agent** | `plugins/screenrig.agent`, a shell plugin. The logomark's face, alive, on the desktop layer in the bottom-right corner (under every window). It looks at the window that takes focus or opens, glances up at notifications, blinks, gets bored, yawns, dozes, and smiles when you click it. Its head also replaces the Omarchy menu button in the bar: left-click opens the menu as before, right-click shows or hides the agent. |
| **Screensaver** | When Omarchy's screensaver starts, the agent draws its own over it: the agent asleep and breathing above the time, drifting to a new spot every minute, now and then opening its eyes to look around. Omarchy still decides when it starts and ends. |
| **Sounds** | `sounds/screenrig`, a freedesktop sound theme in the family of the Player startup film and the operator panel: login and logout, lock and unlock, notification, warning, error, complete, capture, volume, device and power. The agent plays lock, unlock and notification sounds itself (respecting Do Not Disturb). See `sounds/README.md` for levels. |
| **Lock screen** | The stock lock takes the theme through `shell.toml`. `lock/ScreenRIG.qml` is an animated design for the Lock Screen Explorer plugin, where the agent watches the field as you type and shakes its head at a wrong password. |
| **Boot and login** | `plymouth/`: the agent wakes on the boot splash, looks down at the disk password field, and closes its eyes for restart and shutdown. `sddm/screenrig`: a login screen with the wordmark, a large Agave clock and the agent in the corner. Both are opt-in because they need root. |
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
| `shown` | `true` | The agent on the desktop |
| `sounds` | `true` | Its sounds |
| `size` | `96` | Head width in pixels, before font scaling |
| `layer` | `"desktop"` | `"above"` puts it over windows |
| `screensaver` | `true` | Draw the screenRIG screensaver |

From a terminal: `omarchy-shell screenrig.agent celebrate`, `sleep`, `wake`,
`toggle`, `play <sound>`, `screensaver true|false` (a preview).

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
- The boot splash script has only been checked as mockups; Plymouth runs at
  boot.
