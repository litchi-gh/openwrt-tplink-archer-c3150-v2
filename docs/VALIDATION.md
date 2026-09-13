# Hardware validation record

Japanese version: [VALIDATION.ja.md](VALIDATION.ja.md)

The following results were observed on one physical TP-Link Archer C3150 V2.
They establish the current scope of the port; they are not a claim about every
regional or hardware revision.

## Verified in V25

- normal boot through the stock double-CFE path;
- Linux 6.12.108 on both ARM Cortex-A9 CPUs;
- two 128 MiB memory banks (`0x00000000` and `0x88000000`);
- BCM53012 switch, four LAN interfaces and WAN interface;
- `br-lan` at `192.168.0.1/24` with a 1 Gbit/s wired link;
- SquashFS root and writable JFFS2 overlay after the second boot;
- matching full kernel partition SHA-256 after `mtd` write;
- `rpcd` and `uhttpd` running and LuCI reachable;
- both BCM4366 radios initialized with per-device sanitized board data;
- EHCI, OHCI and xHCI host controllers initialized;
- USB 3.0 root hub and a Phison 64 GB flash drive enumerated at SuperSpeed;
- `/dev/sda`, `/dev/sda1` and `/dev/sda5` created.

## Verified in the preceding V23 build

- 2.4 GHz and 5 GHz APs configured through LuCI;
- both SSIDs visible to clients;
- Wi-Fi configuration survived a normal reboot;
- wired LAN and LuCI remained reachable after reboot.

## Still to record for V25

- restored AP configuration surviving a V25 normal reboot;
- mounting a known ext4, VFAT or exFAT USB filesystem;
- write/read checksum test and safe unmount;
- sustained USB 2.0 and USB 3.0 throughput;
- WAN routing, NAT and firewall behavior;
- LEDs, buttons and WPS;
- reset-to-default behavior;
- upgrade path beyond the staged manual install;
- other regional or hardware variants.

## Public builder verification

The source-only public builder completed from a clean invocation using the
same private device inputs as the hardware-tested V25 build. Its zImage,
compressed kernel payload, 4 MiB kernel partition, RAM-test image and both
stock recovery files matched the tested artifacts byte for byte.

The extracted root filesystem tree also matched. The SquashFS image hash is
not reproducible across rebuilds because APK records the compressed package
sizes in `/lib/apk/db/installed`; those `S:` values varied by a few bytes while
the installed files, paths, modes, owners and symlink targets were identical.
Validation therefore checks the root filesystem structure and required
contents instead of publishing a fixed SquashFS hash.

## Known boot messages

`keep_bootcon` and decompressor debugging intentionally duplicate many early
kernel messages. The inactive third PCIe host and the DSA CPU-port phylink
warnings are present in the successful boot log. Neither prevented the
verified LAN, Wi-Fi or USB functions listed above.
