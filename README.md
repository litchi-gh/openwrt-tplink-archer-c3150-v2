# Experimental OpenWrt port for TP-Link Archer C3150 V2

This repository contains the source patches, per-device build tooling and
installation notes for an experimental OpenWrt port to the TP-Link Archer
C3150 V2 (BCM47094, 256 MiB RAM, 32 MiB SPI-NOR).

日本語版: [README.ja.md](README.ja.md)

The port has booted from flash on one physical Archer C3150 V2. The verified
V25 configuration provides:

- four DSA LAN ports and one WAN port;
- LuCI, `rpcd`, `uhttpd` and SSH;
- two BCM4366 radios using calibration extracted from the same router;
- persistent SquashFS + JFFS2 overlay;
- USB 2.0 EHCI/OHCI and USB 3.0 xHCI;
- USB mass-storage, UAS, ext4, VFAT and exFAT kernel support.

V25 has been verified to boot normally from flash, mount JFFS2 as `/overlay`,
serve LuCI at `192.168.0.1`, and enumerate a 64 GB USB flash drive at USB 3.0
SuperSpeed as `/dev/sda`. Filesystem mounting and sustained USB I/O have not
yet been recorded as verified. Wi-Fi radio initialization was verified in the
V25 RAM test; restoration and persistence of the previous AP configuration is
the next final validation item.

This is not an upstream OpenWrt target and it does not produce a factory or
sysupgrade image. Installation is a staged serial-console procedure with a
RAM boot between the rootfs and kernel writes.

## Read this first

Flashing experimental firmware can leave the router unable to boot. A 3.3 V
UART connection and a verified full 32 MiB flash backup are prerequisites.
Never connect the UART adapter's VCC pin. Keep a hardware SPI programmer and
the original flash dump available.

The generated Wi-Fi data and firmware images are specific to one physical
router. Do not share or install another unit's `nvram.bin`, calibration data,
kernel partition, rootfs partition, or recovery images.

The repository intentionally contains no TP-Link firmware, flash dumps,
NVRAM, calibration data, generated firmware images or passwords.

## Documentation

- Build the per-device image: [English](docs/BUILD.md) / [日本語](docs/BUILD.ja.md)
- Serial console and device-data acquisition: [English](docs/SERIAL.md) / [日本語](docs/SERIAL.ja.md)
- Staged installation: [English](docs/INSTALL.md) / [日本語](docs/INSTALL.ja.md)
- Recovery: [English](docs/RECOVERY.md) / [日本語](docs/RECOVERY.ja.md)
- Hardware validation record: [English](docs/VALIDATION.md) / [日本語](docs/VALIDATION.ja.md)
- Troubleshooting: [English](docs/TROUBLESHOOTING.md) / [日本語](docs/TROUBLESHOOTING.ja.md)
- GitHub publishing checklist: [English](docs/PUBLISHING.md) / [日本語](docs/PUBLISHING.ja.md)
- Contributing: [English](CONTRIBUTING.md) / [日本語](CONTRIBUTING.ja.md)
- Security and private device data: [English](SECURITY.md) / [日本語](SECURITY.ja.md)

## Source baseline

- OpenWrt commit: `9f62ca8ff14d701928b425b53d0093de80eb0df6`
- Linux: `6.12.108`
- Target: `bcm53xx/generic`
- Device compatible: `tplink,archer-c3150-v2`

The build script also pins all five feed commits. It refuses a different
OpenWrt revision, missing device inputs, dirty tracked source tree, incomplete
DTS patch, incorrect kernel configuration, oversized images and incomplete
LuCI/Wi-Fi/USB runtime files.

## Repository layout

```text
build.sh                 reproducible V25 builder and artifact checks
input/                   local per-device inputs; ignored by Git
patches/                 OpenWrt and Linux changes
scripts/                 NVRAM sanitizer and CFE RAM-test trampoline
docs/                    build, install, recovery and validation notes
out/                     generated artifacts; ignored by Git
```

## Licensing

Original build scripts, source code and patches in this repository are
licensed under GPL-2.0-only. OpenWrt packages and redistributed upstream
components retain their respective licenses. TP-Link firmware and device data
are not included.
