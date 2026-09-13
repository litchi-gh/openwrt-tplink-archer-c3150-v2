# Staged installation

Japanese version: [INSTALL.ja.md](INSTALL.ja.md)

This procedure erases the existing rootfs and JFFS2 overlay. Save configuration
and verify recovery files first. Commands and filenames below use the generated
names in `out/`; shorter TFTP aliases may be used if their SHA-256 remains the
same.

## Preconditions

- exact model: TP-Link Archer C3150 V2;
- working 3.3 V serial console at 115200 8N1;
- verified 32 MiB flash backup from this router;
- CFE TFTP communication already tested;
- PC Ethernet set to `192.168.0.2/24` and connected directly to a LAN port;
- USB devices disconnected for the initial boot;
- all generated hashes checked against `out/SHA256SUMS`.

Do not continue if the MTD layout differs from:

```text
mtd0  0x00040000  boot
mtd1  0x00040000  reserved
mtd2  0x00400000  linux
mtd3  0x01a80000  rootfs
mtd4  0x01780000  rootfs_data
mtd5  0x000f0000  vendor-calibration
mtd6  0x00010000  nvram
```

Only `linux` and `rootfs` are installation targets. Never write `boot`,
`reserved`, `vendor-calibration` or `nvram`.

## 1. Back up the current OpenWrt configuration

If OpenWrt is already installed:

```sh
sysupgrade -b /tmp/pre-v25-config.tar.gz
sha256sum /tmp/pre-v25-config.tar.gz
```

Copy it off the router and compare hashes. Windows OpenSSH needs legacy SCP
mode because this image does not include `sftp-server`:

```powershell
scp -O root@192.168.0.1:/tmp/pre-v25-config.tar.gz C:\Temp\
Get-FileHash C:\Temp\pre-v25-config.tar.gz -Algorithm SHA256
```

## 2. Write rootfs and RAM-boot its matching kernel

Place the rootfs partition and RAM-test files in the TFTP directory. Interrupt
CFE auto-boot, then run:

```text
flash -noheader 192.168.0.2:c3150_openwrt_persistent_usb_v25.rootfs-partition.bin flash0.rootfs
boot -raw -tftp -addr=0x00008000 -max=0x00600000 192.168.0.2:c3150_openwrt_persistent_usb_v25.ram-test.bin
```

Do not add `-z`. The RAM-test file contains a 4096-byte handoff followed by a
raw ARM zImage+DTB.

After the shell appears, confirm LAN, LuCI and USB:

```sh
mount | grep overlay
ip -4 addr show dev br-lan
/etc/init.d/rpcd status
/etc/init.d/uhttpd status
wifi status
lsusb
dmesg | grep -Ei 'usb|xhci|ehci|ohci|storage|scsi|sd '
ls -l /dev/sd* 2>/dev/null
```

On the first rootfs boot it is normal to see a temporary root overlay and the
new JFFS2 mounted below `/rom/overlay`:

```text
overlayfs:/tmp/root on / type overlay
/dev/mtdblock4 on /rom/overlay type jffs2
```

Do not restore configuration in that state; it would be written to RAM.

## 3. Write the complete V25 kernel partition

Set a temporary root password over serial:

```sh
passwd
```

Copy the full 4 MiB kernel partition to `/tmp`, then verify it against the
current build's `SHA256SUMS`:

```powershell
scp -O C:\path\to\c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin root@192.168.0.1:/tmp/
```

```sh
sha256sum /tmp/c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin
mtd -f write /tmp/c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin linux
sync
sha256sum /dev/mtd2
```

The uploaded file and `/dev/mtd2` must match exactly before rebooting.

Never pass the complete 4 MiB kernel file to CFE `flash -noheader`. The full
file includes the TP-Link header and must be written from running OpenWrt with
`mtd`. CFE `flash -noheader` is used only with the headerless stock recovery
kernel body described in the recovery document.

## 4. First normal boot and persistent-overlay gate

```sh
reboot
```

The normal CFE path should load the kernel from `flash0.kernel`. After OpenWrt
starts, require both lines:

```sh
mount | grep overlay
```

```text
/dev/mtdblock4 on /overlay type jffs2
overlayfs:/overlay on / type overlay
```

Also verify:

```sh
sha256sum /dev/mtd2
ip -4 addr show dev br-lan
/etc/init.d/rpcd status
/etc/init.d/uhttpd status
lsusb
```

Stop if the root still uses `/tmp/root`.

## 5. Restore configuration

Set a temporary password again if needed, upload the saved archive, and compare
its hash with the copy made before installation:

```powershell
scp -O C:\Temp\pre-v25-config.tar.gz root@192.168.0.1:/tmp/
```

```sh
sha256sum /tmp/pre-v25-config.tar.gz
sysupgrade -r /tmp/pre-v25-config.tar.gz
sync
reboot
```

After reboot, verify persistent overlay, LAN, LuCI, both APs and USB again.
