# ローカルの個体別input

英語版: [README.md](README.md)

次のファイルをこのdirectoryへ置きます。変換対象と同一のrouterから取得する必要が
あり、Gitの追跡対象から意図的に除外されています。

| ファイル | 正確なsize | 取得元 |
|---|---:|---|
| `nvram.bin` | 65,536 bytes | `nvram` MTD partition全体 |
| `stock-kernel.bin` | 4,194,304 bytes | 512-byte TP-Link headerを含む純正`linux` MTD partition全体 |
| `stock-flash.bin` | 33,554,432 bytes | SPI-NOR全体のbackup |
| `radio-macs.txt` | text | 純正firmwareで確認した2つの物理Wi-Fi MAC address |

`radio-macs.txt`は次の2行だけを含めます。

```text
RADIO1_MAC=00:11:22:33:44:55
RADIO2_MAC=00:11:22:33:44:56
```

例の値を、純正firmwareが表示した実際のaddressへ置き換えます。Broadcom NVRAM内の
prefix付きMAC値はtemplateの場合があり、物理radio addressとして使用できません。

SHA-256を記録し、build前にoffline copyを保存します。他のrouterのNVRAM、MAC
address、calibration dataを使用してはいけません。

実機で確認したJ4 UART配線、serial accessの役割、MTD読み取りcommand例は
[`docs/SERIAL.ja.md`](../docs/SERIAL.ja.md)にあります。
