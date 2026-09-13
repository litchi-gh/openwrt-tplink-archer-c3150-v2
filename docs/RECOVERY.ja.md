# 復旧

英語版: [RECOVERY.md](RECOVERY.md)

元の32 MiBフルflash dumpをオフラインで保存してください。ビルドは、同じ個体の
データから次の2つの簡易復旧ファイルも生成します。

- `c3150_stock_rootfs_original.RECOVERY.bin`
- `c3150_stock_kernel_body_after_header.RECOVERY.bin`

使用前に、現在のビルドの`SHA256SUMS`とハッシュが一致することを確認します。

CFEプロンプトから純正rootfsを復旧するコマンドは次のとおりです。

```text
flash -noheader 192.168.0.2:c3150_stock_rootfs_original.RECOVERY.bin flash0.rootfs
```

純正kernelを復旧するコマンドは次のとおりです。

```text
flash -noheader 192.168.0.2:c3150_stock_kernel_body_after_header.RECOVERY.bin flash0.kernel
```

このCFEコマンドがTP-Linkヘッダーを維持・管理するため、kernel復旧ファイルは
先頭512 bytesのTP-Linkヘッダーを意図的に除外しています。このCFEコマンドへ
完全な4 MiB kernelパーティションを渡してはいけません。

`flash0.boot`、reserved領域、vendor calibration、NVRAMには絶対に書き込まないで
ください。CFE自体が起動しない場合やパーティションテーブルが異なる場合は、
CFEコマンドの使用を中止し、外部SPI programmerで検証済みフルdumpを復元します。

復旧用成果物は個体固有であり、公開してはいけません。
