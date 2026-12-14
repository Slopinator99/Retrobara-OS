# RetroStation OS

> One console. Generations of gaming.

**Revision:** 0.2 — upstream reuse and native networking

**Status:** Concept / pre-alpha  
**Base:** Nobara Linux (Fedora-based)  
**Target:** PlayStation 5 consoles compatible with PS5 Linux  
**Architecture:** x86-64  
**Distribution model:** Free, open-source project; working name subject to change.

## 1. Vision

Build a dedicated PS5 Linux distribution focused on retro emulation, combining Nobara's gaming-oriented software stack with a Batocera-inspired, controller-first experience. Emulators should be preinstalled and configured so users can import their own games and play without using a terminal.

Modern Linux PC gaming and a full desktop are secondary goals, not prerequisites for the first release.

## 2. Objectives

- Boot directly into ES-DE with DualSense navigation.
- Provide preinstalled emulators, sensible defaults, save states and per-game profiles.
- Support local game imports, artwork scraping and optional RetroAchievements.
- Provide safe updates, recovery and persistent user data.
- Ship native Wi-Fi drivers and controller-friendly network configuration.
- Optimize graphics, audio, input and thermal behavior for supported PS5 hardware.
- Publish reproducible images, source code and hardware compatibility documentation.

## 3. Technical architecture

```text
PS5 Linux loader (compatible console and firmware required)
  └── PS5-compatible Linux kernel + hardware support
      └── Nobara root filesystem
          ├── Mesa / Vulkan / OpenGL / PipeWire / SDL
          ├── ES-DE + RetroArch + standalone emulators
          ├── KDE Plasma desktop
          └── Optional Steam / Gamescope / Proton
```

| Component | Proposed choice |
|---|---|
| Distribution base | Nobara Linux, pinned to a tested release |
| Kernel | Known-working PS5 Linux kernel initially; selectively integrate Nobara patches later |
| Package management | RPM / DNF; dedicated PS5 hardware package repository |
| Graphics | Compatible Mesa, AMDGPU and RADV stack |
| Desktop | KDE Plasma; Wayland or X11 according to driver support |
| Frontend | ES-DE with custom theme |
| Audio | PipeWire |
| Image format | Compressed disk image compatible with the upstream loader |
| Updates | Signed packages, tested release channels and recovery path |

Do not assume the stock Nobara kernel, installer or bootloader works on PS5. Begin with a Nobara userspace on a known-working PS5 kernel and validate ABI, firmware, graphics and userspace compatibility.

## 4. Operating modes

### Retro Mode (default)

Full-screen ES-DE, automatic controller mapping, game library browsing, emulator launching and return-to-menu behavior. Provide original-resolution, enhanced-resolution and performance presets where supported.

### Desktop Mode

KDE Plasma for file management, networking, emulator configuration, diagnostics and development.

### PC Gaming Mode (later milestone)

Steam Big Picture or Gamescope session, Proton-GE, Wine, Lutris, Heroic, MangoHud and GameMode where compatible. PC gaming is optional and must not compromise the core retro experience.

## 5. Emulator catalog

The following is a proposed bundle, not a verified compatibility list. Distribution rights and package availability must be checked before bundling each component.

| Platform | Emulator | Priority |
|---|---|---|
| Atari 2600 | Stella | Core |
| NES | Mesen | Core |
| SNES | Snes9x / bsnes | Core |
| Game Boy / GBC / GBA | mGBA | Core |
| Nintendo 64 | Mupen64Plus | Core |
| Nintendo DS | melonDS | Core |
| Sega Master System / Mega Drive / CD | Genesis Plus GX | Core |
| Sega Saturn | Beetle Saturn | Core |
| Dreamcast | Flycast | Core |
| PlayStation | DuckStation or suitable RetroArch core | Core |
| PSP | PPSSPP | Core |
| Arcade | MAME / FBNeo | Core |
| DOS | DOSBox Staging | Core |
| Classic adventure games | ScummVM | Core |
| PlayStation 2 | PCSX2 | Advanced |
| GameCube / Wii | Dolphin | Advanced |
| Nintendo 3DS | Azahar | Advanced |
| Wii U | Cemu | Advanced |
| PlayStation 3 | RPCS3 | Experimental until tested |
| PS Vita | Vita3K | Experimental until tested |
| Xbox | xemu | Experimental until tested |
| Xbox 360 | Xenia | Research only; Linux compatibility to establish |

Prefer RetroArch cores for classic systems and standalone emulators for advanced systems. Offer optional installation instead of bundling where licensing or maintenance requires it. No performance guarantees until measured on actual hardware.

## 6. PS5-specific engineering

