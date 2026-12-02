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
# Ahead of Omarchy's /usr/bin/omarchy-launch-shell on PATH (splash/omarchy-launch-shell).
wrapper=/usr/local/bin/omarchy-launch-shell
wrapper_mark="# screenRIG theme for Omarchy: installed as /usr/local/bin/omarchy-launch-shell"
stock_launcher=/usr/bin/omarchy-launch-shell

# A snapshot of the system as it was, before anything here changes it.
snapshot() {
  if command -v snapper >/dev/null 2>&1 && snapper -c root list >/dev/null 2>&1; then
    snapper -c root create --description "Before the screenRIG boot splash" && echo "Snapper snapshot taken: \"Before the screenRIG boot splash\"."
  fi
}

splash_install() {
  local f
  for f in Logo.qml CoverLogo.qml ScreenrigMark.qml shutdown.png greeter shutdown-icon logo-fits cover-launcher omarchy-launch-shell initcpio-install mkinitcpio.conf "${units[@]}"; do
    [[ -f $src/splash/$f ]] || { echo "Missing $src/splash/$f" >&2; exit 1; }
  done

  snapshot

  install -d -m 0755 "$share" "$lib"
  install -m 0644 "$src/splash/Logo.qml" "$src/splash/CoverLogo.qml" "$src/splash/ScreenrigMark.qml" "$src/splash/shutdown.png" "$share/"
  install -m 0755 "$src/splash/greeter" "$src/splash/shutdown-icon" "$src/splash/logo-fits" "$src/splash/cover-launcher" "$lib/"
  if ! "$lib/logo-fits"; then
    cover_uninstall
    rm -rf "$share" "$lib"
    echo "Omarchy's splash draws its logo in a way this version does not support; nothing was installed." >&2
    exit 1
  fi
  install -m 0644 "$src/splash/initcpio-install" "$hook"
  install -m 0644 "$src/splash/mkinitcpio.conf" "$dropin"

  # One image built first with the system's own configuration, as
  # limine-mkinitcpio will build them, and looked into, before any boot image
  # is touched. If the screenRIG logo isn't in it, the hook comes out again.
  local kver staged log=/tmp/screenrig-splash-build.log
  kver=$(uname -r)
  [[ -d /usr/lib/modules/$kver ]] || kver=$(ls -1 /usr/lib/modules | sort -V | tail -n 1)
  staged=$(mktemp --suffix=.img)
  if ! /usr/bin/mkinitcpio -k "$kver" -g "$staged" >"$log" 2>&1 ||
    ! lsinitcpio -l "$staged" 2>/dev/null | grep -q 'usr/lib/omarchy-splash/ui/ScreenrigMark.qml'; then
    rm -f "$staged" "$hook" "$dropin"
    cover_uninstall
    rm -rf "$share" "$lib"
    echo "A test build of the boot image did not carry the screenRIG logo (see $log). Nothing was changed." >&2
    exit 1
  fi
  rm -f "$staged"
  echo "Test build of the boot image: the screenRIG logo is in it."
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

  cover_install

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
  escape_hatch
}

# The desktop's startup cover: Omarchy's launcher, shadowed on PATH by
# screenRIG's (splash/omarchy-launch-shell), which runs a copy of it whose
# cover shows the mark (splash/cover-launcher). That copy is made once here
# first, from the installed Omarchy; if it cannot be, the wrapper stays out
# and the cover keeps Omarchy's logo. Nothing else depends on this step.
cover_install() {
  local trial problem
  if [[ -e $wrapper ]] && ! grep -qF "$wrapper_mark" "$wrapper"; then
    echo "Startup cover: $wrapper is not screenRIG's; left as it is, and the cover keeps Omarchy's logo."
    return 0
  fi
  trial=$(mktemp -d)
  if problem=$(OMARCHY_PATH=/usr/share/omarchy "$lib/cover-launcher" "$trial/screenrig-cover" "$stock_launcher" 2>&1); then
    install -m 0755 "$src/splash/omarchy-launch-shell" "$wrapper"
    echo "Startup cover: $wrapper runs Omarchy's launcher with the screenRIG mark on the startup cover."
    hyprland_launcher
  else
    rm -f "$wrapper"
    echo "Startup cover: ${problem:-cover-launcher failed}. It keeps Omarchy's logo."
  fi
  rm -rf "$trial"
}

# Hyprland starts the launcher by name, on its own PATH: which one that finds.
hyprland_launcher() {
  local pid path found
  pid=$(pgrep -o -x -u "${SUDO_USER:-root}" Hyprland 2>/dev/null) || return 0
  path=$(tr '\0' '\n' <"/proc/$pid/environ" 2>/dev/null | sed -n 's/^PATH=//p') || true
  [[ -n $path ]] || return 0
  found=$(PATH=$path type -P omarchy-launch-shell) || true
  if [[ $found -ef $wrapper ]]; then
    echo "  Hyprland's PATH finds it ahead of Omarchy's."
  else
    echo "  Hyprland's PATH finds ${found:-no omarchy-launch-shell} first, so the cover keeps Omarchy's logo." >&2
  fi
}

cover_uninstall() {
  if [[ -e $wrapper ]] && grep -qF "$wrapper_mark" "$wrapper"; then
    rm -f "$wrapper"
  fi
}

# Should the unlock prompt ever not show, Omarchy's switch for a text console
# skips the splash: the passphrase is asked as plain text instead.
escape_hatch() {
  local conf editor=yes
  for conf in /boot/limine.conf /boot/limine/limine.conf /boot/EFI/limine/limine.conf /boot/EFI/BOOT/limine.conf; do
    [[ -f $conf ]] || continue
    grep -Eqi '^[[:space:]]*editor_enabled:[[:space:]]*(no|false)' "$conf" && editor=no
  done
  echo
  if [[ $editor == yes ]]; then
    echo "If the unlock prompt ever does not show: in the Limine menu, select the entry, press E,"
    echo "add plymouth.enable=0 to the kernel command line and press F10. That boots with a plain"
    echo "text passphrase prompt. Then: sudo $0 --uninstall"
  else
    echo "Limine's entry editor is off (editor_enabled: no), so plymouth.enable=0 cannot be added"
    echo "at boot. Keep a way to boot this machine otherwise (a USB stick) before rebooting."
  fi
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

  # The wrapper before what it runs.
  cover_uninstall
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
