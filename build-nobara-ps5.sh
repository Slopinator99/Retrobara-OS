#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: sudo bash build-nobara-ps5.sh FEDORA_IMG NOBARA_ROOT OUTPUT_IMG [SIZE_GIB]

Build a raw Retrobara test image from an uncompressed upstream Fedora PS5
image and a prepared, offline Nobara 44 x86-64 root tree.
SIZE_GIB defaults to 24. OUTPUT_IMG must be a new regular file.
EOF
}

fail() { printf '%s\n' "$*" >&2; exit 1; }

if [[ $# == 1 && $1 == --help ]]; then usage; exit 0; fi
if (( $# < 3 || $# > 4 )); then usage >&2; exit 2; fi
[[ $OSTYPE == linux* && $EUID == 0 ]] || fail "Run as root on Linux."
[[ $(uname -m) == x86_64 ]] || fail "Use an x86-64 Linux build host."
for tool in blkid chroot depmod file install ln losetup mkfs.ext4 mkfs.vfat mount mountpoint realpath rsync sha256sum sfdisk systemctl truncate udevadm umount; do
    command -v "$tool" >/dev/null || fail "Missing command: $tool"
done

[[ -f $1 && -d $2 && ! -e $3 && ! -L $3 ]] || fail "Use an existing input image and root directory, and a new output path."
reference=$(realpath -e -- "$1")
source_root=$(realpath -e -- "$2")
output_dir=$(realpath -e -- "$(dirname -- "$3")")
[[ -d $output_dir ]] || fail "Create the output directory first."
output="$output_dir/$(basename -- "$3")"
script_dir=$(dirname -- "$(realpath -e -- "${BASH_SOURCE[0]}")")
size=${4:-24}
[[ $size =~ ^[1-9][0-9]?$ ]] || fail "SIZE_GIB must be a positive integer from 1 to 99."
(( size >= 8 )) || fail "Allow at least 8 GiB for the image."
[[ $source_root != / && $output_dir/ != "$source_root/"* ]] || fail "Use an offline root tree and put the output outside it."
[[ -f $source_root/usr/lib/os-release && -x $source_root/usr/bin/dracut ]] || fail "The Nobara tree needs os-release and dracut."
grep -Eq '^ID="?nobara"?$' "$source_root/usr/lib/os-release" || fail "The source tree must be Nobara."
grep -Eq '^VERSION_ID="?44"?$' "$source_root/usr/lib/os-release" || fail "The source tree must be Nobara 44."
file -Lb "$source_root/usr/bin/bash" | grep -q 'x86-64' || fail "The source tree must be x86-64."

work=$(mktemp -d -- "$output_dir/.nobara-ps5.XXXXXXXX")
ref_loop=
out_loop=
cleanup() {
    local path
    for path in root/sys root/proc root/dev root boot ref-root ref-boot; do
        if mountpoint -q "$work/$path"; then
            umount "$work/$path" || return 1
        fi
    done
    if [[ -n $out_loop ]]; then losetup -d "$out_loop" || return 1; fi
    if [[ -n $ref_loop ]]; then losetup -d "$ref_loop" || return 1; fi
    rm -rf -- "$work"
}
trap 'cleanup || printf "Manual cleanup required at %s\n" "$work" >&2' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -- "$work"/{ref-boot,ref-root,boot,root}

ref_loop=$(losetup --find --show --read-only --partscan "$reference")
udevadm settle
ref_boot=
ref_root=
for part in "${ref_loop}p1" "${ref_loop}p2"; do
    case $(blkid -p -s TYPE -o value "$part") in
        vfat) ref_boot=$part ;;
        ext4) ref_root=$part ;;
    esac
done
[[ -n $ref_boot && -n $ref_root ]] || fail "Expected one FAT and one ext4 partition."
mount -o ro "$ref_boot" "$work/ref-boot"
mount -o ro,noload "$ref_root" "$work/ref-root"
for name in bzImage cmdline.txt vram.txt; do
    [[ -s $work/ref-boot/$name ]] || fail "Reference boot file missing: $name"
done
shopt -s nullglob
module_dirs=("$work/ref-root/usr/lib/modules/"*/)
(( ${#module_dirs[@]} == 1 )) || fail "Expected one kernel module tree in the reference image."
kernel_release=$(basename -- "${module_dirs[0]}")
file -b "$work/ref-boot/bzImage" | grep -Fq "version $kernel_release " ||
    fail "Could not match the reference bzImage to $kernel_release."

image="$work/nobara.img"
truncate -s "${size}G" "$image"
sfdisk "$image" <<'EOF'
label: gpt
size=512MiB, type=U
type=L
EOF
out_loop=$(losetup --find --show --partscan "$image")
udevadm settle
mkfs.vfat -F 32 -n boot "${out_loop}p1"
mkfs.ext4 -L nobara "${out_loop}p2"
mount "${out_loop}p1" "$work/boot"
mount "${out_loop}p2" "$work/root"
root_uuid=$(blkid -s UUID -o value "${out_loop}p2")
boot_uuid=$(blkid -s UUID -o value "${out_loop}p1")
root="$work/root"

rsync -aHAXx --numeric-ids \
    --exclude='/dev/*' --exclude='/proc/*' --exclude='/sys/*' --exclude='/run/*' \
    --exclude='/tmp/*' --exclude='/boot/efi/*' --exclude='/boot/loader/*' \
    --exclude='/etc/machine-id' --exclude='/usr/lib/nobara-desktops/' \
    --exclude="/usr/lib/modules/$kernel_release" \
    "$source_root/" "$root/"
mkdir -p -- "$root"/{boot/efi,dev,proc,sys,usr/lib/modules}
rm -f -- "$root/etc/fstab" "$root/etc/machine-id"
touch -- "$root/etc/machine-id"
printf 'UUID=%s / ext4 defaults 0 1\nUUID=%s /boot/efi vfat umask=0077 0 2\n' \
    "$root_uuid" "$boot_uuid" > "$root/etc/fstab"

# Set the desktop OS name while retaining Nobara's RPM and repository identity.
{
    printf 'NAME="Retrobara"\nPRETTY_NAME="Retrobara 44"\n'
    sed -e '/^NAME=/d' -e '/^PRETTY_NAME=/d' "$root/usr/lib/os-release"
} > "$work/os-release"
rm -f -- "$root/etc/os-release"
install -m0644 -- "$work/os-release" "$root/etc/os-release"

# A refreshed Nobara USB can already have this release from an earlier build.
# Install the complete matching tree for the reference kernel in the output.
rsync -aH --no-owner --no-group --exclude=build --exclude=source \
    "${module_dirs[0]}" "$root/usr/lib/modules/$kernel_release/"
cp -- "$work/ref-boot/bzImage" "$root/boot/vmlinuz-$kernel_release"

# The PS5 driver adjusts these blobs in memory. Use the same raw files as
# the matching Fedora kernel so it does not load the stock .xz variants.
firmware_dir=usr/lib/firmware/amdgpu
ps5_firmware=("$work/ref-root/$firmware_dir"/cyan_skillfish2_*.bin)
(( ${#ps5_firmware[@]} == 8 )) || fail "Expected the eight raw PS5 GPU firmware files in the Fedora reference."
reference_license="$work/ref-root/usr/share/licenses/amd-gpu-firmware/LICENSE.amdgpu"
firmware_license=usr/share/licenses/retrostation-ps5-firmware/LICENSE.amdgpu
[[ -s $reference_license ]] || fail "AMD GPU firmware notice missing from the Fedora reference."
mkdir -p -- "$root/$firmware_dir" "$root/etc/modprobe.d"
cp -L -- "${ps5_firmware[@]}" "$root/$firmware_dir/"
install -Dm0644 -- "$reference_license" "$root/$firmware_license"
printf 'options amdgpu dpm=0 gpu_recovery=0\n' > "$root/etc/modprobe.d/ps5-amdgpu.conf"
initrd_files=(/etc/modprobe.d/ps5-amdgpu.conf "/$firmware_license")
for firmware in "${ps5_firmware[@]}"; do
    initrd_files+=("/$firmware_dir/${firmware##*/}")
done

# Use the firmware supplied by the console's loader before probing IW620.
install -Dm0755 -- "$script_dir/ps5-iw620/load.sh" "$root/usr/local/sbin/retrostation-iw620-load"
install -Dm0644 -- "$script_dir/ps5-iw620/retrostation-iw620.service" \
    "$root/etc/systemd/system/retrostation-iw620.service"
printf 'blacklist moal\n' > "$root/etc/modprobe.d/retrostation-iw620.conf"
systemctl --root="$root" enable retrostation-iw620.service

# Keep Nobara repository definitions and override the PS5's unused NVIDIA repo.
mkdir -p -- "$root/etc/dnf/repos.override.d"
printf '[nobara-nvidia-production]\nenabled=0\n' > \
    "$root/etc/dnf/repos.override.d/80-retrostation-ps5.repo"

if ! chroot "$root" /usr/bin/rpm -q --quiet dnf-app-center nobara-updater nobara-welcome; then
    printf 'Desktop update tools are incomplete. Prepare the input as described in NOBARA-PS5-BUILD.md.\n' >&2
fi

depmod -b "$root" "$kernel_release"
mount --bind /dev "$root/dev"
mount -t proc proc "$root/proc"
mount -t sysfs sys "$root/sys"
chroot "$root" /usr/bin/dracut --force --no-hostonly --no-hostonly-cmdline \
    --install "${initrd_files[*]}" --omit-drivers 'moal mlan' --filesystems ext4 \
    "/boot/initramfs-$kernel_release.img" "$kernel_release"

cp -- "$work/ref-boot/bzImage" "$work/ref-boot/vram.txt" "$work/boot/"
cp -- "$root/boot/initramfs-$kernel_release.img" "$work/boot/initrd.img"
cp -- "$root/$firmware_license" "$work/boot/LICENSE.amdgpu"
# Keep the reference hardware flags and replace its filesystem parameters.
mapfile -t cmdline < "$work/ref-boot/cmdline.txt"
(( ${#cmdline[@]} == 1 )) || fail "Expected a single-line reference kernel command line."
read -r -a args <<< "${cmdline[0]%$'\r'}"
{
    printf 'root=UUID=%s rootfstype=ext4' "$root_uuid"
    for arg in "${args[@]}"; do
        case "$arg" in
            root=*|rootfstype=*|rootflags=*|resume=*|BOOT_IMAGE=*|initrd=*) ;;
            *) printf ' %s' "$arg" ;;
        esac
    done
    printf '\n'
} > "$work/boot/cmdline.txt"

for path in root/sys root/proc root/dev root boot; do
    umount "$work/$path"
done
losetup -d "$out_loop"
out_loop=
# Publish atomically and fail if another build already claimed the output path.
ln -T -- "$image" "$output"
printf 'Image: %s\nKernel: %s\n' "$output" "$kernel_release"
sha256sum -- "$output"
