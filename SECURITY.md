# Security and private device data

Japanese version: [SECURITY.ja.md](SECURITY.ja.md)

Do not report security issues with private router dumps attached to a public
issue. NVRAM, calibration, configuration backups and generated rootfs images
can contain unique device data. Remove passwords, keys, SSIDs, public IP
addresses and MAC addresses from diagnostic logs.

The NVRAM sanitizer is designed to exclude common configuration keys, but its
output still contains radio calibration and unique MAC addresses. Treat all
files in `input/` and `out/` as private.

This experimental image receives no project-specific security maintenance.
Track the security status of the pinned OpenWrt snapshot before exposing the
router to untrusted networks.
