# Serial console and device-data acquisition

This page records the J4 UART pinout confirmed during analysis of one TP-Link
Archer C3150 V2 and explains the role of serial access when acquiring the
private inputs required by the builder.

Japanese version: [SERIAL.ja.md](SERIAL.ja.md)

## Serial adapter used during analysis

The verified setup used an Akizuki Denshi `AE-UM232R`. It is not a required
model: any ordinary USB UART adapter that supports **3.3 V TTL logic** is
suitable. Do not connect an RS-232 voltage-level interface directly.

Use `115200 8N1` with flow control disabled. Power the router from its own AC
adapter and make the UART connections while the router is switched off.

## J4 pinout

| J4 pin | Signal | USB UART connection |
|---:|---|---|
| 1 | 3.3 V | **Do not connect** |
| 2 | GND | Adapter GND |
| 3 | RXD | Adapter TXD |
| 4 | TXD | Adapter RXD |

TXD and RXD are crossed. Connect only GND, TXD and RXD; do not connect J4 pin
1 to the adapter's VCC pin.

### J4 header close-up

![J4 UART header on the Archer C3150 V2](images/c3150-j4-closeup.png)

### AE-UM232R connection used during analysis

![Archer C3150 V2 connected to an AE-UM232R](images/c3150-ae-um232r-wiring.png)

## Is serial required to dump the data?

UART is not inherently required to read flash data. If OpenWrt is running,
SSH works and the relevant MTD devices are readable, they can be copied to
files and transferred over the network.

The from-stock procedure in this repository nevertheless treats a 3.3 V
serial console as a prerequisite. It is used to interrupt CFE, start the RAM
test over TFTP, inspect boot and MTD logs, and recover when wired LAN or LuCI
does not start. UART provides the console; large files are normally moved by
TFTP or SSH/SCP. A hardware programmer is another way to read the SPI-NOR,
but requires additional physical work.

## Data to preserve before building

All inputs must come from the same router and must be acquired before its
stock data is overwritten.

| File | Exact size | Contents |
|---|---:|---|
| `nvram.bin` | 65,536 bytes | Complete `nvram` MTD partition |
| `stock-kernel.bin` | 4,194,304 bytes | Complete stock `linux` partition, including its 512-byte TP-Link header |
| `stock-flash.bin` | 33,554,432 bytes | Complete SPI-NOR backup |
| `radio-macs.txt` | text | Two physical radio MAC addresses independently observed in the stock firmware |

On the analyzed unit, `linux` was `mtd2` and `nvram` was `mtd6`. Never rely on
those numbers alone. Save `cat /proc/mtd` and require the names and sizes to
match before reading anything.

After confirming the same layout, an example from a running Linux system is:

```sh
cat /proc/mtd
dd if=/dev/mtd2 of=/tmp/stock-kernel.bin bs=65536
dd if=/dev/mtd6 of=/tmp/nvram.bin bs=65536
stat -c '%n %s bytes' /tmp/stock-kernel.bin /tmp/nvram.bin
sha256sum /tmp/stock-kernel.bin /tmp/nvram.bin
```

These commands do not create the required full 32 MiB `stock-flash.bin`.
Acquire that complete backup separately before installation, verify its size
and SHA-256, and keep an offline copy. Stop if the partition map differs.

When copying from this OpenWrt image to Windows, use legacy SCP mode because
the image does not include `sftp-server`:

```powershell
scp -O root@192.168.0.1:/tmp/stock-kernel.bin C:\Temp\
scp -O root@192.168.0.1:/tmp/nvram.bin C:\Temp\
```

Never reuse another unit's NVRAM, MAC addresses, calibration data, kernel or
flash dump. Keep the acquired files under the ignored `input/` directory and
out of Git.
