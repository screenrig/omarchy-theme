#!/bin/bash
# Install the screenRIG login screen, shutdown screen and, if asked, boot splash.
#
#   sudo boot/install-boot.sh                       install, or reinstall
#   sudo boot/install-boot.sh --with-boot-splash    also the boot splash
#   sudo boot/install-boot.sh --without-boot-splash take the boot splash out
#   sudo boot/install-boot.sh --uninstall           back to Omarchy's own
#
# Omarchy 4.6 and later draw the boot splash, the drive unlock prompt and the
# login screen themselves (the omarchy-splash initramfs hook, and greetd's
# Quickshell greeter), in the theme's colors. There this puts the living
# screenRIG mark in place of Omarchy's wordmark on the login screen
# (splash/), and the mark asleep on the shutdown screen. Under any theme but
# screenRIG they keep Omarchy's own logo.
#
# The boot splash and drive unlock prompt live in the boot image, which every
# kernel update rebuilds, so they are opt-in: --with-boot-splash adds the
# screenRIG hook to the boot image, and the mark to the desktop's startup
# cover, which carries on the boot splash's picture. The choice is kept: a
# later run without either option installs what the last one chose.
#
# Older Omarchy draws them with Plymouth and SDDM; there this installs the
# screenRIG themes for those (plymouth/, sddm/) and rebuilds the boot image.
#
# Boot images are rebuilt with limine-mkinitcpio when present, else
# mkinitcpio -P, and nothing in Omarchy's own directories is changed.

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

# Whether a boot image carries the screenRIG mark: an initramfs, or a unified
# kernel image (.efi) with one inside. The whole listing is read before it is
# searched, so a match never cuts lsinitcpio short.
carries_mark() {
  local image=$1 initrd listing=""
  if [[ $image == *.efi ]]; then
    command -v objcopy >/dev/null 2>&1 || return 1
    initrd=$(mktemp)
    if objcopy -O binary --only-section=.initrd "$image" "$initrd" 2>/dev/null; then
      listing=$(lsinitcpio -l "$initrd" 2>/dev/null) || true
    fi
    rm -f "$initrd"
  else
    listing=$(lsinitcpio -l "$image" 2>/dev/null) || true
  fi
  [[ $listing == *usr/lib/omarchy-splash/ui/ScreenrigMark.qml* ]]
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
# Present while the boot splash is chosen (--with-boot-splash), so that later
# runs without an option keep it.
boot_choice=$lib/with-boot-splash
greetd_conf=/etc/greetd/config.toml
stock_greeter=/usr/share/omarchy/default/splash/greeter
# The startup cover's launcher (splash/omarchy-launch-shell), alone in a
# directory that the screenRIG theme's hyprland.lua puts ahead of Omarchy's bin
# directory on Hyprland's PATH. Earlier versions put it in /usr/local/bin,
# which Omarchy's PATH never reaches first; that copy is removed.
wrapper=$lib/bin/omarchy-launch-shell
old_wrapper=/usr/local/bin/omarchy-launch-shell
wrapper_mark="# screenRIG theme for Omarchy: installed as"
stock_launcher=/usr/bin/omarchy-launch-shell

# A snapshot of the system as it was, before anything here changes it.
snapshot() {
  if command -v snapper >/dev/null 2>&1 && snapper -c root list >/dev/null 2>&1; then
    snapper -c root create --description "$1" && echo "Snapper snapshot taken: \"$1\"."
  fi
}

# The boot images under /boot, initramfs files and unified kernel images,
# that carry the screenRIG mark. All of them are looked at, not only those a
# rebuild wrote: limine-mkinitcpio leaves an image that came out the same.
images_with_mark() {
  local image
  while IFS= read -r -d '' image; do
    carries_mark "$image" && printf '%s\n' "$image"
  done < <(find /boot -type f \( -name 'initramfs*' -o -name '*.efi' \) -print0 2>/dev/null)
  return 0
}

# Build with the candidate hook, artwork and drop-in before replacing any
# installed files. mkinitcpio reads the other drop-ins in its usual order.
test_boot_splash() (
  local trial f kver log
  trial=$(mktemp -d /tmp/screenrig-splash.XXXXXXXX)
  trap 'rm -rf "$trial"' EXIT
  ln -s /etc/mkinitcpio.conf "$trial/mkinitcpio.conf"
  mkdir "$trial/mkinitcpio.conf.d"
  for f in /etc/mkinitcpio.conf.d/*.conf; do
    [[ -f $f && $f != "$dropin" ]] || continue
    ln -s "$f" "$trial/mkinitcpio.conf.d/"
  done
  install -m 0644 "$src/splash/mkinitcpio.conf" "$trial/mkinitcpio.conf.d/${dropin##*/}"
  install -m 0644 "$src/splash/Logo.qml" "$src/splash/ScreenrigMark.qml" "$trial/"
  install -m 0755 "$src/splash/logo-fits" "$trial/"
  sed "s|$share|$trial|g; s|$lib|$trial|g" "$src/splash/initcpio-install" >"$trial/screenrig-splash"
  # mkinitcpio uses Bash's path lookup, which prefers an executable hook.
  chmod 0755 "$trial/screenrig-splash"

  kver=$(uname -r)
  [[ -d /usr/lib/modules/$kver ]] || kver=$(ls -1 /usr/lib/modules | sort -V | tail -n 1)
  log=$(mktemp /tmp/screenrig-splash-build.XXXXXXXX)
  if ! MKINITCPIO_CONF="$trial/mkinitcpio.conf" MKINITCPIO_INSTALL="$trial:/etc/initcpio/install:/usr/lib/initcpio/install" \
      /usr/bin/mkinitcpio --nopost -k "$kver" -g "$trial/test.img" >"$log" 2>&1 || ! carries_mark "$trial/test.img"; then
    echo "A test build of the boot image did not carry the screenRIG logo (see $log). Nothing was changed." >&2
    exit 1
  fi
  rm -f "$log"
  echo "Test build of the boot image: the screenRIG logo is in it."
)

