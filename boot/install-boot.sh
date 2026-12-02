#!/bin/bash
# Install the screenRIG boot splash and login screen.
#
#   sudo boot/install-boot.sh             install, or reinstall (idempotent)
#   sudo boot/install-boot.sh --uninstall back to Omarchy's own
#
# Omarchy 4.6 and later draw the boot splash, the drive unlock prompt and the
# login screen themselves (the omarchy-splash initramfs hook, and greetd's
# Quickshell greeter), in the theme's colors. There this puts the living
# screenRIG mark in place of Omarchy's wordmark (splash/), and the mark asleep
# on the shutdown screen. Under any theme but screenRIG they keep Omarchy's
# own logo, so switching themes needs no rebuild.
#
# Older Omarchy draws them with Plymouth and SDDM; there this installs the
# screenRIG themes for those (plymouth/, sddm/).
#
# Either way the boot image is rebuilt (limine-mkinitcpio when present, else
# mkinitcpio -P), and nothing in Omarchy's own directories is changed.

set -euo pipefail

src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

if (( EUID != 0 )); then
  echo "Run with sudo: sudo $0 ${*}" >&2
  exit 1
fi

rebuild_initramfs() {
  if command -v limine-mkinitcpio >/dev/null 2>&1; then
    limine-mkinitcpio
  else
    /usr/bin/mkinitcpio -P
  fi
}

# Omarchy 4.6's own boot splash and login screen.
omarchy_splash() {
  [[ -f /etc/initcpio/install/omarchy-splash && -f /usr/share/omarchy/default/splash/ui/Logo.qml ]]
}

#------------------------------------------------------------------ Omarchy 4.6+

share=/usr/local/share/screenrig-splash
lib=/usr/local/lib/screenrig-splash
hook=/etc/initcpio/install/screenrig-splash
dropin=/etc/mkinitcpio.conf.d/zz-screenrig-splash.conf
units=(screenrig-shutdown-icon.path screenrig-shutdown-icon.service)
greetd_conf=/etc/greetd/config.toml
stock_greeter=/usr/share/omarchy/default/splash/greeter

# A snapshot to boot back into from the Limine menu, with the boot image as it
# was, should the new one not come up.
snapshot() {
  if command -v snapper >/dev/null 2>&1 && snapper -c root list >/dev/null 2>&1; then
    snapper -c root create --description "Before the screenRIG boot splash" && echo "Snapshot taken: boot it from the Limine menu if the next boot fails."
  fi
}

splash_install() {
  local f
  for f in Logo.qml ScreenrigMark.qml shutdown.png greeter shutdown-icon logo-fits initcpio-install mkinitcpio.conf "${units[@]}"; do
    [[ -f $src/splash/$f ]] || { echo "Missing $src/splash/$f" >&2; exit 1; }
  done

  snapshot

  install -d -m 0755 "$share" "$lib"
  install -m 0644 "$src/splash/Logo.qml" "$src/splash/ScreenrigMark.qml" "$src/splash/shutdown.png" "$share/"
  install -m 0755 "$src/splash/greeter" "$src/splash/shutdown-icon" "$src/splash/logo-fits" "$lib/"
  "$lib/logo-fits" || echo "Omarchy's splash draws its logo in a way this version does not support; the boot splash and login screen keep Omarchy's logo." >&2
  install -m 0644 "$src/splash/initcpio-install" "$hook"
  install -m 0644 "$src/splash/mkinitcpio.conf" "$dropin"
  for f in "${units[@]}"; do
    install -m 0644 "$src/splash/$f" "/etc/systemd/system/$f"
  done
  systemctl daemon-reload
  systemctl enable --now screenrig-shutdown-icon.path
  "$lib/shutdown-icon"

  # The login screen: greetd's greeter command, which omarchy-system-login
  # writes, pointed at the wrapper. Running omarchy-system-login again puts
  # Omarchy's back; run this again to return.
  if [[ -f $greetd_conf ]] && grep -q "^command = \"$stock_greeter[ \"]" "$greetd_conf"; then
    sed -i "s|^command = \"$stock_greeter\([ \"]\)|command = \"$lib/greeter\1|" "$greetd_conf"
    echo "Login screen: greetd now runs $lib/greeter."
  elif [[ -f $greetd_conf ]] && grep -q "^command = \"$lib/greeter[ \"]" "$greetd_conf"; then
    echo "Login screen: already screenRIG's."
  else
    echo "Login screen: $greetd_conf has no Omarchy greeter command to replace; left as it is."
  fi

  local stamp
  stamp=$(mktemp)
  rebuild_initramfs

  # The new images carry the screenRIG logo.
  local image found=0
  while IFS= read -r -d '' image; do
    if lsinitcpio -l "$image" 2>/dev/null | grep -q 'usr/lib/omarchy-splash/ui/ScreenrigMark.qml'; then
      echo "Boot image with the screenRIG mark: $image"
      found=1
    fi
  done < <(find /boot -type f -name 'initramfs*' -newer "$stamp" -print0 2>/dev/null)
  rm -f "$stamp"
  (( found )) || echo "No rebuilt boot image under /boot carries the screenRIG mark; check HOOKS for omarchy-splash." >&2
  echo "screenRIG boot splash, unlock prompt, login and shutdown screens installed."
}

