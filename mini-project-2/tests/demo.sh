#!/usr/bin/env bash
# miniramfs demo for the video: the 7 operations only (testing is covered by อุ๋งอิ๋ง)
#
#   sudo bash tests/demo.sh                 # auto pace, DELAY seconds after each command
#   sudo DELAY=3 bash tests/demo.sh         # slower / faster auto pace
#   sudo MANUAL=1 bash tests/demo.sh        # press Enter after each command (recommended
#                                           # when you speak live: you control the pace)
#
# Optional extras (off by default, they belong to the test section):
#   LIMIT=1   also show the 1 MiB limit (write > 1 MiB -> File too large, no crash)
#   DMESG=1   also show the kernel log at the end (live files=0, live bytes=0)
#
# Run from the repo root or from tests/. Needs the module built in src/miniramfs.ko
# against the running kernel (6.8.12-fuse2005).

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$(dirname "$HERE")" || exit 1        # repo root, so paths on screen stay short
KO="${KO:-src/miniramfs.ko}"
MNT="${MNT:-/mnt/test}"
DELAY="${DELAY:-4}"
MANUAL="${MANUAL:-0}"
LIMIT="${LIMIT:-0}"
DMESG="${DMESG:-0}"

[ "$(id -u)" -eq 0 ] || { echo "Run as root: sudo bash $0"; exit 1; }
[ -f "$KO" ] || { echo "Module not found: $KO (run 'make' in src/ first)"; exit 1; }

B=$'\e[1;36m'; G=$'\e[1;32m'; Y=$'\e[0;33m'; N=$'\e[0m'
STEP=0

pause() {
  if [ "$MANUAL" = "1" ]; then
    read -r -s -p "" _ </dev/tty
  else
    sleep "$1"
  fi
}
step() { STEP=$((STEP+1)); echo; echo "${B}━━━ [$STEP] $* ━━━${N}"; pause 1; }
run()  { echo "${G}\$ $*${N}"; eval "$@"; pause "$DELAY"; }
note() { echo "${Y}# $*${N}"; }

# clean start (silent), so the demo always begins from a known state
cd / 2>/dev/null; umount "$MNT" 2>/dev/null; rmmod miniramfs 2>/dev/null
cd "$(dirname "$HERE")" || exit 1
mkdir -p "$MNT"
clear
echo "${B}miniramfs: Mini RAM-Based File System demo   (kernel $(uname -r))${N}"
[ "$MANUAL" = "1" ] && echo "${Y}(press Enter to start)${N}"
pause 2

step "Load module"
run insmod "$KO"
run "grep miniramfs /proc/filesystems"

step "Operation 1: MOUNT"
run mount -t miniramfs none "$MNT"
run "mount | grep miniramfs"

step "Operation 2: CREATE DIRECTORY (mkdir)"
run mkdir "$MNT/docs" "$MNT/docs/sub"

step "Operation 3: CREATE FILE"
run touch "$MNT/docs/empty.txt"
run "ls -l $MNT/docs/empty.txt"
note "new empty file: size 0"

step "Operation 4: WRITE FILE"
run "echo 'CPE333 OS' > $MNT/docs/note.txt"
run "echo 'Line 2' >> $MNT/docs/note.txt"
run "ls -l $MNT/docs/note.txt"
note "append: size grows from 10 to 17 bytes"

step "Operation 5: READ FILE"
run cat "$MNT/docs/note.txt"

step "Operation 6: LIST DIRECTORY (ls)"
run ls -la "$MNT"
run ls -la "$MNT/docs"

if [ "$LIMIT" = "1" ]; then
  step "Limit check: write > 1 MiB is rejected (EFBIG), no crash"
  run "head -c 2M /dev/zero > $MNT/big.bin"
  run "ls -l $MNT/big.bin"
fi

step "Operation 7: UNMOUNT + remove module"
run umount "$MNT"
run "ls $MNT"
note "data lived only in RAM -> gone after umount"
run rmmod miniramfs

if [ "$DMESG" = "1" ]; then
  step "Kernel log (dmesg)"
  run "dmesg | grep 'miniramfs:' | tail -5"
  note "live files=0, live bytes=0  -> every buffer was freed (no leak)"
fi

echo; echo "${G}Demo finished.${N}"
