# 個体別イメージのビルド

英語版: [BUILD.md](BUILD.md)

## 必要な環境

- x86-64 Linux（検証済みbuildではWSL2上のUbuntuを使用）
- `root`ではない通常user account
- OpenWrt build prerequisites、Git、Python 3
- OpenWrt全体をbuildできる十分な空き容量
- [`input/README.ja.md`](../input/README.ja.md)に記載された個体別input

非公開inputの取得前に、[シリアル接続と個体データの取得](SERIAL.ja.md)を確認して
ください。

作業treeを大文字・小文字を区別しないWindows filesystemへ置かないでください。
OpenWrt checkoutは`~/openwrt-c3150`など、WSLのLinux filesystem内へ置きます。

## OpenWrtの準備

```sh
git clone https://github.com/openwrt/openwrt.git ~/openwrt-c3150
git -C ~/openwrt-c3150 checkout 9f62ca8ff14d701928b425b53d0093de80eb0df6
cd ~/openwrt-c3150
./scripts/feeds update -a
```

builderはpackage installation前に、次のfeed commitへ固定します。

| Feed | Commit |
|---|---|
| packages | `16aaa680ddbec779c8f5623d917cfcd32ab1f1a4` |
| luci | `842f055efb1560e6f320629ea4f121d671a14586` |
| routing | `4b9891b9136259f93294a424507ed24c5e8c1cbd` |
| telephony | `5d68d53c160a325ea9d03fce393e051573bcc736` |
| video | `644a66261288b4a95dbc6e46fe805d33cb9f71d9` |

feed checkoutに固定commitがない場合は、build前にそのfeedの設定済みoriginから該当
commitをfetchします。新しいfeed headへ置き換えた結果をV25として扱わないでください。

## inputの準備

`build.sh`と同じ場所に`input/`を作り、同一個体から取得したデータを置きます。

```text
input/nvram.bin          0x00010000 bytes
input/stock-kernel.bin   0x00400000 bytes
input/stock-flash.bin    0x02000000 bytes
input/radio-macs.txt     2つの物理Wi-Fi MACアドレス
```

sizeとhashを確認して記録します。

```sh
stat -c '%n %s bytes' input/nvram.bin input/stock-kernel.bin input/stock-flash.bin
sha256sum input/nvram.bin input/stock-kernel.bin input/stock-flash.bin
```

純正firmwareを書き換える前に物理radio addressを記録し、次のファイルを作成します。

```text
RADIO1_MAC=AA:BB:CC:DD:EE:01
RADIO2_MAC=AA:BB:CC:DD:EE:02
```

例の値は使用しないでください。Broadcomのprefix付きNVRAM `macaddr` fieldにはtemplate
値が含まれる場合があります。そのためbuilderは、別途確認した物理radio addressを
要求し、2つのfieldを明示的に置き換えます。

`nvram.bin`はローカルで処理されます。sanitizerは2つのPCI path selectorとprefix付き
radio calibration templateだけを保持し、一般的なrouter設定とcredential keyを拒否
します。生成ファイルには固有のradio MAC addressとcalibrationが残るため、`out/`内でも
非公開として扱います。

## ビルド

```sh
chmod +x build.sh scripts/extract-brcmfmac-nvram.py
OPENWRT_DIR="$HOME/openwrt-c3150" ./build.sh
```

source packageがcacheにない場合、build中にOpenWrtのsource packageをdownloadします。
builderがrouterへ接続したり、routerを書き換えたりすることはありません。

pathを変更する場合は次のように指定します。

```sh
OPENWRT_DIR=/path/to/openwrt \
INPUT_DIR=/private/device-inputs \
OUTPUT_DIR=/private/build-output \
./build.sh
```

## 生成物

成功したbuildは最後に`V25 MATCHED PERSISTENT USB BUILD OK`と表示し、`out/`へ
成果物を生成します。

| 成果物 | 用途 |
|---|---|
| `*.rootfs-partition.bin` | `flash0.rootfs`へ書く正確な`0x1a80000` image |
| `*.ram-test.bin` | raw CFE RAM test。flashへ書かない |
| `*.kernel-full-4MiB.bin` | 正確な`0x400000` kernel partition。OpenWrtの`mtd`だけで書く |
| `*.rootfs.squashfs` | paddingなしroot filesystem参照用 |
| `*.kernel-payload.lzma` | kernel payload参照用。単体のboot command inputではない |
| `*.RECOVERY.bin` | 同じ個体のinputから生成した復旧ファイル |
| `SHA256SUMS` | 相対filenameを使ったbuildごとのhash |
| `openwrt.config` | 展開済みの完全なOpenWrt設定 |

rootfsに個体別radio dataが含まれるため、別個体や別buildのhashとは一致しません。

## builderが検査する項目

builderは、正確なOpenWrt/feed revision、DTS hunkの完全性、分割256 MiB memory map、
USB power GPIO、USB 3.0 PHY、保護対象flash partition、target kernel config、LuCI
runtime、BCM4366 firmware、sanitizer処理済みboard data、USB/storage/filesystem module、
ARM zImage magic、結合DTB、SquashFS metadata、partition size、CFE load範囲、LZMA
round-trip、TP-Link kernel header配置を検査します。