- Validate supported console revisions, firmware and loader versions against upstream documentation.
- Test GPU acceleration, Vulkan/OpenGL, HDMI output, audio, USB, Bluetooth and storage.
- Validate DualSense wired input first; wireless input and multiplayer follow.
- Preserve upstream thermal protections; do not override fan behavior without validation.
- Test sustained loads, temperatures, frame pacing and emulator stability.
- Keep hardware-specific kernel, modules, firmware and graphics dependencies versioned together.
- Prevent ordinary updates from replacing the validated PS5 kernel or breaking the boot path.
- Use dedicated Linux storage where supported; never overwrite console system storage by default.
- Document safe shutdown, recovery and return to the original console environment.

### Native Wi-Fi (required)

Reuse the existing PS5 Linux wireless support rather than developing a new driver.

| Hardware | Chipset | Driver |
|---|---|---|
| Original PS5 and some Slim units | Marvell IW620 | PS5-patched NXP mwifiex (moal/mlan) |
| Most Slim units | MediaTek MT7961 | mt7921e |
| PS5 Pro | MediaTek MT7925 | mt7925e |

- Detect actual PCI hardware IDs, not just console model names.
- Prefer the existing PS5 kernel RPM with bundled IW620 support; otherwise build the pinned upstream module against the exact kernel version.
- Use the existing loader/first-boot firmware staging mechanism where applicable; do not redistribute unauthorized proprietary firmware.
- Integrate NetworkManager and a controller-accessible Wi-Fi setup; retain Ethernet fallback.
- Validate scanning, WPA2/WPA3 where supported, reconnect after reboot, sustained transfers and Bluetooth coexistence.
- Test wireless operation after every kernel update and rollback. No manual driver compilation should be required by users.

### Upstream-first porting strategy

Use PS5 Bazzite Deck and the upstream Fedora image as reference implementations, not as replacements for the Nobara base. Bazzite demonstrates a Fedora-family PS5 port with kernel RPMs, Wi-Fi integration and loader/firmware handling. Its bootc update model is not directly interchangeable with Nobara's DNF workflow.

1. Establish a hardware baseline using a known-working PS5 Linux image.
2. Review Bazzite's build scripts, pinned kernel and driver patches, firmware staging, graphics configuration, services and recovery design.
3. Evaluate the upstream Fedora image builder for reusable rootfs and disk-image assembly logic.
4. Boot Nobara userspace using the validated PS5 kernel and matching modules before merging any Nobara-specific kernel patches.
5. Adapt RPM packaging and DNF update hooks to synchronize the kernel, initramfs and loader boot partition. Preserve a known-good recovery set.
6. Reuse compatible upstream fixes for Wi-Fi, Bluetooth, HDMI, GPU, cooling and storage. Avoid competing fan or clock-control services.
7. Record source URLs, exact commits, licenses, patch provenance and test results; contribute fixes upstream when practical.

