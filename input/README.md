# Local device inputs

Japanese version: [README.ja.md](README.ja.md)

Place the following files here. They must come from the exact router being
converted and are deliberately excluded from Git.

| File | Exact size | Source |
|---|---:|---|
| `nvram.bin` | 65,536 bytes | Full `nvram` MTD partition |
| `stock-kernel.bin` | 4,194,304 bytes | Full stock `linux` MTD partition, including its 512-byte TP-Link header |
| `stock-flash.bin` | 33,554,432 bytes | Full SPI-NOR backup |
| `radio-macs.txt` | text | The two physical Wi-Fi MAC addresses observed in the stock firmware |

`radio-macs.txt` must contain exactly:

```text
RADIO1_MAC=00:11:22:33:44:55
RADIO2_MAC=00:11:22:33:44:56
```

Replace the examples with the actual addresses reported by the stock firmware.
The prefixed MAC values inside Broadcom NVRAM may be template values and must
not be assumed to be the physical radio addresses.

Record SHA-256 hashes and keep an offline copy before building. Never use
another router's NVRAM, MAC addresses or calibration data.

The verified J4 UART wiring, the role of serial access and example MTD read
commands are documented in [`docs/SERIAL.md`](../docs/SERIAL.md).
