# screenRIG for Omarchy

A complete desktop theme in the screenRIG brand register: slate ground, one
amber, Agave everywhere, and the agent itself living on your desktop.

![screenRIG desktop](preview.png)

## What it includes

| Layer | What you get |
| --- | --- |
| **Palette** | `colors.toml` and `shell.toml` from `screenrig.brand/v1`: ground `#2A3547`, surface `#3D4B5F`, well `#202A38`, ink `#D3D8E0`, amber `#F8B334`. App windows (terminals, editors, homeplane) sit on `#19212C`, darker than the ground; the bar, menus and notifications keep the ground. Lines are the foreground at low alpha, never a grey. Amber marks focus and attention only. The ANSI hues the brand does not name are derived and measured at 5.5:1 or better on the window background. |
| **Windows** | Hard, quiet edges: a 2 px amber border on the focused window, surface tone on the rest, 4 px card radius. |
| **The agent** | `plugins/screenrig.agent`, a shell plugin. The logomark's face, alive, in place of the Omarchy menu button in the bar: it blinks, glances around, gets bored and dozes, falls asleep with the screensaver and smiles when you unlock. Left-click opens the Omarchy menu, right-click a terminal, as before. |
| **Screensaver** | When Omarchy's screensaver starts, the agent draws its own over it: the agent asleep and breathing above the time, drifting to a new spot every minute, now and then opening its eyes to look around. Omarchy still decides when it starts and ends. |
| **Sounds** | `sounds/screenrig`, a freedesktop sound theme in the family of the Player startup film and the operator panel: login and logout, lock and unlock, notification, warning, error, complete, capture, volume, device and power. The agent plays lock, unlock and notification sounds itself (respecting Do Not Disturb). See `sounds/README.md` for levels. |
| **Lock screen** | The stock lock takes the theme through `shell.toml`. `lock/ScreenRIG.qml` is an animated design for the Lock Screen Explorer plugin, where the agent watches the field as you type and shakes its head at a wrong password. |
| **Boot and login** | On Omarchy 4.6 and later, `splash/` puts the living mark in place of Omarchy's wordmark on its login screen and the mark asleep on the shutdown screen; with `--with-boot-splash`, on the boot splash, drive unlock prompt and the desktop's startup cover too. Under any other theme they keep Omarchy's logo. On older Omarchy, `plymouth/` and `sddm/screenrig` are full Plymouth and SDDM themes. Both are opt-in because they need root. |
| **Wallpapers** | Eight 4K plates: the agent as a desk object, a lobby wall of displays, a grid of screens, a kiosk at blue hour, a macro of the frame, an engineering drawing, the agent asleep, and the plain mark. |
| **Type** | Agave Nerd Font, the brand face, set system-wide while the theme is on. |
| **About** | The logomark as block art for `omarchy launch about`. |

## Install

```sh
git clone https://github.com/screenrig/omarchy-theme.git ~/.local/share/screenrig-omarchy-theme
~/.local/share/screenrig-omarchy-theme/install.sh
```

`install.sh` links the repository as the `screenrig` theme, installs the two
hooks below, and applies the theme. Add `--with-boot` to run
`boot/install-boot.sh` too (it asks for sudo): the login and shutdown screens
on Omarchy 4.6, with the boot splash a separate choice (below), and the
Plymouth and SDDM themes on older Omarchy.

## Boot, unlock, login and shutdown on Omarchy 4.6

Omarchy 4.6 draws the boot splash and unlock prompt itself, with Quickshell in
the boot image (the `omarchy-splash` hook), and the login screen with the same
code under greetd. `sudo boot/install-boot.sh` adds to them without changing
Omarchy's files. By default it installs only what lives outside the boot image:

- `/usr/local/lib/screenrig-splash/greeter`, which greetd's login screen
  command points at, runs Omarchy's own login screen from a copy of its UI
  with screenRIG's `Logo.qml`. `omarchy-system-login` writes that command back
  to Omarchy's; run the installer again afterwards.
- `screenrig-shutdown-icon.path` keeps the sleeping mark as
  `/var/lib/omarchy/login/shutdown.png`, which Omarchy rewrites at every
  theme change and draws on the shutdown screen.

The boot splash and drive unlock prompt live in the boot image, which every
kernel update rebuilds. Should they ever fail to come up, the machine needs
its keyboard to boot (below); everything else falls back to Omarchy's own and
leaves the machine booting. So they are opt-in: `--with-boot-splash` adds them,
with the desktop's startup cover, which carries the boot splash's picture on
to the desktop, and `--without-boot-splash` takes them out again, rebuilding
the boot images as Omarchy's own. The choice is kept: a later run with neither
option installs what the last one chose.

