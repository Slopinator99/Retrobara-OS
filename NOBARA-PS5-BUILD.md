# Retrobara on PS5

The first deliverable is a raw disk image with a Nobara 44 root filesystem and the matching PS5 kernel and modules from the upstream Fedora image. The image is for a hardware smoke test and boots to the account or desktop configured in the input Nobara tree. The frontend is a separate project.

## Reference inputs

- [PS5 Linux images](https://github.com/ps5-linux/ps5-linux-image/releases). The initial Fedora reference was recorded against the December 9, 2026 release, which lists builder revision `b88ac4e`, kernel `7.3.3`, and patches `da36fbe`. See the checkpoint below for the current checksum discrepancy.
- [Nobara 44 Desktop](https://nobaraproject.org/download.html). The initial source is the December 4, 2026 Desktop ISO. Verify it against Nobara's published checksum.
- [PS5 Linux launcher interface](https://wiki.ps5-linux.eu/getting-started/loader/). Record the exact launcher build, console model and firmware used for the Fedora and Nobara trials.

## Build on Linux

Use an x86-64 Linux host or VM with loop devices, root privileges, and enough free space for both source images and the output. The script uses Bash, util-linux, rsync, file, udev, kmod, dosfstools and e2fsprogs.

1. Decompress the Fedora reference to `ps5-fedora.img`. The script expects a single-distro image with FAT boot and ext4 root partitions.
2. Install Nobara 44 Desktop in a disposable VM and create a local test account. Shut it down and mount its root filesystem on the build host. If the install uses separate filesystems or subvolumes for `/usr`, `/var` or the test user's home, gather them into a single offline staging tree on a Linux filesystem using `rsync -aHAX --numeric-ids`. The builder copies one filesystem. Use a fresh install and omit secrets, saved Wi-Fi networks and personal files.
3. Build the image. The last argument is the output size in GiB.

   ```bash
   sudo bash build-nobara-ps5.sh ps5-fedora.img /mnt/nobara-root ps5-nobara-test.img 24
   ```

The builder creates a new GPT disk image, copies the reference kernel and modules, regenerates the initramfs inside Nobara, and writes the four launcher files to the FAT partition. It preserves the reference hardware flags and replaces the root filesystem arguments. The script prints the output SHA-256.

The first image uses the installed Nobara Mesa and firmware packages. PS5-specific firmware staging, graphics overrides and update integration still require hardware evidence. Keep the kernel and userspace fixed between tests. Use the same console and launcher for both images.

## Base for the next image

The working PS5 USB was updated after the HDMI retest. Use a raw backup of that drive as the next build's Nobara userspace source, including its installed packages and the RPM database. Shut down the PS5 cleanly before capturing the drive. Record the backup checksum, the running PS5 kernel version and the hashes of the working FAT boot files. Keep this full backup private as a recovery image.

Use the [read-only disk builder](build-from-nobara-disk.sh) with a snapshot of the updated drive and a verified Fedora PS5 kernel reference. The builder copies the userspace and installs kernel modules from the same reference as the output kernel, including when that release is already present in the input. Verify the chosen reference against the working USB's kernel before building. Boot-test the generated image because its initramfs is regenerated.

For a distributable image, prepare a sanitized copy of the updated root. Remove personal data, saved connections, credentials, machine-specific identifiers and console-supplied firmware from the copy. Include any unused NVIDIA driver and CUDA packages in the [package removal proposal](#reduce-the-initial-install-size). Keep the AMDGPU, Mesa and Vulkan packages and the firmware the PS5 needs. The builder disables the Nobara NVIDIA production repository.

## Reduce the initial install size

Use the working 32 GiB Wi-Fi image as the baseline. For the next build, measure the space used by the installed system and the size of the raw image separately. On a writable copy, review the largest installed packages and preview the DNF removal transaction. Send the maintainer the proposed package list, why each package is a candidate, the estimated space savings, and any packages DNF would also remove. Wait for approval before applying the removal transaction. If the transaction changes, send the revised list for approval. Clear downloaded package caches before capturing the image.

Keep KDE, the PS5 graphics and networking stack, Bluetooth support, and the Nobara update tools. Choose a smaller image size after measuring how much free space a full Nobara update needs. Verify that the smaller image boots, connects over Wi-Fi, and can complete an update and reboot. Record the installed size, raw image size, and free space before and after the update.

## Record the first hardware test

| Check | Fedora reference | Nobara candidate |
|---|---|---|
| Cold boot reaches login twice | Pending | Boot confirmed on the 32 GiB Wi-Fi image. Repeat test pending. |
| Root filesystem and boot partition mount | Pending | Pending |
| HDMI display and hardware-accelerated rendering | Pending | Pending |
| Wired input | Pending | Pending |
| Native Wi-Fi scan, join and reconnect after reboot | Pending | Connected on the 32 GiB Wi-Fi image. Reconnect pending. |

Record `uname -r`, `findmnt`, `lspci -nnk`, `nmcli device status` and the renderer from `glxinfo -B` or `vulkaninfo --summary` when available. If Nobara fails a check that Fedora passes, keep the same reference kernel and collect the relevant boot or driver logs before changing the image.

## Local checkpoint, 2026-12-13

- Fedora release metadata recorded at download lists build `20261209-185643` and patch set `da36fbe`. The local `ps5-fedora.img.xz` SHA-256 is `8776b6a4406a8ff465ab452aa47d3cb846a72b1d2c7e57caa0a5551891ad15ff`.
- The December 14 provenance check found that the [current upstream release page](https://github.com/ps5-linux/ps5-linux-image/releases/tag/latest) lists `67038cab5e738bd2ad54950c5882e7f9c5196340a941b66c79eb1fe8c2b5fc80` for the Fedora archive. Resolve the mismatch and verify the corresponding source for the locally used binaries before publishing an image.
- Decompressed ps5-fedora.img is 12582912000 bytes. Local SHA-256 is 5a352a46c0667f6707a85cb0f4f0ed18f7c663e09f08b4936ebc44f3f633c952.
- Read-only inspection confirmed GPT p1 ext4 (fedora), p2 FAT (boot), bzImage and modules 7.3.3. Run from the project directory with sudo unshare --mount --propagation private bash inspect-fedora-ps5.sh ps5-fedora.img.
- Reference flags include selinux=0 and mitigations=off. The builder retains these for the isolated hardware trial. Keep sensitive data off the test system.
- Use a dedicated test VM for the fresh Nobara install. Leave existing Linux projects, host packages and older VM disks untouched. Run the builder in a private mount namespace with sudo unshare --mount --propagation private bash build-nobara-ps5.sh ps5-fedora.img /mnt/nobara-root ps5-nobara-test.img 24.
- Nobara-44-Desktop-2026-12-04.iso downloaded and verified against the official SHA-256 file (0d2c5426370645b6590ac785607cc9d7d858dd54385ebc4d987887af2e8124ea).
- VirtualBox VM PS5-Nobara44-Test registered, powered off, EFI, 4 vCPU, 8192 MiB RAM, network disabled, empty dynamic 40 GiB test.vdi and verified ISO attached. Next step is installation with a local test account. No candidate image yet.

## Resume from the dedicated VM

The verified ISO boots in PS5-Nobara44-Test. VirtualBox unattended detection does not support this ISO. Select KDE Plasma in the Desktop ISO's installer and install on the VM's 40 GiB test.vdi. Use a single ext4 root, with the EFI partition mounted separately and the test user's home on the root filesystem. This layout can be read by the existing WSL kernel. Create a disposable local account and shut down the guest cleanly.

From PowerShell in the project directory, convert the powered-off VM disk into a new raw file.

```powershell
& 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe' clonemedium disk '.\PS5-Nobara44-Test\test.vdi' '.\nobara-vm.raw' --format RAW
```

From Linux in the same project directory, build from the read-only VM root.

```bash
sudo unshare --mount --propagation private bash build-from-nobara-disk.sh ps5-fedora.img nobara-vm.raw ps5-nobara-test.img 24
```

## Build KDE Plasma directly from the Desktop ISO

The Nobara 44 Desktop ISO bundles Tessel, KDE Plasma and GNOME. The live session uses Tessel. The ISO build below stages the filesystem Calamares uses and runs Nobara's bundled offline KDE installation recipe, which installs Plasma and selects Plasma Login. It adds a local `ps5test` administrator with a generated password, printed after a successful build. This path avoids the live desktop rendering issue seen in VirtualBox.

```bash
sudo unshare --mount --propagation private bash build-from-nobara-iso.sh \
  ps5-fedora.img Nobara-44-Desktop-2026-12-04.iso ps5-nobara-kde-test.img 32
```

## KDE candidate, 2026-12-14

- Built `ps5-nobara-kde-test.img` (32 GiB) with Nobara 44, KDE Plasma 6.8.3, Plasma Login, and the upstream PS5 kernel 7.3.3.
- The local `ps5test` password was updated after the build. The current image SHA-256 is `9263ec7bd5e9d57ada2b1a4d22eb522940d9f3e6f4177a37c6cd4edc58ab87f2`.
- Read-only inspection verified the FAT32 boot and ext4 root partitions, UUIDs in `cmdline.txt` and `fstab`, the PS5 kernel and VRAM hashes against the Fedora reference, and the contents of the generated initramfs.
- On the first hardware test, the loader detected the installation and the monitor lost its signal. Replacing the default display mode with `amdgpu.force_1080p=1` did not restore the picture.

## HDMI retest

The original Nobara initramfs contains AMDGPU and XZ-compressed Cyan Skillfish firmware. The Fedora reference keeps AMDGPU out of its initramfs and has eight raw Cyan Skillfish firmware files on its root filesystem. The [upstream Bazzite build](https://github.com/ps5-linux/ps5-linux-image/blob/main/distros/bazzite/build-rootfs.sh) documents an AMDGPU crash when the patched driver writes into the buffer used for XZ-compressed firmware. It also sets `dpm=0 gpu_recovery=0`.

The working Bazzite USB also loads AMDGPU early. Its initramfs contains all eight uncompressed Cyan Skillfish files, while the original Nobara initramfs contains all eight in XZ form. Both USBs specify the same VRAM value. Both kernels report 7.3.3, but the Bazzite USB contains the November 18 build and the Nobara USB contains the December 9 build. The builder now installs the raw files and module options into both the root filesystem and the initramfs. A full rebuild and a hardware test are pending.

The replacement `nobara-hdmi-retest/initrd.img` was installed and checksum-verified on the Nobara USB. It adds the eight raw firmware files and AMDGPU options to the existing initramfs. The original boot files are backed up in `nobara-boot`. The working USB's boot files are in `bazzite-boot`.

Replacement initrd SHA-256 `e2ad0abca0402da461abbc5f259fafe6123270de38a5fa4188cbfdcc71522137`.

## Wi-Fi status

The original KDE test image included NetworkManager, the Marvell IW620 `moal` and `mlan` modules for kernel `7.3.3`, and the MediaTek `mt7921e` and `mt7925e` modules with their firmware. The original build predated IW620 firmware staging. [PS5 Linux Wi-Fi documentation](https://wiki.ps5-linux.eu/troubleshooting/wifi/)

The builder installs an IW620 staging service. It checks for PCI device `1b4b:2b56`, stages a firmware file supplied on the FAT boot volume at `lib/nxp/pcieuartiw620_combo_v1.bin`, and loads `moal` before NetworkManager starts. The firmware comes from the user's console or loader setup.

The 32 GiB Wi-Fi image booted and connected over Wi-Fi on the test console. Reconnect after reboot still needs a repeat test. The image contains BlueZ and KDE's Bluedevil, and Bluetooth pairing, reconnect, and operation alongside Wi-Fi still need a hardware test.

## DNF App Center and system updates

Inspection of the 32 GiB Wi-Fi image found `nobara-welcome` and `nobara-updater`. The `dnf-app-center` package was absent. Nobara uses DNF App Center for its graphical update workflow, including the entry point in Welcome. [Nobara updater documentation](https://wiki.nobaraproject.org/general-usage/troubleshooting/update-system)

For the next image, prepare a writable clone of the updated drive and install the frontend from the Nobara repositories before capturing the build input. The image builder runs offline and reports missing desktop packages.

```bash
sudo dnf5 install --refresh dnf-app-center nobara-updater nobara-welcome
rpm -q dnf-app-center nobara-updater nobara-welcome
```

Before marking desktop updates ready, open DNF App Center from KDE and use **Update my system** in Welcome. Verify that they open and load repository metadata over Wi-Fi. Test an update on a disposable PS5 USB, reboot, and verify that the Retrobara name, PS5 kernel, modules, and FAT boot files still work together. Use Nobara's update workflow for this test. [Nobara offline updates](https://github.com/Nobara-Project/nobara-core-packages/blob/main/nobara-updater/OFFLINE_UPDATES.md)

Future builds display **Retrobara 44** via `/etc/os-release` and keep Nobara's distribution ID and release metadata for package compatibility.

## Wi-Fi diagnostics

To identify the Wi-Fi chipset and check whether it bound to a driver, run:

```bash
lspci -nnk | grep -iEA3 'network controller|1b4b:2b56|14c3:7961|14c3:7925'
nmcli device status
sudo journalctl -k -b --no-pager | grep -iE 'moal|mlan|mwifiex|mt792[15]|iw620'
```

## Updated-drive candidate, 2026-12-15

The private raw backup of the updated PS5 USB was cloned before making package changes. The clone retained Plasma 6.8.4, Mesa 26.3.2 and kernel 7.3.3. An offline transaction removed 18 NVIDIA-specific RPMs, including its CUDA libraries and GPU firmware, and disabled the NVIDIA repositories. Package and module checks verified that the AMD graphics stack and PS5 Wi-Fi modules survived the transaction. The FAT32 boot partition matched the backup byte for byte. Boot-test the new copy on the PS5 with the original USB disconnected.
