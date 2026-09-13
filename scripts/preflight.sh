#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo_dir"

bash -n build.sh scripts/preflight.sh
python3 - <<'PY'
from pathlib import Path

for path in (Path("scripts/extract-brcmfmac-nvram.py"),):
    compile(path.read_text(encoding="utf-8"), str(path), "exec")

required = [
    Path("README.md"), Path("README.ja.md"), Path("LICENSE"),
    Path("CONTRIBUTING.md"), Path("CONTRIBUTING.ja.md"),
    Path("SECURITY.md"), Path("SECURITY.ja.md"),
    Path("configs/v25.seed"), Path("input/README.md"), Path("input/README.ja.md"),
    Path("docs/BUILD.md"), Path("docs/BUILD.ja.md"),
    Path("docs/INSTALL.md"), Path("docs/INSTALL.ja.md"),
    Path("docs/RECOVERY.md"), Path("docs/RECOVERY.ja.md"),
    Path("docs/SERIAL.md"), Path("docs/SERIAL.ja.md"),
    Path("docs/VALIDATION.md"), Path("docs/VALIDATION.ja.md"),
    Path("docs/TROUBLESHOOTING.md"), Path("docs/TROUBLESHOOTING.ja.md"),
    Path("docs/PUBLISHING.md"), Path("docs/PUBLISHING.ja.md"),
    Path("docs/images/c3150-j4-closeup.png"),
    Path("docs/images/c3150-ae-um232r-wiring.png"),
    Path("patches/998-c3150-v25-dts.patch"),
    Path("patches/999-c3150-debug-uncompress.patch"),
    Path("patches/c3150-openwrt-target.patch"),
]
missing = [str(path) for path in required if not path.is_file()]
if missing:
    raise SystemExit(f"missing release files: {missing}")

for markdown in Path(".").rglob("*.md"):
    text = markdown.read_text(encoding="utf-8")
    import re
    for target in re.findall(r"\[[^]]+\]\(([^)]+)\)", text):
        if "://" in target or target.startswith("#"):
            continue
        destination = (markdown.parent / target.split("#", 1)[0]).resolve()
        if not destination.exists():
            raise SystemExit(f"broken relative link: {markdown}: {target}")
PY

if find . -path './.git' -prune -o -path './input' -prune -o -path './out' -prune \
    -o -type f \( -name '*.bin' -o -name '*.img' -o -name '*.trx' -o -name '*.lzma' \
    -o -name '*.squashfs' -o -name '*.tar' -o -name '*.log' \) -print | grep -q .; then
    echo 'FAIL: publish tree contains a forbidden artifact.' >&2
    exit 1
fi

if grep -RInE --exclude=preflight.sh --exclude-dir=.git --exclude-dir=input --exclude-dir=out \
    '/mnt/[[:alpha:]]/Users/[^/[:space:]]+|[[:alpha:]]:\\Users\\[^\\[:space:]]+|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY' .; then
    echo 'FAIL: publish tree contains a personal path or private key marker.' >&2
    exit 1
fi

echo 'Release preflight OK'