# $1 is yes for the boot splash and startup cover too, no for the login and
# shutdown screens alone.
splash_install() {
  local with_boot=$1 f had_hook=no marked
  local needed=(Logo.qml ScreenrigMark.qml shutdown.png greeter shutdown-icon logo-fits "${units[@]}")
  [[ $with_boot == yes ]] && needed+=(CoverLogo.qml cover-launcher omarchy-launch-shell initcpio-install mkinitcpio.conf)
  for f in "${needed[@]}"; do
    [[ -f $src/splash/$f ]] || { echo "Missing $src/splash/$f" >&2; exit 1; }
  done

  if ! bash "$src/splash/logo-fits"; then
    echo "Omarchy's splash draws its logo in a way this version does not support; nothing was installed." >&2
    exit 1
  fi
  if [[ $with_boot == yes ]]; then
    test_boot_splash
    snapshot "Before the screenRIG boot splash"
  else
    snapshot "Before the screenRIG login screen"
  fi

  install -d -m 0755 "$share" "$lib"
  install -m 0644 "$src/splash/Logo.qml" "$src/splash/ScreenrigMark.qml" "$src/splash/shutdown.png" "$share/"
  install -m 0755 "$src/splash/shutdown-icon" "$src/splash/logo-fits" "$lib/"
  # A previous install may already have pointed greetd at this path.
  install -m 0755 "$src/splash/greeter" "$lib/greeter.new"
  mv -fT "$lib/greeter.new" "$lib/greeter"

  if [[ $with_boot == yes ]]; then
    install -m 0644 "$src/splash/CoverLogo.qml" "$share/"
    install -m 0755 "$src/splash/cover-launcher" "$lib/"
    install -m 0644 "$src/splash/initcpio-install" "$hook"
    install -m 0644 "$src/splash/mkinitcpio.conf" "$dropin"
    : >"$boot_choice"
  else
    # The boot image back to Omarchy's own, and the startup cover with it.
    rm -f "$boot_choice"
    [[ -e $hook || -e $dropin ]] && had_hook=yes
    rm -f "$hook" "$dropin"
    cover_uninstall
    rm -f "$share/CoverLogo.qml" "$lib/cover-launcher"
    rmdir "$lib/bin" 2>/dev/null || true
  fi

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

  if [[ $with_boot == no ]]; then
    if [[ $had_hook == yes ]]; then
      rebuild_initramfs
      marked=$(images_with_mark)
      if [[ -n $marked ]]; then
        printf 'These boot images still carry the screenRIG mark:\n%s\n' "$marked" >&2
      else
        echo "Boot images: Omarchy's own again, without the screenRIG mark."
      fi
    fi
    echo "screenRIG login and shutdown screens installed. The boot splash and the startup cover are Omarchy's;"
    echo "to add them: sudo $0 --with-boot-splash"
    return 0
  fi

  cover_install

  rebuild_initramfs

  # The boot images carry the screenRIG logo.
  marked=$(images_with_mark)
  if [[ -n $marked ]]; then
    while IFS= read -r f; do
      echo "Boot image with the screenRIG mark: $f"
    done <<<"$marked"
  else
    echo "No boot image under /boot carries the screenRIG mark; check HOOKS for omarchy-splash." >&2
  fi
  echo "screenRIG boot splash, unlock prompt, login and shutdown screens installed."
  escape_hatch
}

