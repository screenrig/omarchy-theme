#!/bin/bash
# Run as an ordinary user on Arch with bubblewrap and mkinitcpio. The tools
# and theme are read-only. All installed files live in the private root.
set -euo pipefail
src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
exec bwrap --unshare-all --die-with-parent --uid 0 --gid 0 --clearenv \
  --ro-bind /usr /usr --ro-bind /usr/bin /tools --ro-bind "$src" /theme \
  --tmpfs /usr/bin --tmpfs /usr/local --tmpfs /usr/share --tmpfs /usr/lib/modules \
  --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
  --dev /dev --proc /proc --tmpfs /tmp --setenv PATH /usr/bin:/tools \
  /tools/bash -euo pipefail <<'SANDBOX'
trap 'echo "Failed at line $LINENO: $BASH_COMMAND" >&2' ERR
shopt -s extglob
ln -s -t /usr/bin /tools/!(mkinitcpio|systemctl|snapper|limine-mkinitcpio|omarchy-launch-shell)
installer=/theme/boot/install-boot.sh
stock=/usr/share/omarchy/default/splash
lib=/usr/local/lib/screenrig-splash
share=/usr/local/share/screenrig-splash
hook=/etc/initcpio/install/screenrig-splash
dropin=/etc/mkinitcpio.conf.d/zz-screenrig-splash.conf
conf=/etc/greetd/config.toml
mkdir -p "$stock/ui" /usr/share/omarchy/shell /usr/lib/modules/"$(uname -r)" /boot \
  /etc/{greetd,initcpio/install,mkinitcpio.conf.d,systemd/system} /usr/local/{bin,lib,share}
# A minimal stock hook, enabled by a separate drop-in as on Omarchy.
cat >/etc/initcpio/install/omarchy-splash <<'STOCK'
build() {
  add_file /usr/share/omarchy/default/splash/ui/Logo.qml /usr/lib/omarchy-splash/ui/Logo.qml 644
}
STOCK
echo 'COMPRESSION=cat' >/etc/mkinitcpio.conf
echo 'HOOKS=(omarchy-splash)' >/etc/mkinitcpio.conf.d/10-omarchy.conf
echo 'property color color' >"$stock/ui/Logo.qml"
printf '#!/bin/bash\necho stock "$@"\n' >"$stock/greeter"
chmod +x "$stock/greeter"
echo "command = \"$stock/greeter --flag\"" >"$conf"
echo 'source: Util.fileUrl(Quickshell.env("OMARCHY_PATH") + "/default/splash/ui/Logo.qml")' >/usr/share/omarchy/shell/startup-cover.qml
echo 'item.color = accent' >>/usr/share/omarchy/shell/startup-cover.qml
echo 'systemd-cat -t omarchy-startup-cover -- quickshell -n -p "$OMARCHY_PATH/shell/startup-cover.qml" &' >/usr/bin/omarchy-launch-shell
echo 'admin launcher' >/usr/local/bin/omarchy-launch-shell
printf '#!/bin/bash\nexit 1\n' >/usr/bin/snapper
printf '#!/bin/bash\necho systemctl "$@" >>/actions\n' >/usr/bin/systemctl
printf '#!/bin/bash\necho rebuild >>/actions\n' >/usr/bin/limine-mkinitcpio
# Exercise real image assembly and inspection without a kernel or post hooks.
cat >/usr/bin/mkinitcpio <<'STUB'
#!/bin/bash
set -eu
echo trial >/trial
[[ ${BUILD:-} != fail ]] || exit 42
skip=()
if [[ ${BUILD:-} == missing ]]; then skip=(-S screenrig-splash); fi
while [[ $1 != -g ]]; do shift; done
/tools/mkinitcpio --nopost -k none "${skip[@]}" -g "$2"
echo built >>/trial
STUB
chmod +x /usr/bin/{systemctl,snapper,limine-mkinitcpio,mkinitcpio}

install_ok() {
  "$installer" "$@" >/out 2>&1 || { cat /out /tmp/screenrig-splash-build.* >&2; exit 1; }
}
compatible() {
  printf 'Logo {\n  id: logo\n  width: Math.min(810, parent.width - 80)\n  color: accent\n}\n' >"$stock/ui/Splash.qml"
}
expect_failure() {
  : >/actions
  rm -f /trial
  if "$installer" "$@" >/out 2>&1; then cat /out; exit 1; fi
  [[ ! -s /actions ]]
  diff -r /saved/etc /etc
  diff -r /saved/local /usr/local
}
save_install() {
  rm -rf /saved
  mkdir /saved
  cp -a /etc /usr/local /saved/
}

compatible
save_install
BUILD=fail expect_failure --with-boot-splash
[[ -f /trial ]]
install_ok --with-boot-splash
grep -Fxq "command = \"$lib/greeter --flag\"" "$conf"
[[ -x $lib/greeter && -f $lib/with-boot-splash && -x $lib/bin/omarchy-launch-shell ]]
[[ -f $hook && -f $dropin && -f $share/CoverLogo.qml ]]
# Give the old install distinct bytes, so replacing it also fails the test.
for file in "$lib/greeter" "$lib/logo-fits" "$hook" "$dropin"; do
  echo '# previous version' >>"$file"
done
echo '// previous version' >>"$share/Logo.qml"
save_install
for BUILD in fail missing; do
  export BUILD
  expect_failure
  [[ -f /trial && -x $lib/greeter ]]
  if [[ $BUILD == missing ]]; then grep -Fxq built /trial; fi
done
unset BUILD
printf 'Logo {\n  unsupported: 1\n}\n' >"$stock/ui/Splash.qml"
expect_failure --without-boot-splash
[[ ! -e /trial && -x $lib/greeter ]]
[[ $(XDG_RUNTIME_DIR=/tmp "$lib/greeter" --flag) == 'stock --flag' ]]
echo 'PASS: failed first install and failed reinstalls preserve the previous state'

echo 'Logo { id: logo; anchors.centerIn: parent; color: accent }' >"$stock/ui/Splash.qml"
/theme/splash/logo-fits
for bad in 'Logo { rotation: 90' 'Logo { id: logo; rotation: 90' $'Logo {\n  id: logo; rotation: 90'; do
  printf '%s\n  color: accent\n}\n' "$bad" >"$stock/ui/Splash.qml"
  if /theme/splash/logo-fits; then
    echo "Unexpectedly accepted $bad" >&2
    exit 1
  fi
done
echo 'PASS: compact Logo bindings are checked'

compatible
# Even an executable old hook must not take precedence in the test build.
echo 'build() { return 1; }' >"$hook"
chmod +x "$hook"
install_ok
[[ -e $lib/with-boot-splash && -x $lib/greeter ]]
cmp /theme/splash/greeter "$lib/greeter"
: >/actions
install_ok --uninstall
grep -Fxq "command = \"$stock/greeter --flag\"" "$conf"
grep -Fxq rebuild /actions
grep -Fxq 'admin launcher' /usr/local/bin/omarchy-launch-shell
[[ ! -e $hook && ! -e $dropin && ! -e $share && ! -e $lib ]]
[[ ! -e /etc/systemd/system/screenrig-shutdown-icon.path ]]
echo 'PASS: successful reinstall and uninstall with no login colors file'
SANDBOX
