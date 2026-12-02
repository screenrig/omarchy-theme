#!/bin/bash
# Install the screenRIG theme for Omarchy.
#
#   ./install.sh               theme, agent, lock screen, sounds, screensaver
#   ./install.sh --with-boot   also boot/install-boot.sh (sudo): the login and
#                              shutdown screens on Omarchy 4.6, Plymouth and SDDM before
#   ./install.sh --uninstall   switch away first, then run this to remove it
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
themes="$HOME/.config/omarchy/themes"
hooks="$HOME/.config/omarchy/hooks"

if [[ ${1:-} == --uninstall ]]; then
  if [[ $(tr '[:upper:]' '[:lower:]' < "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null) == screenrig ]]; then
    echo "Switch to another theme first (omarchy theme set <name>); that restores your settings." >&2
    exit 1
  fi
  rm -f "$themes/screenrig" "$hooks/theme-set.d/screenrig-theme-sync" "$hooks/post-boot.d/screenrig-login-sound" \
    "$HOME/.config/omarchy/plugins/screenrig.agent" "$HOME/.config/omarchy/lock-designs/ScreenRIG.qml" \
    "$HOME/.local/share/sounds/screenrig"
  echo "Removed. Run 'sudo $repo/boot/install-boot.sh --uninstall' too if you installed the boot screens."
  exit 0
fi

mkdir -p "$themes" "$hooks/theme-set.d" "$hooks/post-boot.d" "$HOME/.local/share/fonts"

# The theme folder is this repository, linked so updates arrive with git pull.
ln -sfn "$repo" "$themes/screenrig"
ln -sfn "$repo/hooks/screenrig-theme-sync" "$hooks/theme-set.d/screenrig-theme-sync"
ln -sfn "$repo/hooks/screenrig-login-sound" "$hooks/post-boot.d/screenrig-login-sound"

# Agave, the brand face, if the system lacks it.
if ! fc-list | grep -q "Agave Nerd Font"; then
  cp "$repo/assets/fonts/"*.ttf "$HOME/.local/share/fonts/"
  fc-cache -f >/dev/null
fi

if [[ ${1:-} == --with-boot ]]; then
  sudo "$repo/boot/install-boot.sh"
fi

omarchy theme set screenrig
echo "screenRIG is on. Switch to any other theme to put your previous settings back."
