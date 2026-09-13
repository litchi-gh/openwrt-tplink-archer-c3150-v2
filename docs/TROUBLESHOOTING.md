# Troubleshooting

Japanese version: [TROUBLESHOOTING.ja.md](TROUBLESHOOTING.ja.md)

## TFTP reads zero bytes

Bind the TFTP server to the wired adapter at `192.168.0.2/24`. Confirm the file
is in the server root and Windows Firewall permits the server. A Bluetooth or
VPN interface is not the correct server interface.

## RAM image stops immediately after `Starting program`

Use the raw `*.ram-test.bin` with `-raw -tftp -addr=0x00008000` and do not use
`-z`. The `.lzma` payload is not the RAM-test file. Confirm the byte count and
SHA-256 before trying again.

## First boot uses `/tmp/root`

The newly erased rootfs data area may still be initializing. Do not restore
settings while `/` uses `overlayfs:/tmp/root`. After the matching full kernel
has been written and verified, reboot normally and require:

```text
/dev/mtdblock4 on /overlay type jffs2
overlayfs:/overlay on / type overlay
```

## SCP reports a changed host key

A fresh overlay creates a new Dropbear host key. Verify the fingerprint over
the physical serial console:

```sh
dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key
```

Only after it matches the SSH warning, remove the old local entry:

```powershell
ssh-keygen -R 192.168.0.1
```

Use `scp -O`; the image does not include an SFTP server.

## Wi-Fi radios exist but no SSIDs appear

`wifi status` can show both radios up with empty `interfaces` on a fresh
overlay. Create AP interfaces in LuCI, attach them to `lan`, set the correct
country and use a new WPA2/WPA3 credential. Verify persistence only after the
JFFS2 overlay gate passes.

## USB device appears in `lsusb` but not `block info`

Check `dmesg`, `/dev/sd*` and the partition table. `lsusb` proves USB
enumeration; it does not prove that a partition has a supported filesystem.
Do not format a device containing needed data. Test with a disposable USB
drive and record its filesystem type before diagnosing automount.

## Build fails after a previously successful version

Use the exact OpenWrt and feed commits in `docs/BUILD.md`. The builder rejects
a dirty tracked source tree and stale kernel configuration. Do not bypass its
DTS line-count, target-kernel-config, image-size, header or runtime checks.
