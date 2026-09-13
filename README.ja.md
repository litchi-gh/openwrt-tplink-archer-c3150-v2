# TP-Link Archer C3150 V2向け実験的OpenWrtポート

English version: [README.md](README.md)

このリポジトリは、TP-Link Archer C3150 V2（BCM47094、RAM 256 MiB、
SPI-NOR 32 MiB）でOpenWrtを動かすためのソースパッチ、個体別ビルド
ツール、導入・復旧手順をまとめたものです。

実機1台で、通常フラッシュ起動、4 LAN + WAN、LuCI、SSH、2つの
BCM4366無線、SquashFS + JFFS2永続overlay、USB 2.0/3.0ホスト、USB
ストレージ認識まで確認しています。

OpenWrt公式対応機種ではなく、factory/sysupgradeイメージも生成しません。
導入には3.3 Vシリアルコンソール、CFEでのTFTP、検証済み32 MiBフル
flashバックアップが必要です。

## 公開物にバイナリを含めない理由

無線用データは各ルーター固有のNVRAMから生成され、校正値とMACアドレスを
含みます。純正ファームウェア、NVRAM、校正領域、flash dump、設定バック
アップ、生成イメージはGitへ登録しません。別個体のデータや生成イメージを
流用しないでください。

利用者は自分のルーターから次の3ファイルを取得して、ローカルの`input/`へ
置きます。

```text
nvram.bin          65,536 bytes
stock-kernel.bin   4,194,304 bytes
stock-flash.bin    33,554,432 bytes
radio-macs.txt     純正ファームウェアで確認した2つの無線MACアドレス
```

Broadcom NVRAM内の`macaddr`はテンプレート値の場合があるため、その値から
推測しません。純正ファームウェア動作中に表示された2つの物理無線MACを
`radio-macs.txt`へ明示します。書式は
[`input/README.ja.md`](input/README.ja.md)にあります。

ビルド方法は[docs/BUILD.ja.md](docs/BUILD.ja.md)、段階的な導入方法は
[docs/INSTALL.ja.md](docs/INSTALL.ja.md)、復旧方法は
[docs/RECOVERY.ja.md](docs/RECOVERY.ja.md)、実機で確認したJ4配線と個体データの
取得方法は[docs/SERIAL.ja.md](docs/SERIAL.ja.md)を参照してください。

すべての手順書には日本語版があります。

- [個体別イメージのビルド](docs/BUILD.ja.md)
- [シリアル接続と個体データの取得](docs/SERIAL.ja.md)
- [段階的インストール](docs/INSTALL.ja.md)
- [復旧](docs/RECOVERY.ja.md)
- [実機検証記録](docs/VALIDATION.ja.md)
- [トラブルシューティング](docs/TROUBLESHOOTING.ja.md)
- [GitHub公開チェックリスト](docs/PUBLISHING.ja.md)
- [コントリビューション](CONTRIBUTING.ja.md)
- [セキュリティと個体固有データ](SECURITY.ja.md)

## 解析で確認したJ4シリアル接続

解析には秋月電子通商のAE-UM232Rを使用しました。3.3 V TTL UARTを扱える
一般的なUSBシリアル変換器でも使用できます。端末設定は115200 8N1、
flow controlなしです。

| J4ピン | 信号 | 接続先 |
|---:|---|---|
| 1 | 3.3 V | **接続しない** |
| 2 | GND | シリアル変換器のGND |
| 3 | RXD | シリアル変換器のTXD |
| 4 | TXD | シリアル変換器のRXD |

![Archer C3150 V2のJ4 UARTヘッダー](docs/images/c3150-j4-closeup.png)

![AE-UM232Rを接続した解析時の状態](docs/images/c3150-ae-um232r-wiring.png)

吸い出し処理だけならUARTは必須ではありませんが、純正状態からのCFE操作、
RAMテスト、起動ログ確認、ネットワーク停止時の復旧に必要なため、本手順では
3.3 Vシリアルコンソールを必須環境として扱います。

## V25で実機確認済みの範囲

- CFEの通常起動経路からLinux 6.12.108が起動
- 128 MiB × 2バンクのメモリ構成
- 有線LANと`192.168.0.1/24`
- LuCI、`rpcd`、`uhttpd`
- JFFS2を`/overlay`に使用する永続root
- 2つのBCM4366無線の初期化
- USB 2.0 EHCI/OHCI、USB 3.0 xHCI
- 64 GB USBメモリをSuperSpeedで認識し、`/dev/sda`を生成

USBファイルシステムのマウント、連続読み書き、性能測定はまだ未検証です。
V25への旧AP設定復元後の再起動確認も、検証記録へ追加する残作業です。

## 絶対に書き換えない領域

導入で書き換える対象は`linux`と`rootfs`だけです。`boot`、`reserved`、
`vendor-calibration`、`nvram`へ書き込んではいけません。

V25の完全な4 MiB kernelイメージは、起動中のOpenWrtから`mtd`で書きます。
CFEの`flash -noheader`へ渡してはいけません。RAMテストイメージにも
`flash`コマンドを使用しません。
