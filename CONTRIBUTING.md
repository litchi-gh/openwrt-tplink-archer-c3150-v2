# Contributing

Japanese version: [CONTRIBUTING.ja.md](CONTRIBUTING.ja.md)

Please open an issue before changing flash layout, memory layout, USB power
GPIOs, switch ports, radio board data or the kernel wrapper. Include the exact
hardware version, region, OpenWrt commit, build log, artifact hashes and serial
log.

Do not attach firmware images, NVRAM, calibration partitions, full flash dumps,
configuration backups, passwords, private keys, WAN addresses or device MAC
addresses. Redact unique values from logs while preserving relevant offsets,
sizes and error messages.

Changes to a build version should include:

1. a stated purpose and hardware test plan;
2. a diff against the last hardware-proven DTS and configuration;
3. `bash -n build.sh` and Python syntax validation;
4. a successful clean build with all post-build checks;
5. RAM-only validation before any new flash write;
6. serial evidence and updated `docs/VALIDATION.md`.