- `/etc/initcpio/install/screenrig-splash`, put right after `omarchy-splash`
  by `/etc/mkinitcpio.conf.d/zz-screenrig-splash.conf`, replaces only the
  splash's `Logo.qml` in the boot image.
- `/usr/local/lib/screenrig-splash/bin/omarchy-launch-shell` covers the
  desktop's startup cover, the boot splash's look that Omarchy holds for a
  second or two after login while the shell loads. Hyprland starts Omarchy's
  launcher by that name once its config has loaded, with Omarchy's own bin
  directory first on PATH. The theme's `hyprland.lua`, which Omarchy loads
  after setting that order and only while the screenRIG theme is current, puts
  the wrapper's directory, which holds nothing else, ahead of it; should
  anything there fail, PATH stays as Omarchy set it. As a session starts under
  the theme, the wrapper runs a copy of Omarchy's launcher, made by
  `splash/cover-launcher`, in which one line differs: the cover, and nothing
  else, sees an `OMARCHY_PATH` that is Omarchy's tree as links except for the
  splash UI, whose `Logo.qml` is `CoverLogo.qml`. The cover itself is
  Omarchy's, run from its own place, and the shell starts exactly as before.
  At any other launch (a restarted shell, another theme), or when the copy
  cannot be made as intended, the wrapper runs Omarchy's launcher unchanged
  and says why in the journal (`journalctl -t screenrig-splash`). The installer
  makes the copy once first and leaves the wrapper out if it cannot. It takes
  effect at the next login, or at once after `omarchy-theme-refresh`.

`Logo.qml` shows the mark only when the splash's accent is screenRIG amber, so
other themes get Omarchy's wordmark with no rebuild. Before replacing the logo,
the boot hook and the login screen check that Omarchy still uses it the way
`Logo.qml` supports (`splash/logo-fits`); after an Omarchy update that changes
that, they keep Omarchy's logo rather than risk the screen with the unlock
prompt on it, and should the mark itself ever fail to load, `Logo.qml` shows
Omarchy's wordmark in its place. The installer takes a Snapper snapshot first.
With the boot splash, it builds one boot image with the system's own
configuration and checks it before touching `/boot`, and prints the way out:
`plymouth.enable=0` on the kernel command line (E in the Limine menu) skips the
splash and asks for the passphrase as plain text. The startup cover's mark is made awake, as it takes
over from the boot splash or the login screen, where the mark is awake
already. In the test render below, at scale 1, it stood within a pixel of where
the boot splash draws it.

Tested in a QEMU VM with a LUKS2 disk and the screen as the console: the boot
image built through mkinitcpio's drop-ins with the hook after
`omarchy-splash`; the mark animating above the unlock field; a wrong passphrase
and the right one, which unlocked the disk; a deliberately broken mark, which
showed Omarchy's wordmark with a working prompt; and `plymouth.enable=0` with a
broken `Logo.qml`, which asked for the passphrase as plain text and unlocked.

The startup cover was tested apart from that. The wrapper and `cover-launcher`
ran against Omarchy 4.6.0-rc2's own launcher and cover, with stand-ins for
Quickshell, `systemd-cat` and `hyprctl`: the cover received the copy of the
tree and the shell Omarchy's own path, and each case that must fall back did
(a restarted shell, another theme, a missing file, a launcher or cover that
starts or loads its logo differently, an unwritable runtime directory, no
launcher at all). The cover's drawing code, taken from 4.6.0-rc2 as it is, was
rendered in a headless compositor through that copy, kept outside the cover's
own directory as it is on a real machine: the mark awake from the first frame,
within a pixel of where the boot splash draws it, and Omarchy's wordmark under
another accent. On a laptop running 4.6.0-rc2, Omarchy's own cover, started
through Hyprland with the copy, showed the mark, with no errors in its log.
The theme's PATH change ran under Lua 5.4 and LuaJIT with a stand-in for
Hyprland: the wrapper's directory first and Omarchy's bin directory second,
whatever PATH and `OMARCHY_PATH` were, and no change at all when the wrapper is
missing or Hyprland refuses the change.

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
- Shutdown icon (`splash/shutdown.png`): `boot/build-shutdown-icon`. Omarchy
  draws it at its own size on black, so it is drawn on black too.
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