The existence of these ports reduces engineering uncertainty but does not establish Nobara compatibility. Reference: [PS5 Linux image guide](https://wiki.ps5-linux.eu/getting-started/which-image/), [Wi-Fi documentation](https://wiki.ps5-linux.eu/hardware/wifi-bluetooth/), [kernel sources](https://wiki.ps5-linux.eu/advanced/kernel-sources/), [package repository](https://wiki.ps5-linux.eu/advanced/package-repository/).

## 7. User experience and data

Proposed persistent layout (subject to image design):

```text
~/RetroStation/
├── roms/<system>/
├── bios/
├── saves/
├── states/
├── screenshots/
├── artwork/
└── profiles/
```

Support USB and optional SMB imports, configurable controller hotkeys, clear missing-BIOS messages, per-game settings, backup/export of saves and accessible recovery options. Network services should be opt-in and securely configured. Keep user data separate from replaceable system components where practical.

## 8. Repository structure

```text
retrostation-os/
├── README.md
├── PROJECT.md
├── LICENSE
├── build/             # Rootfs and image assembly
├── kernel/            # Patch references and build configuration
├── packages/          # RPM specs and package manifests
├── configs/           # ES-DE, emulator and desktop defaults
├── scripts/           # Setup, diagnostics and recovery
├── themes/            # Original frontend assets
├── tests/             # Smoke tests and hardware test plans
├── docs/              # Installation and compatibility guides
└── .github/workflows/ # Build and validation automation
```

Use version-pinned manifests, checksums, build logs and CI for userspace/image builds. Hardware validation requires real PS5 testing; CI alone cannot certify compatibility.

## 9. Development roadmap

### Phase 0 — Feasibility

- [ ] Select a supported PS5 test unit and record its firmware and loader version.
- [ ] Boot the upstream reference Linux image and record a baseline.
- [ ] Audit PS5 Bazzite Deck and upstream Fedora image builders; record reusable components and pinned revisions.
- [ ] Build a minimal Nobara root filesystem.
- [ ] Boot Nobara userspace with the compatible PS5 kernel.
- [ ] Verify accelerated rendering, storage, display, input and thermal safety.
- [ ] Integrate existing Wi-Fi drivers and validate native wireless connectivity on the test unit.

**Exit criterion:** Repeatable boot, working hardware acceleration and native Wi-Fi on at least one documented configuration.

### v0.1 — Proof of concept

- [ ] Build a reproducible development image.
- [ ] Install ES-DE, RetroArch and KDE Plasma.
- [ ] Configure wired DualSense and automatic frontend startup.
- [ ] Launch and exit representative classic games using lawful test content.
- [ ] Document installation and recovery.

### v0.2 — Retro gaming alpha

- [ ] Package core emulators and controller defaults.
- [ ] Implement game imports, persistent saves and library scanning.
- [ ] Validate audio, frame pacing and extended gameplay.
- [ ] Add backup and restore support.

### v0.3 — Advanced emulation

- [ ] Integrate PCSX2, Dolphin, Azahar and Cemu.
- [ ] Evaluate RPCS3, Vita3K and xemu separately.
- [ ] Publish per-game benchmarks and compatibility results.

### v0.5 — Console experience beta

- [ ] Create original branding and ES-DE theme.
- [ ] Add controller-friendly settings and mode switching.
- [ ] Implement signed updates and tested rollback/recovery, including wireless driver and boot partition regression tests.
- [ ] Evaluate optional Steam gaming mode.

### v1.0 — Stable release

- [ ] Publish signed images and checksums.
- [ ] Publish tested hardware/firmware matrix and known limitations.
- [ ] Complete licensing audit and source distribution obligations.
- [ ] Validate installation, upgrades, recovery and save preservation.
- [ ] Publish contribution and issue-reporting guides.

## 10. Release acceptance criteria

A stable release must boot reliably on every advertised configuration, launch and exit all advertised core emulators, preserve user saves across updates, pass sustained-load thermal testing, and provide a documented recovery path. Record exact kernel, Mesa, emulator and loader versions in each test report. Native Wi-Fi must work without manual compilation on every advertised wireless chipset, including after updates and rollback. Advertise only tested capabilities.

## 11. Risks and open decisions

| Risk / decision | Mitigation or next action |
|---|---|
| Nobara has not been validated on PS5 for this project | Make rootfs boot and acceleration the first gate |
| Firmware-dependent Linux access | Publish an upstream-grounded compatibility matrix |
| Kernel/Mesa incompatibility | Pin validated components and stage updates |
| Thermal or storage issues | Use conservative defaults and hardware testing |
| Emulator licensing | Audit each package and provide optional installs when necessary |
| Maintenance burden | Minimize downstream patches and automate builds |
| Project name and branding | Working name only; check trademarks before release |
| Final base release and project license | Decide after feasibility and dependency audit |

## 12. Legal and distribution policy

Do not distribute commercial ROMs, copyrighted BIOS files, proprietary console keys or unauthorized firmware. Users supply their own lawfully obtained content. Respect upstream software licenses, notices, source obligations and trademarks. Use original branding and clearly state that this is an unofficial project, not affiliated with Sony or Nobara.

## 13. Upstream starting points

- Nobara: https://nobaraproject.org/
- PS5 Bazzite Deck: https://github.com/VivaLaVent/ps5-bazzite-deck
- Bazzite build script: https://github.com/VivaLaVent/ps5-bazzite-deck/blob/main/build.sh
- PS5 Linux kernel patches: https://github.com/ps5-linux/ps5-linux-patches
- PS5 Linux image builder: https://github.com/ps5-linux/ps5-linux-image
- PS5 Linux Wi-Fi: https://github.com/ps5-linux/ps5-linux-mwifiex
- PS5 Linux tools: https://github.com/ps5-linux/ps5-linux-tools
- PS5 Linux Wiki: https://wiki.ps5-linux.eu/
- PS5 Linux loader: https://github.com/ps5-linux/ps5-linux-loader
- ES-DE: https://es-de.org/
- RetroArch: https://www.retroarch.com/
- Batocera (UX inspiration): https://batocera.org/

These are starting references, not a verified current compatibility assessment.

## 14. Immediate next step

Audit the Bazzite and Fedora PS5 ports, establish the PS5 Linux reference baseline (including Wi-Fi), then build and boot a minimal Nobara root filesystem using the same validated kernel. Do not spend time on branding or the complete emulator bundle until that feasibility gate passes.
