#!/bin/bash
# Runs on the tablet, started by install.py: check | install | uninstall
ACTION=$1
HERE=$(cd "$(dirname "$0")" && pwd)
H=${RBA_HOME:-/home/root}   # another folder only for tests
X=$H/xovi; Q=$X/exthome/qt-resource-rebuilder
D=$H/.local/share/remarkable-bluetooth-audio
QMD=bluetoothAudio.qmd
ok(){ echo "  [ok] $*"; }
no(){ echo "  [missing] $*"; FAILED=1; }

fits(){   # every name used by the extension must exist in this software version
  local h; while read -r h; do case "$NAMES" in *"$h"*) ;; *) return 1;; esac; done < "$1"; }

checks(){
  FAILED=
  echo "Checking the tablet (software $(sed -n 's/^IMG_VERSION=//p' /etc/os-release | tr -d '"')):"
  if [ "$(uname -m)" = aarch64 ]; then ok "64-bit reMarkable"; else no "a 64-bit reMarkable (Paper Pro or Paper Pro Move); this one is $(uname -m)"; return 1; fi
  modinfo btnxpuart >/dev/null 2>&1 || find /lib/modules/"$(uname -r)" -name 'btnxpuart.ko*' 2>/dev/null | grep -q . && ok "Bluetooth driver" || no "Bluetooth driver (btnxpuart)"
  command -v bluetoothctl >/dev/null && ok "BlueZ" || no "BlueZ (bluetoothctl)"
  [ -f $X/xovi.so ] && [ -x $X/start ] && ok "xovi" || no "xovi"
  [ -f $X/extensions.d/qt-resource-rebuilder.so ] && [ -d $Q ] && ok "qt-resource-rebuilder" || no "qt-resource-rebuilder"
  [ -f $X/extensions.d/qt-command-executor.so ] && ok "qt-command-executor" || no "qt-command-executor (in the same package as qt-resource-rebuilder)"
  if [ -s $Q/hashtab ]; then
    ok "hashtab"; NAMES=$(hexdump -ve '1/1 "%02x"' $Q/hashtab)
    again="If you have just updated the tablet, run $X/rebuild_hashtable first."
    fits "$HERE/$QMD.names" && ok "extension compatible with this software version" || no "compatibility with this software version. $again"
    if [ -f $Q/bluetoothSettings.qmd ]; then ok "Bluetooth page, already installed"
    elif fits "$HERE/page/bluetoothSettings.qmd.names"; then echo "  [to install] Bluetooth page by rmitchellscott"
    else no "a Bluetooth page for this software version. $again"; fi
  else no "hashtab (run $X/rebuild_hashtable)"; fi
  [ -z "$FAILED" ]
}

restart(){
  # On 3.28 and later xochitl can crash while it closes, and the system would
  # reboot without xovi. This holds only until the next reboot.
  systemctl mask --runtime rm-emergency.service >/dev/null 2>&1
  systemctl reset-failed xochitl 2>/dev/null
  $X/start >/dev/null 2>&1
  sleep "${RBA_WAIT:-15}"; a=$(pidof xochitl); sleep "${RBA_WAIT:-8}"; b=$(pidof xochitl)
  systemctl is-active --quiet xochitl && [ -n "$a" ] && [ "$a" = "$b" ] && grep -q xovi /proc/${b%% *}/maps
}
stop_audio(){ [ -x $D/btaudio ] && $D/btaudio stop >/dev/null 2>&1; systemctl stop remarkable-bluealsa 2>/dev/null; true; }

case $ACTION in
check) checks; exit $?;;
install)
  checks || { echo; echo "Nothing was changed. Install what is missing and try again."; exit 3; }
  echo "Installing:"
  stop_audio
  mkdir -p "$HERE/old" "$H/.local/share" || exit 5
  if [ -d $D ]; then mv $D "$HERE/old/app" || exit 5; fi
  if [ -f $Q/$QMD ]; then cp -p $Q/$QMD "$HERE/old/" || exit 5; fi
  cp -r "$HERE/app" $D && ok "audio programs" || BAD=1
  if [ ! -f $Q/bluetoothSettings.qmd ]; then
    cp "$HERE/page/bluetooth.rcc" "$HERE/page/bluetoothSettings.qmd" $Q/ && ok "Bluetooth page" && PAGE=1 || BAD=1
  fi
  cp "$HERE/$QMD" $Q/ && ok "extension" || BAD=1
  echo "Restarting the interface (up to a minute)..."
  if [ -z "$BAD" ] && restart; then ok "running"; echo; echo "Done. Open Settings > Bluetooth, turn it on and connect your headphones."; exit 0; fi
  echo "Something went wrong: putting everything back."
  rm -rf $D $Q/$QMD; [ -n "$PAGE" ] && rm -f $Q/bluetoothSettings.qmd $Q/bluetooth.rcc
  [ -d "$HERE/old/app" ] && mv "$HERE/old/app" $D; [ -f "$HERE/old/$QMD" ] && cp -p "$HERE/old/$QMD" $Q/
  restart && echo "The previous setup is running again." || echo "The interface did not restart cleanly: reboot the tablet."
  exit 6;;
uninstall)
  stop_audio
  rm -rf $D $H/.config/remarkable-bluetooth-audio; [ -L /var/lib/bluealsa ] && rm -f /var/lib/bluealsa
  rm -f $Q/$QMD /etc/dbus-1/system.d/org.bluealsa.conf
  echo "Restarting the interface (up to a minute)..."
  restart && echo "Removed. The Bluetooth page by rmitchellscott is still there: to remove it too, delete bluetoothSettings.qmd and bluetooth.rcc from $Q." || { echo "The interface did not restart cleanly: reboot the tablet."; exit 6; };;
*) exit 2;;
esac
