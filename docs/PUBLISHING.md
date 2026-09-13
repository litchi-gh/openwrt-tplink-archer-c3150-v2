# GitHub publishing checklist

Japanese version: [PUBLISHING.ja.md](PUBLISHING.ja.md)

## Repository settings

Published repository: [`litchi-gh/openwrt-tplink-archer-c3150-v2`](https://github.com/litchi-gh/openwrt-tplink-archer-c3150-v2).

Suggested description:

> Experimental, per-device OpenWrt port and staged recovery-first installer for TP-Link Archer C3150 V2

Suggested topics: `openwrt`, `bcm53xx`, `bcm47094`, `tp-link`, `archer-c3150`,
`embedded-linux`.

## Before the first push

```sh
bash scripts/preflight.sh
git status --short
git diff --cached --check
```

Inspect every file reported by:

```sh
git ls-files
```

There must be no files from `input/` except `input/README.md` and
`input/README.ja.md`, no `out/`, no
firmware image, no full flash dump, no NVRAM, no calibration data, no build
log and no configuration backup.

## Initial publication

Create an empty GitHub repository without an automatically generated README,
license or `.gitignore`; those files already exist here. Then add its remote
and push the reviewed commit:

```sh
git remote add origin https://github.com/litchi-gh/openwrt-tplink-archer-c3150-v2.git
git push -u origin main
```

## Releases

Do not attach the current V25 binaries to a public GitHub Release. The rootfs
contains per-device radio calibration and MAC addresses, and the recovery
files contain TP-Link firmware derived from a private flash dump.

A source-only tag may be created after the build and hardware validation
record matches the tag. If a future generic image removes all per-device data
and its redistribution terms are reviewed, document that change separately
before publishing binaries.

## Issue hygiene

Ask reporters for hardware/region labels, hashes, redacted serial logs and the
exact build commit. Do not ask them to upload device dumps. Close or remove
attachments containing NVRAM, calibration, passwords, keys or unredacted
device identities.
