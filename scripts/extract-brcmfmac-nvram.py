#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Extract per-device BCM4366 radio data without router configuration values."""

from pathlib import Path
import re
import struct
import sys


if len(sys.argv) != 5:
    raise SystemExit("usage: extract-brcmfmac-nvram.py SOURCE OUTPUT RADIO1_MAC RADIO2_MAC")

source = Path(sys.argv[1])
output = Path(sys.argv[2])
requested_macs = {"1": sys.argv[3].upper(), "2": sys.argv[4].upper()}
raw = source.read_bytes()
if len(raw) != 0x10000 or raw[:4] != b"FLSH":
    raise SystemExit("FAIL: source is not a 64 KiB Broadcom NVRAM partition")

used = struct.unpack_from("<I", raw, 4)[0]
if not 20 < used <= len(raw):
    raise SystemExit(f"FAIL: invalid NVRAM used length: {used}")

try:
    records = [item.decode("ascii") for item in raw[20:used].split(b"\0") if item]
except UnicodeDecodeError as exc:
    raise SystemExit(f"FAIL: NVRAM contains non-ASCII data: {exc}") from exc

# Keep only PCI selectors and the two prefixed radio templates. Unprefixed
# router configuration, including credentials and SSIDs, is excluded.
allowed = []
for record in records:
    if record in ("devpath1=pcie/1/1/", "devpath2=pcie/2/1/"):
        allowed.append(record)
    elif re.fullmatch(r"[12]:[^=\s]+=[ -~]*", record):
        allowed.append(record)

for devpath in ("devpath1=pcie/1/1/", "devpath2=pcie/2/1/"):
    if allowed.count(devpath) != 1:
        raise SystemExit(f"FAIL: expected exactly one {devpath}")

mac_pattern = re.compile(r"(?:[0-9A-F]{2}:){5}[0-9A-F]{2}")
radio_macs = {}
for radio in ("1", "2"):
    matches = [index for index, item in enumerate(allowed) if item.startswith(f"{radio}:macaddr=")]
    if len(matches) != 1 or not mac_pattern.fullmatch(requested_macs[radio]):
        raise SystemExit(f"FAIL: radio {radio} does not have exactly one valid supplied MAC address")
    octets = bytes.fromhex(requested_macs[radio].replace(":", ""))
    if octets == b"\0" * 6 or octets == b"\xff" * 6 or octets[0] & 1:
        raise SystemExit(f"FAIL: radio {radio} MAC address is invalid")
    radio_macs[radio] = requested_macs[radio]
    allowed[matches[0]] = f"{radio}:macaddr={radio_macs[radio]}"

if radio_macs["1"] == radio_macs["2"]:
    raise SystemExit("FAIL: both radios use the same MAC address")

for radio in ("1", "2"):
    keys = {item.split("=", 1)[0] for item in allowed if item.startswith(f"{radio}:")}
    required = {
        f"{radio}:macaddr", f"{radio}:sromrev", f"{radio}:srom13sig",
        f"{radio}:boardflags", f"{radio}:boardflags2", f"{radio}:boardflags3",
        f"{radio}:boardflags4", f"{radio}:ccode", f"{radio}:regrev",
        f"{radio}:xtalfreq", f"{radio}:rxchain", f"{radio}:txchain",
    }
    missing = sorted(required - keys)
    if missing:
        raise SystemExit(f"FAIL: radio {radio} is missing required keys: {missing}")

for forbidden in ("ssid", "wpa", "psk", "password", "passwd", "wps_pin", "http_"):
    if any(forbidden in item.lower() for item in allowed):
        raise SystemExit(f"FAIL: forbidden configuration key escaped the filter: {forbidden}")

text = "\n".join(allowed) + "\n"
output.parent.mkdir(parents=True, exist_ok=True)
output.write_text(text, encoding="ascii", newline="\n")
print(f"Generated sanitized dual-radio NVRAM: {len(allowed)} records, {len(text)} bytes")
print(f"Radio MACs retained from this device: {radio_macs['1']}, {radio_macs['2']}")
