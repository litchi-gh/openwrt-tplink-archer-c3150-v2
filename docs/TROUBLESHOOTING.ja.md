# トラブルシューティング

英語版: [TROUBLESHOOTING.md](TROUBLESHOOTING.md)

## TFTPの読み取りが0 bytesになる

TFTP serverを`192.168.0.2/24`に設定した有線adapterへbindします。ファイルが
server rootにあり、Windows Firewallでserverが許可されていることを確認します。
BluetoothやVPN interfaceは適切なserver interfaceではありません。

## `Starting program`直後にRAM imageが停止する

rawの`*.ram-test.bin`を`-raw -tftp -addr=0x00008000`で使用し、`-z`は付けません。
`.lzma` payloadはRAM-testファイルではありません。再試行前にbyte数とSHA-256を
確認してください。

## 初回起動で`/tmp/root`が使われる

消去されたrootfs data領域が初期化中の場合があります。`/`が
`overlayfs:/tmp/root`を使用している間は設定を復元しないでください。対応する
完全なkernelを書き込んで検証した後、通常再起動し、次の2行を確認します。

```text
/dev/mtdblock4 on /overlay type jffs2
overlayfs:/overlay on / type overlay
```

## SCPでhost key変更が表示される

新しいoverlayではDropbear host keyが再生成されます。物理シリアルコンソールで
fingerprintを確認します。

```sh
dropbearkey -y -f /etc/dropbear/dropbear_ed25519_host_key
```

SSH警告の値と一致した場合に限り、PC側の古いentryを削除します。

```powershell
ssh-keygen -R 192.168.0.1
```

このimageにはSFTP serverが含まれないため、`scp -O`を使用します。

## Wi-Fi radioは存在するがSSIDが表示されない

新しいoverlayでは、`wifi status`に両radioがupと表示されても`interfaces`が空の
場合があります。LuCIでAP interfaceを作成して`lan`へ接続し、正しいcountryと
新しいWPA2/WPA3認証情報を設定します。JFFS2 overlayの確認を通過してから、
再起動後も設定が残ることを確認してください。

## `lsusb`には表示されるが`block info`には表示されない

`dmesg`、`/dev/sd*`、partition tableを確認します。`lsusb`はUSB enumerationを
確認するもので、partitionに対応filesystemが存在することまでは証明しません。
必要なデータが入ったdeviceをformatしないでください。使い捨て可能なUSB driveを
使い、automountを調査する前にfilesystem typeを記録します。

## 以前成功したバージョンの後でbuildが失敗する

`docs/BUILD.md`に記載された正確なOpenWrtとfeedのcommitを使用します。builderは
追跡対象source treeの変更と古いkernel設定を拒否します。DTS line count、target
kernel config、image size、header、runtimeの検査を無効化しないでください。