splash_uninstall() {
  local f accent
  systemctl disable --now screenrig-shutdown-icon.path 2>/dev/null || true
  for f in "${units[@]}"; do
    rm -f "/etc/systemd/system/$f"
  done
  systemctl daemon-reload

  if [[ -f $greetd_conf ]]; then
    sed -i "s|^command = \"$lib/greeter\([ \"]\)|command = \"$stock_greeter\1|" "$greetd_conf"
  fi

  # Omarchy's own shutdown icon again, in the current accent.
  accent=$(sed -n 's/^accent=#\([0-9a-fA-F]\{6\}\)$/\1/p' /var/lib/omarchy/login/colors 2>/dev/null | head -n 1)
  if [[ -n $accent ]] && cmp -s "$share/shutdown.png" /var/lib/omarchy/login/shutdown.png 2>/dev/null; then
    omarchy-theme-set-splash-icon "$accent" /var/lib/omarchy/login/shutdown.png || true
  fi

  rm -f "$hook" "$dropin"
  rm -rf "$share" "$lib"
  rebuild_initramfs
  echo "screenRIG boot splash and login screen removed; Omarchy's are back."
}

#------------------------------------------------------------- Plymouth + SDDM

plymouth_dir=/usr/share/plymouth/themes/screenrig
sddm_dir=/usr/share/sddm/themes/screenrig
# Sorts after 10-theme.conf and 99-omarchy-login.conf, which both say
# [Theme] Current=omarchy, so this one wins; deleting it restores theirs.
sddm_conf=/etc/sddm.conf.d/99-screenrig-theme.conf

# Replace $2 with a fresh root-owned copy of directory $1 (atomic swap).
publish_dir() {
  local from=$1 to=$2 stage
  stage=$(mktemp -d "${to}.new.XXXXXXXX")
  cp -r --no-preserve=ownership,mode -- "$from"/. "$stage"/
  chown -R 0:0 -- "$stage"
  find "$stage" -type d -exec chmod 0755 {} +
  find "$stage" -type f -exec chmod 0644 {} +
  rm -rf -- "$to"
  mv -T -- "$stage" "$to"
}

plymouth_install() {
  local f
  for f in screenrig.plymouth screenrig.script eyes1x-0.png eyes2x-closed.png entry1x.png; do
    [[ -f $src/plymouth/$f ]] || { echo "Missing $src/plymouth/$f (run boot/build-assets.py)" >&2; exit 1; }
  done
  for f in Main.qml theme.conf metadata.desktop wordmark.png fonts/agave-regular.ttf; do
    [[ -f $src/sddm/screenrig/$f ]] || { echo "Missing $src/sddm/screenrig/$f" >&2; exit 1; }
  done

  # Plymouth: only the theme's own files (no build scripts), stale frames dropped.
  local stage
  stage=$(mktemp -d)
  cp -- "$src"/plymouth/screenrig.plymouth "$src"/plymouth/screenrig.script "$src"/plymouth/*.png "$stage"/
  publish_dir "$stage" "$plymouth_dir"
  rm -rf -- "$stage"
  publish_dir "$src/sddm/screenrig" "$sddm_dir"

  command install -o 0 -g 0 -m 0644 /dev/stdin "$sddm_conf" <<'EOF'
# Installed by screenRIG omarchy-theme boot/install-boot.sh; remove to revert.
[Theme]
Current=screenrig
EOF

  plymouth-set-default-theme screenrig
  rebuild_initramfs
  echo "screenRIG Plymouth theme set and initramfs rebuilt; SDDM theme: screenrig."
}

plymouth_uninstall() {
  rm -f -- "$sddm_conf"
  rm -rf -- "$sddm_dir"
  if [[ -d /usr/share/plymouth/themes/omarchy ]]; then
    plymouth-set-default-theme omarchy
  else
    echo "Omarchy's Plymouth theme is missing; run: omarchy plymouth reset" >&2
  fi
  rm -rf -- "$plymouth_dir"
  rebuild_initramfs
  echo "screenRIG boot and login themes removed; Omarchy's are active again."
}

case "${1:-}" in
  "") if omarchy_splash; then splash_install; else plymouth_install; fi ;;
  --uninstall) if omarchy_splash; then splash_uninstall; else plymouth_uninstall; fi ;;
  *) echo "Usage: sudo $0 [--uninstall]" >&2; exit 1 ;;
esac
