#!/usr/bin/env bash
set -euo pipefail
[[ $# == 1 && -f $1 && $EUID == 0 ]] || {
    echo 'Usage: sudo bash inspect-fedora-ps5.sh ps5-fedora.img' >&2
    exit 2
}
work=$(mktemp -d ./.inspect-XXXXXXXX)
loop=
cleanup() {
    local path
    for path in "$work/root" "$work/boot"; do
        if mountpoint -q "$path"; then umount "$path" || return 1; fi
    done
    if [[ -n $loop ]]; then losetup -d "$loop" || return 1; fi
    rmdir "$work/root" "$work/boot" "$work"
}
trap cleanup EXIT
mkdir "$work"/{boot,root}
loop=$(losetup --find --show --read-only --partscan "$1")
udevadm settle
lsblk -o NAME,SIZE,FSTYPE,LABEL "$loop"
for part in "${loop}p1" "${loop}p2"; do
    case $(blkid -p -s TYPE -o value "$part") in
        vfat) mount -t vfat -o ro,nodev,nosuid,noexec "$part" "$work/boot" ;;
        ext4) mount -t ext4 -o ro,noload,nodev,nosuid,noexec "$part" "$work/root" ;;
    esac
done
mountpoint -q "$work/boot" && mountpoint -q "$work/root" || exit 1
ls -lh "$work/boot"
file "$work/boot/bzImage"
ls -l "$work/root/usr/lib/modules"
for name in bzImage cmdline.txt vram.txt; do
    [[ -s $work/boot/$name ]] || { echo "Missing $name" >&2; exit 1; }
done
cat "$work/boot/cmdline.txt"
printf '\n'
sha256sum "$work/boot/bzImage" "$work/boot/vram.txt"
