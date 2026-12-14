#!/usr/bin/env bash
set -euo pipefail

# The loader can provide the console's firmware on the mounted boot volume.
# The image does not distribute that firmware.
for device in /sys/bus/pci/devices/*/modalias; do
    [[ -r $device ]] || continue
    read -r alias < "$device"
    [[ ${alias,,} == pci:v00001b4bd00002b56* ]] || continue

    firmware=nxp/pcieuartiw620_combo_v1.bin
    source="/boot/efi/lib/$firmware"
    destination="/usr/lib/firmware/$firmware"
    if [[ -s $source ]] && ! cmp -s -- "$source" "$destination"; then
        install -Dm0644 -- "$source" "$destination"
    fi
    if [[ ! -s $destination ]]; then
        printf 'PS5 IW620 firmware is missing from %s\n' "$source"
        exit 0
    fi
    exec /usr/sbin/modprobe moal "fw_name=$firmware"
done
