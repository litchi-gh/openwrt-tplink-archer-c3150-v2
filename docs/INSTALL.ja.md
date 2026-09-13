# 段階的インストール

英語版: [INSTALL.md](INSTALL.md)

この手順では、既存rootfsとJFFS2 overlayを消去します。最初に設定を保存し、復旧
ファイルを検証してください。以下のcommandとfilenameは`out/`の生成名を使用します。
SHA-256が同じなら、短いTFTP aliasを使用しても構いません。

## 前提条件

- 正確なmodelがTP-Link Archer C3150 V2
- 115200 8N1で動作する3.3 Vシリアルコンソール
- 同じ個体から取得・検証した32 MiBフルflash backup
- CFEのTFTP通信を確認済み
- PCのEthernetを`192.168.0.2/24`にしてLAN portへ直接接続
- 初回boot時はUSB deviceを取り外す
- `out/SHA256SUMS`と全生成物のhashを照合済み

MTD配置が次と異なる場合は続行しません。

```text
mtd0  0x00040000  boot
mtd1  0x00040000  reserved
mtd2  0x00400000  linux
mtd3  0x01a80000  rootfs
mtd4  0x01780000  rootfs_data
mtd5  0x000f0000  vendor-calibration
mtd6  0x00010000  nvram
```

installation targetは`linux`と`rootfs`だけです。`boot`、`reserved`、
`vendor-calibration`、`nvram`には絶対に書き込まないでください。

## 1. 現在のOpenWrt設定を保存する

OpenWrtが導入済みの場合は次を実行します。

```sh
sysupgrade -b /tmp/pre-v25-config.tar.gz
sha256sum /tmp/pre-v25-config.tar.gz
```

router外へcopyし、hashを比較します。このimageには`sftp-server`がないため、Windows
OpenSSHではlegacy SCP modeを使用します。

```powershell
scp -O root@192.168.0.1:/tmp/pre-v25-config.tar.gz C:\Temp\
Get-FileHash C:\Temp\pre-v25-config.tar.gz -Algorithm SHA256
```

## 2. rootfsを書き、対応するkernelをRAM bootする

rootfs partitionとRAM-testファイルをTFTP directoryへ置きます。CFEの自動起動を
停止して、次を実行します。

```text
flash -noheader 192.168.0.2:c3150_openwrt_persistent_usb_v25.rootfs-partition.bin flash0.rootfs
boot -raw -tftp -addr=0x00008000 -max=0x00600000 192.168.0.2:c3150_openwrt_persistent_usb_v25.ram-test.bin
```

`-z`を付けてはいけません。RAM-testファイルは4096-byte handoffとraw ARM
zImage+DTBで構成されています。

shellが表示されたら、LAN、LuCI、USBを確認します。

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

rootfsの初回bootでは、一時root overlayと`/rom/overlay`配下の新しいJFFS2が表示
される場合があります。

```text
overlayfs:/tmp/root on / type overlay
/dev/mtdblock4 on /rom/overlay type jffs2
```

この状態で設定を復元しないでください。設定はRAMへ書かれ、再起動で失われます。

## 3. 完全なV25 kernel partitionを書き込む

シリアルから一時root passwordを設定します。

```sh
passwd
```

完全な4 MiB kernel partitionを`/tmp`へcopyし、現在のbuildの`SHA256SUMS`と照合します。

```powershell
scp -O C:\path\to\c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin root@192.168.0.1:/tmp/
```

```sh
sha256sum /tmp/c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin
mtd -f write /tmp/c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin linux
sync
sha256sum /dev/mtd2
```

再起動前に、uploadしたファイルと`/dev/mtd2`が完全に一致する必要があります。

完全な4 MiB kernelをCFEの`flash -noheader`へ渡してはいけません。このファイルには
TP-Link headerが含まれており、起動中OpenWrtの`mtd`だけで書きます。CFEの
`flash -noheader`を使用するのは、復旧手順に記載されたheaderなし純正kernel body
だけです。

## 4. 初回通常起動と永続overlayの確認

```sh
reboot
```

通常のCFE経路が`flash0.kernel`からkernelをloadします。OpenWrt起動後、次の2行を
必ず確認します。

```sh
mount | grep overlay
```

```text
/dev/mtdblock4 on /overlay type jffs2
overlayfs:/overlay on / type overlay
```

さらに次を確認します。

```sh
sha256sum /dev/mtd2
ip -4 addr show dev br-lan
/etc/init.d/rpcd status
/etc/init.d/uhttpd status
lsusb
```

rootが引き続き`/tmp/root`を使用している場合は作業を中止します。

## 5. 設定を復元する

必要なら一時passwordを再設定し、保存したarchiveをuploadして、installation前に
取得したcopyとhashを比較します。

```powershell
scp -O C:\Temp\pre-v25-config.tar.gz root@192.168.0.1:/tmp/
```

```sh
sha256sum /tmp/pre-v25-config.tar.gz
sysupgrade -r /tmp/pre-v25-config.tar.gz
sync
reboot
```

再起動後、永続overlay、LAN、LuCI、両AP、USBをもう一度確認します。
