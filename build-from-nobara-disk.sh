#!/usr/bin/env bash
set -euo pipefail

if (( $# < 3 || $# > 4 )) || [[ $EUID != 0 ]]; then
    echo 'Usage: sudo unshare --mount --propagation private bash build-from-nobara-disk.sh FEDORA_IMG NOBARA_DISK_RAW OUTPUT_IMG [SIZE_GIB]' >&2
    exit 2
fi

builder=$(dirname -- "$(realpath -e -- "${BASH_SOURCE[0]}")")/build-nobara-ps5.sh
disk=$(realpath -e -- "$2")
[[ -f $disk ]] || { echo 'Expected a raw backup of a shut-down Nobara system.' >&2; exit 1; }
work=$(mktemp -d -- "$(dirname -- "$disk")/.nobara-source.XXXXXXXX")
loop=
cleanup() {
    if mountpoint -q "$work"; then umount "$work" || return 1; fi
    if [[ -n $loop ]]; then losetup -d "$loop" || return 1; fi
    rmdir -- "$work"
}
trap 'cleanup || printf "Manual cleanup required at %s\n" "$work" >&2' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

loop=$(losetup --find --show --read-only --partscan "$disk")
udevadm settle
shopt -s nullglob
for part in "${loop}p"*; do
    [[ $(blkid -p -s TYPE -o value "$part") == ext4 ]] || continue
    mount -t ext4 -o ro,noload,nodev,nosuid,noexec "$part" "$work"
    if [[ -f $work/usr/lib/os-release ]] &&
        grep -Eq '^ID="?nobara"?$' "$work/usr/lib/os-release"; then
        if awk '$1 !~ /^#/ && $2 ~ /^\/(usr|var|home)(\/|$)/ { found=1 } END { exit !found }' "$work/etc/fstab"; then
            echo 'Stage /usr, /var and /home on a single filesystem before building.' >&2
            exit 1
        fi
        bash "$builder" "$1" "$work" "$3" "${4:-24}"
        exit
    fi
    umount "$work"
done
echo 'No installed Nobara root found on an ext4 partition.' >&2
exit 1
