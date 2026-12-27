#!/bin/bash
# Tries payload/install.sh on this computer, in a temporary folder that looks
# like a tablet. Nothing outside it is touched. Usage: tools/test_install.sh HASHTAB
set -u; cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export RBA_HOME=$T/home RBA_WAIT=0; X=$RBA_HOME/xovi; Q=$X/exthome/qt-resource-rebuilder; D=$RBA_HOME/.local/share/remarkable-bluetooth-audio
mkdir -p "$Q" "$X/extensions.d" "$T/bin" "$T/pkg"
touch "$X/xovi.so" "$X/extensions.d/qt-resource-rebuilder.so" "$X/extensions.d/qt-command-executor.so"
printf '#!/bin/sh\necho start >> %s/log\n' "$T" > "$X/start"; chmod +x "$X/start"; cp "$1" "$Q/hashtab"
sham() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
sham uname 'echo aarch64'; sham systemctl 'exit 0'; sham modinfo 'exit 0'; sham bluetoothctl 'exit 0'
sham pidof 'echo 1'; sham grep 'case "$*" in *"/proc/"*maps) exit ${BROKEN:-0};; esac; exec /usr/bin/grep "$@"'
export PATH=$T/bin:$PATH
python3 install.py --build "$T/p.tar.gz" >/dev/null && tar -xzf "$T/p.tar.gz" -C "$T/pkg" || exit 1
run() { cp -r "$T/pkg" "$T/run"; bash "$T/run/install.sh" "$@" > "$T/out" 2>&1; R=$?; rm -rf "$T/run"; }
want() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; sed 's/^/      /' "$T/out"; BAD=1; fi; }
BAD=0
run check;                        want "check changes nothing" '[ $R = 0 ] && [ ! -e $D ] && [ ! -e $T/log ]'
BROKEN=1 run install;             want "a failed first install leaves nothing" '[ $R = 6 ] && [ ! -e $D ] && [ -z "$(ls $Q/*.qmd $Q/*.rcc 2>/dev/null)" ]'
run install;                      want "install" '[ $R = 0 ] && [ -x $D/btaudio ] && [ -x $D/bin/aplay ] && [ -f $D/test.wav ] && [ -f $Q/bluetoothAudio.qmd ] && [ -f $Q/bluetoothSettings.qmd ]'
echo mine > "$Q/bluetoothSettings.qmd"; echo old > "$D/marker"
BROKEN=1 run install;             want "a failed update restores the old version" '[ $R = 6 ] && [ -f $D/marker ] && [ -f $Q/bluetoothAudio.qmd ]'
run install;                      want "update keeps the existing Bluetooth page" '[ $R = 0 ] && [ ! -e $D/marker ] && [ "$(cat $Q/bluetoothSettings.qmd)" = mine ]'
run uninstall;                    want "uninstall" '[ $R = 0 ] && [ ! -e $D ] && [ ! -e $Q/bluetoothAudio.qmd ] && [ -f $Q/bluetoothSettings.qmd ]'
head -c 5000 "$1" > "$Q/hashtab"; run install; want "another software version is refused" '[ $R = 3 ] && [ ! -e $D ]'
rm "$X/extensions.d/qt-command-executor.so"; cp "$1" "$Q/hashtab"; run install; want "a missing extension is refused" '[ $R = 3 ] && [ ! -e $D ]'
exit $BAD
