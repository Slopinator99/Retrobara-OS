#!/usr/bin/env bash
set -euo pipefail

if (( $# < 3 || $# > 4 )) || [[ $EUID != 0 ]]; then
    echo 'Usage: sudo unshare --mount --propagation private bash build-from-nobara-iso.sh FEDORA_IMG NOBARA_ISO OUTPUT_IMG [SIZE_GIB]' >&2
    exit 2
fi

builder=$(dirname -- "$(realpath -e -- "${BASH_SOURCE[0]}")")/build-nobara-ps5.sh
iso=$(realpath -e -- "$2")
[[ -f $iso && ! -e $3 && ! -L $3 ]] || { echo 'Use a Nobara ISO and a new output path.' >&2; exit 1; }
for tool in chroot mount mountpoint openssl rsync systemctl umount; do
    command -v "$tool" >/dev/null || { echo "Missing command: $tool" >&2; exit 1; }
done

# Stage on a Linux filesystem so rsync can preserve ownership and metadata.
work=$(mktemp -d /tmp/nobara-iso.XXXXXXXX)
cleanup() {
    local mount_dir
    for mount_dir in "$work/root/sys" "$work/root/proc" "$work/root/dev" "$work/root" "$work/live" "$work/iso"; do
        if mountpoint -q "$mount_dir"; then umount "$mount_dir" || return 1; fi
    done
    rm -rf -- "$work"
}
trap 'cleanup || printf "Manual cleanup required at %s\n" "$work" >&2' EXIT
trap 'printf "Nobara ISO build failed at line %s.\n" "$LINENO" >&2' ERR
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -- "$work"/{iso,live,root,upper,overlay-work}
mount -t iso9660 -o ro,loop,nodev,nosuid,noexec "$iso" "$work/iso"
mount -t squashfs -o ro,loop,nodev,nosuid,noexec "$work/iso/LiveOS/squashfs.img" "$work/live"
grep -Eq '^ID="?nobara"?$' "$work/live/usr/lib/os-release"
grep -Eq '^VERSION_ID="?44"?$' "$work/live/usr/lib/os-release"

root="$work/root"
echo 'Staging the Nobara 44 installer filesystem.'
if ! mount -t overlay overlay -o "lowerdir=$work/live,upperdir=$work/upper,workdir=$work/overlay-work" "$root"; then
    rsync -aHAXx --numeric-ids --exclude='/usr/lib/nobara-desktops/' "$work/live/" "$root/"
fi

echo 'Installing KDE Plasma from the ISO using the Nobara installer recipe.'
mount --bind /dev "$root/dev"
mount -t proc proc "$root/proc"
mount -t sysfs -o ro sys "$root/sys"
desktop_source="$work/live/usr/lib/nobara-desktops"
# Calamares runs on Nobara, where this directory is under the live root.
sed "s|^dir=/usr/lib/nobara-desktops$|dir=$desktop_source|" \
    "$desktop_source/nobara-desktops" > "$work/install-desktop"
bash "$work/install-desktop" install "$root" kde
for mount_dir in sys proc dev; do umount "$root/$mount_dir"; done
systemctl --root="$root" set-default graphical.target
[[ -s $root/usr/share/wayland-sessions/plasma.desktop ]]
[[ $(readlink -- "$root/etc/systemd/system/display-manager.service") == */plasmalogin.service ]]

# The live session adds its own account outside this read-only filesystem.
# Configure a local administrator for the isolated hardware trial.
password=$(openssl rand -hex 12)
chroot "$root" /usr/sbin/useradd -m -G wheel -s /bin/bash ps5test
printf 'ps5test:%s\n' "$password" | chroot "$root" /usr/sbin/chpasswd
chroot "$root" /usr/sbin/usermod -L root
printf 'nobara-ps5\n' > "$root/etc/hostname"

bash "$builder" "$1" "$root" "$3" "${4:-32}"
printf 'Disposable local login: ps5test\nPassword: %s\n' "$password"