# The desktop's startup cover: Omarchy's launcher, put behind screenRIG's
# (splash/omarchy-launch-shell) on Hyprland's PATH by the theme's hyprland.lua,
# which runs a copy of it whose cover shows the mark (splash/cover-launcher).
# That copy is made once here first, from the installed Omarchy; if it cannot
# be, the wrapper stays out and the cover keeps Omarchy's logo. Nothing else
# depends on this step.
cover_install() {
  local trial problem
  remove_ours "$old_wrapper"
  if [[ -e $wrapper ]] && ! grep -qF "$wrapper_mark" "$wrapper"; then
    echo "Startup cover: $wrapper is not screenRIG's; left as it is, and the cover keeps Omarchy's logo."
    return 0
  fi
  trial=$(mktemp -d)
  if problem=$(OMARCHY_PATH=/usr/share/omarchy "$lib/cover-launcher" "$trial/screenrig-cover" "$stock_launcher" 2>&1); then
    install -D -m 0755 "$src/splash/omarchy-launch-shell" "$wrapper"
    echo "Startup cover: $wrapper runs Omarchy's launcher with the screenRIG mark on the startup cover."
    echo "  The screenRIG theme's hyprland.lua puts it first on Hyprland's PATH from the next login,"
    echo "  or at once after omarchy-theme-refresh (as yourself, under the screenRIG theme)."
  else
    rm -f "$wrapper"
    echo "Startup cover: ${problem:-cover-launcher failed}. It keeps Omarchy's logo."
  fi
  rm -rf "$trial"
}

# Removes the launcher at the path given, when it is screenRIG's.
remove_ours() {
  if [[ -e $1 ]] && grep -qF "$wrapper_mark" "$1"; then
    rm -f "$1"
  fi
  return 0
}

cover_uninstall() {
  remove_ours "$wrapper"
  remove_ours "$old_wrapper"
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
  accent=$(sed -n 's/^accent=#\([0-9a-fA-F]\{6\}\)$/\1/p' /var/lib/omarchy/login/colors 2>/dev/null | head -n 1) || accent=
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

usage() {
  echo "Usage: sudo $0 [--with-boot-splash | --without-boot-splash | --uninstall]" >&2
  exit 1
}

(( $# <= 1 )) || usage
case "${1:-}" in
  "")
    if omarchy_splash; then
      if [[ -e $boot_choice ]]; then splash_install yes; else splash_install no; fi
    else
      plymouth_install
    fi
    ;;
  --with-boot-splash | --without-boot-splash)
    if ! omarchy_splash; then
      echo "$1 is for Omarchy 4.6's own boot splash; on this Omarchy, run without it for the Plymouth and SDDM themes." >&2
      exit 1
    fi
    if [[ $1 == --with-boot-splash ]]; then splash_install yes; else splash_install no; fi
    ;;
  --uninstall) if omarchy_splash; then splash_uninstall; else plymouth_uninstall; fi ;;
  *) usage ;;
esac
