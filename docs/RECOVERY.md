# Recovery

Japanese version: [RECOVERY.ja.md](RECOVERY.ja.md)

Keep the full original 32 MiB flash dump offline. The build also derives two
convenience recovery files from that same router:

- `c3150_stock_rootfs_original.RECOVERY.bin`
- `c3150_stock_kernel_body_after_header.RECOVERY.bin`

Verify their hashes against the current build's `SHA256SUMS` before use.

At the CFE prompt, stock rootfs recovery is:

```text
flash -noheader 192.168.0.2:c3150_stock_rootfs_original.RECOVERY.bin flash0.rootfs
```

Stock kernel recovery is:

```text
flash -noheader 192.168.0.2:c3150_stock_kernel_body_after_header.RECOVERY.bin flash0.kernel
```

The kernel recovery file intentionally excludes the first 512-byte TP-Link
header because this CFE command preserves/manages that header. Do not use the
complete 4 MiB kernel partition with this CFE command.

Never write `flash0.boot`, the reserved area, vendor calibration or NVRAM.
If CFE itself no longer starts or the partition table differs, stop using CFE
commands and restore the verified full dump with an external SPI programmer.

Recovery artifacts are device-specific and must not be published.
