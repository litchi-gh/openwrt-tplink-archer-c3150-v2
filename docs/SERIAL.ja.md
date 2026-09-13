# シリアル接続と個体データの取得

英語版: [SERIAL.md](SERIAL.md)

このページは、実機解析で確認したTP-Link Archer C3150 V2のJ4 UARTと、
ビルドに必要な個体データを取得するときの前提を記録したものです。

## 使用したシリアル変換器

解析では秋月電子通商の`AE-UM232R`を使用しました。専用品である必要はなく、
**3.3 V TTL UART**を扱える一般的なUSBシリアル変換器を使用できます。
RS-232の電圧レベルへ直接接続する機器は使用できません。

端末設定は`115200 bps、8 data bits、no parity、1 stop bit、flow controlなし`
です。ルーターは本体のACアダプターで給電します。配線はルーターの電源を
切った状態で行ってください。

## J4ピン配列

実機で確認したJ4の配列とAE-UM232Rへの接続は次のとおりです。

| J4ピン | 信号 | 接続先 |
|---:|---|---|
| 1 | 3.3 V | **接続しない** |
| 2 | GND | AE-UM232RのGND |
| 3 | RXD | AE-UM232RのTXD |
| 4 | TXD | AE-UM232RのRXD |

TXDとRXDは交差接続します。J4の3.3 Vピンとシリアル変換器のVCCは接続
しません。別の変換器を使う場合も、GND、TXD、RXDの3本だけを接続します。

### J4の位置と拡大写真

![Archer C3150 V2のJ4 UARTヘッダー](images/c3150-j4-closeup.png)

### AE-UM232Rを接続した解析時の状態

![Archer C3150 V2とAE-UM232Rの接続](images/c3150-ae-um232r-wiring.png)

## 吸い出しにシリアルが必要か

フラッシュデータの読み出し処理そのものにUARTは必須ではありません。
OpenWrtが起動してSSH接続でき、対象のMTDが読み取り可能なら、データは
`/dev/mtd*`からファイルへ保存してネットワーク経由で取得できます。

ただし、純正状態から始める本プロジェクトの導入手順では、次の操作に
シリアルコンソールを使用します。

- CFEの自動起動を停止する
- CFEからTFTPによるRAMテストを実行する
- カーネル起動ログとMTD構成を確認する
- 有線LANやLuCIが起動しない状態から復旧する

そのため、このプロジェクトでは3.3 Vシリアルコンソールを導入・復旧の
必須環境として扱います。UARTはコンソール操作に使い、実際の大きなファイル
転送にはTFTPまたはSSH/SCPを使用します。ハードウェアプログラマーで直接
SPI-NORを読み出す方法もありますが、本体の分解と追加の作業が必要です。

## ビルド前に保存するデータ

すべて同一個体から、書き換え前に取得します。

| ファイル | サイズ | 内容 |
|---|---:|---|
| `nvram.bin` | 65,536 bytes | `nvram` MTDパーティション全体 |
| `stock-kernel.bin` | 4,194,304 bytes | 512-byte TP-Linkヘッダーを含む純正`linux`パーティション全体 |
| `stock-flash.bin` | 33,554,432 bytes | SPI-NOR全体のバックアップ |
| `radio-macs.txt` | テキスト | 純正ファームウェアで別途確認した2つの物理無線MACアドレス |

解析機で確認したMTD配置では、`linux`が`mtd2`、`nvram`が`mtd6`でした。
番号だけを信用せず、最初に必ず次を保存して、名前とサイズが一致することを
確認します。

```sh
cat /proc/mtd
```

同じ配置が確認でき、起動中のLinuxから読み出す場合の例です。

```sh
dd if=/dev/mtd2 of=/tmp/stock-kernel.bin bs=65536
dd if=/dev/mtd6 of=/tmp/nvram.bin bs=65536
stat -c '%n %s bytes' /tmp/stock-kernel.bin /tmp/nvram.bin
sha256sum /tmp/stock-kernel.bin /tmp/nvram.bin
```

この例は32 MiBの`stock-flash.bin`全体を作成しません。フルflashは導入前に
別途取得して、サイズとSHA-256を確認し、オフラインにも保存してください。
パーティション番号や境界が異なる個体では作業を中止します。

OpenWrtからWindowsへコピーするときは、現在のイメージに
`sftp-server`がないため、OpenSSHのlegacy SCPモードを使用します。

```powershell
scp -O root@192.168.0.1:/tmp/stock-kernel.bin C:\Temp\
scp -O root@192.168.0.1:/tmp/nvram.bin C:\Temp\
```

別個体のNVRAM、無線MAC、校正データ、kernelまたはflash dumpを流用しては
いけません。取得したファイルは`input/`へ置きますが、Gitには登録しません。
