# 実機検証記録

英語版: [VALIDATION.md](VALIDATION.md)

以下は、TP-Link Archer C3150 V2実機1台で確認した結果です。現在のportで確認済みの
範囲を示すもので、すべての地域版やhardware revisionでの動作を保証しません。

## V25で確認済み

- 純正double-CFE経路からの通常起動
- 2つのARM Cortex-A9 CPUでLinux 6.12.108が起動
- 128 MiBのmemory bank 2つ（`0x00000000`と`0x88000000`）
- BCM53012 switch、4つのLAN interface、WAN interface
- `br-lan`の`192.168.0.1/24`と1 Gbit/s有線link
- 2回目の起動後にSquashFS rootと書き込み可能なJFFS2 overlayを使用
- `mtd`書き込み後の完全なkernel partition SHA-256が一致
- `rpcd`と`uhttpd`が動作し、LuCIへ接続可能
- 同じ個体からsanitizerで処理したboard dataにより2つのBCM4366 radioを初期化
- EHCI、OHCI、xHCI host controllerを初期化
- USB 3.0 root hubと64 GB Phison USB memoryをSuperSpeedで認識
- `/dev/sda`、`/dev/sda1`、`/dev/sda5`を生成

## 直前のV23 buildで確認済み

- LuCIから2.4 GHzと5 GHzのAPを設定
- clientから両方のSSIDを確認
- 通常再起動後もWi-Fi設定を保持
- 再起動後も有線LANとLuCIへ接続可能

## V25で今後記録する項目

- V25で復元したAP設定が通常再起動後も保持されること
- 既知のext4、VFAT、exFAT USB filesystemのmount
- 書き込み・読み取りchecksum testと安全なunmount
- USB 2.0およびUSB 3.0の連続転送性能
- WAN routing、NAT、firewall動作
- LED、button、WPS
- 初期設定へのreset動作
- 段階的な手動導入より後のupgrade経路
- 他の地域版またはhardware variant

## 公開builderの検証

source-onlyの公開builderを、実機確認済みV25と同じ非公開個体データを使ってcleanな
呼び出しから完走させました。zImage、圧縮kernel payload、4 MiB kernel partition、
RAM-test image、2つの純正復旧ファイルは、実機確認済み成果物とbyte単位で一致しました。

展開したroot filesystem treeも一致しました。ただし、APKが圧縮後package sizeを
`/lib/apk/db/installed`へ記録し、その`S:`値が数bytes変動するため、SquashFS image
全体のhashはbuild間で再現しません。したがって、固定SquashFS hashの公開ではなく、
root filesystemの構造と必要な内容を検証します。

## 既知の起動メッセージ

`keep_bootcon`とdecompressor debugを意図的に有効にしているため、多くの初期kernel
messageが重複します。使用していない3番目のPCIe hostとDSA CPU-port phylinkの警告も、
成功したboot logに存在します。いずれも、上記のLAN、Wi-Fi、USB動作を妨げませんでした。
