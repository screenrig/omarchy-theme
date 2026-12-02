#!/bin/bash
# Install the screenRIG boot splash (Plymouth) and login screen (SDDM).
#
#   sudo boot/install-boot.sh             install, or reinstall (idempotent)
#   sudo boot/install-boot.sh --uninstall back to Omarchy's own themes
#
# Mirrors omarchy-plymouth-set: files are published root-owned 0644 into a
# fixed theme directory, the default theme is set with
# plymouth-set-default-theme, and the initramfs is rebuilt with
# limine-mkinitcpio when present, else mkinitcpio -P.
#
# This never touches Omarchy's own theme directories
# (/usr/share/plymouth/themes/omarchy, /usr/share/sddm/themes/omarchy), so
# uninstalling only has to point Plymouth and SDDM back at them. Note that
# `omarchy plymouth set` / the Plymouth switcher sets the default back to
# omarchy; rerun this script afterwards to return to screenRIG.

set -euo pipefail

src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
plymouth_dir=/usr/share/plymouth/themes/screenrig
sddm_dir=/usr/share/sddm/themes/screenrig
# Sorts after 10-theme.conf and 99-omarchy-login.conf, which both say
# [Theme] Current=omarchy, so this one wins; deleting it restores theirs.
sddm_conf=/etc/sddm.conf.d/99-screenrig-theme.conf

if (( EUID != 0 )); then
  echo "Run with sudo: sudo $0 ${*}" >&2
  exit 1
fi

rebuild_initramfs() {
  if command -v limine-mkinitcpio >/dev/null 2>&1; then
    limine-mkinitcpio
  else
    mkinitcpio -P
  fi
}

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

uninstall() {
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
  echo "To also refresh Omarchy's own files from the package, run as your user: omarchy plymouth reset"
}

do_install() {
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

case "${1:-}" in
  "") do_install ;;
  --uninstall) uninstall ;;
  *) echo "Usage: sudo $0 [--uninstall]" >&2; exit 1 ;;
esac
