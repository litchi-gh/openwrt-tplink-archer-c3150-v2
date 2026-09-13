# Per-device build

Japanese version: [BUILD.ja.md](BUILD.ja.md)

## Requirements

- x86-64 Linux; Ubuntu under WSL2 was used for the verified build;
- a normal user account, not `root`;
- OpenWrt build prerequisites, Git and Python 3;
- enough free disk space for a complete OpenWrt build;
- the per-device inputs described in [`input/README.md`](../input/README.md).

See [Serial console and device-data acquisition](SERIAL.md) before obtaining
those private inputs from a stock unit.

Do not place the working tree on a case-insensitive Windows filesystem. Keep
the OpenWrt checkout in the WSL Linux filesystem, for example
`~/openwrt-c3150`.

## Prepare OpenWrt

```sh
git clone https://github.com/openwrt/openwrt.git ~/openwrt-c3150
git -C ~/openwrt-c3150 checkout 9f62ca8ff14d701928b425b53d0093de80eb0df6
cd ~/openwrt-c3150
./scripts/feeds update -a
```

The builder pins these feed commits before package installation:

| Feed | Commit |
|---|---|
| packages | `16aaa680ddbec779c8f5623d917cfcd32ab1f1a4` |
| luci | `842f055efb1560e6f320629ea4f121d671a14586` |
| routing | `4b9891b9136259f93294a424507ed24c5e8c1cbd` |
| telephony | `5d68d53c160a325ea9d03fce393e051573bcc736` |
| video | `644a66261288b4a95dbc6e46fe805d33cb9f71d9` |

If a feed checkout does not contain its pinned commit, fetch that commit from
the feed's configured origin before running the build. Do not substitute a
newer feed head and call the result V25.

## Prepare inputs

Create `input/` beside `build.sh` and copy data from the same router:

```text
input/nvram.bin          0x00010000 bytes
input/stock-kernel.bin   0x00400000 bytes
input/stock-flash.bin    0x02000000 bytes
input/radio-macs.txt     two physical Wi-Fi MAC addresses
```

Check their sizes and record hashes:

```sh
stat -c '%n %s bytes' input/nvram.bin input/stock-kernel.bin input/stock-flash.bin
sha256sum input/nvram.bin input/stock-kernel.bin input/stock-flash.bin
```

Record the physical radio addresses from the stock firmware before replacing
it, then create:

```text
RADIO1_MAC=AA:BB:CC:DD:EE:01
RADIO2_MAC=AA:BB:CC:DD:EE:02
```

Do not copy the example values. Broadcom's prefixed NVRAM `macaddr` fields can
contain template values; the build therefore requires independently observed
physical radio addresses and replaces those two fields explicitly.

`nvram.bin` is processed locally. The sanitizer keeps only the two PCI path
selectors and prefixed radio calibration templates. It rejects common router
configuration and credential keys. The generated file still contains unique
radio MAC addresses and calibration, so it remains private inside `out/`.

## Build

```sh
chmod +x build.sh scripts/extract-brcmfmac-nvram.py
OPENWRT_DIR="$HOME/openwrt-c3150" ./build.sh
```

The build downloads OpenWrt source packages when they are not already cached.
It never connects to or modifies the router.

Optional paths:

```sh
OPENWRT_DIR=/path/to/openwrt \
INPUT_DIR=/private/device-inputs \
OUTPUT_DIR=/private/build-output \
./build.sh
```

## Expected output

The successful build ends with `V25 MATCHED PERSISTENT USB BUILD OK` and writes
artifacts under `out/`:

| Artifact | Use |
|---|---|
| `*.rootfs-partition.bin` | Exact `0x1a80000` image written to `flash0.rootfs` |
| `*.ram-test.bin` | Raw CFE RAM test; never flash it |
| `*.kernel-full-4MiB.bin` | Exact `0x400000` kernel partition; write only with OpenWrt `mtd` |
| `*.rootfs.squashfs` | Unpadded root filesystem reference |
| `*.kernel-payload.lzma` | Kernel payload reference; not a standalone boot command input |
| `*.RECOVERY.bin` | Recovery files derived from this router's own inputs |
| `SHA256SUMS` | Per-build hashes with portable relative filenames |
| `openwrt.config` | Complete resolved OpenWrt configuration |

Hashes from another router or a different build are not expected to match,
because the rootfs contains per-device radio data.

## What the builder verifies

The builder checks the exact OpenWrt and feed revisions, DTS hunk integrity,
split 256 MiB memory map, USB power GPIOs, USB 3.0 PHY, protected flash
partitions, target kernel configuration, LuCI runtime, BCM4366 firmware,
sanitized board data, USB/storage/filesystem modules, ARM zImage magic,
appended DTB, SquashFS metadata, partition sizes, CFE load bounds, LZMA
round-trip and the TP-Link kernel header layout.
