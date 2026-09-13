#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Build a matched persistent kernel/rootfs USB validation set for Archer C3150 V2.
# This script downloads build inputs as needed but never accesses the router.
set -euo pipefail
umask 022
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

artifact_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_dir="${OPENWRT_DIR:-$HOME/openwrt-c3150}"
input_dir="${INPUT_DIR:-$artifact_dir/input}"
revision=9f62ca8ff14d701928b425b53d0093de80eb0df6
output_dir="${OUTPUT_DIR:-$artifact_dir/out}"
log_file="$output_dir/build.log"
kernel_patch="$artifact_dir/patches/998-c3150-v25-dts.patch"
debug_patch="$artifact_dir/patches/999-c3150-debug-uncompress.patch"
target_patch="$artifact_dir/patches/c3150-openwrt-target.patch"
kernel_patch_dst="$source_dir/target/linux/bcm53xx/patches-6.12/998-c3150-v25-dts.patch"
debug_patch_dst="$source_dir/target/linux/bcm53xx/patches-6.12/999-c3150-v25-debug-uncompress.patch"
nvram_source="$input_dir/nvram.bin"
radio_mac_file="$input_dir/radio-macs.txt"
nvram_extractor="$artifact_dir/scripts/extract-brcmfmac-nvram.py"
board_nvram_rel="files/lib/firmware/brcm/brcmfmac4366c-pcie.tplink,archer-c3150-v2.txt"
board_nvram_dst="$source_dir/$board_nvram_rel"
stock_kernel="$input_dir/stock-kernel.bin"
stock_flash="$input_dir/stock-flash.bin"

mkdir -p "$output_dir"
exec > >(tee "$log_file") 2>&1

if [[ $(uname -s) != Linux || $(uname -m) != x86_64 || $EUID -eq 0 ]]; then
    echo 'Run inside x86_64 Ubuntu WSL as your normal user, without sudo.'
    exit 2
fi
for tool in git make gcc python3 sha256sum file cmp; do
    command -v "$tool" >/dev/null || { echo "Missing required command: $tool"; exit 2; }
done
[[ -d "$source_dir/.git" ]] || { echo "Missing prepared checkout: $source_dir"; exit 2; }
[[ $(git -C "$source_dir" rev-parse HEAD) == "$revision" ]] || { echo 'Unexpected OpenWrt revision.'; exit 2; }
for input in "$kernel_patch" "$debug_patch" "$target_patch" "$nvram_source" "$radio_mac_file" "$nvram_extractor" "$stock_kernel" "$stock_flash" "$artifact_dir/configs/v25.seed" "$artifact_dir/scripts/c3150-v25-trampoline.S"; do
    [[ -f "$input" ]] || { echo "Missing required V25 input: $input"; exit 2; }
done

# Validate the two previously proven source patches before starting the build.
python3 - "$kernel_patch" "$debug_patch" <<'PY'
import pathlib, re, sys
patch = pathlib.Path(sys.argv[1]).read_text()
match = re.search(r'^@@ -0,0 \+1,(\d+) @@\n((?:\+.*\n?)*)', patch, re.M)
if not match:
    raise SystemExit('FAIL: DTS creation hunk was not found.')
declared = int(match.group(1))
added = match.group(2).splitlines()
if len(added) != declared:
    raise SystemExit(f'FAIL: DTS hunk declares {declared} lines but contains {len(added)}.')
dts = '\n'.join(line[1:] for line in added) + '\n'
if dts.count('{') != dts.count('}') or not dts.rstrip().endswith('};'):
    raise SystemExit('FAIL: DTS payload is truncated or has unbalanced braces.')
expected_memory = '''\tmemory@0 {
\t\tdevice_type = "memory";
\t\treg = <0x00000000 0x08000000>,
\t\t      <0x88000000 0x08000000>;
\t};'''
if dts.count(expected_memory) != 1 or '<0x00000000 0x10000000>' in dts:
    raise SystemExit('FAIL: DTS does not contain the proven split 256 MiB memory map.')
for fragment in (
    '&usb2 {\n\tvcc-gpio = <&chipcommon 13 GPIO_ACTIVE_HIGH>;\n};',
    '&usb3 {\n\tvcc-gpio = <&chipcommon 12 GPIO_ACTIVE_HIGH>;\n};',
    '&usb3_phy {\n\tstatus = "okay";\n};',
):
    if dts.count(fragment) != 1:
        raise SystemExit(f'FAIL: DTS lacks exact USB fragment: {fragment!r}')
debug_patch = pathlib.Path(sys.argv[2]).read_text()
removed = [x for x in debug_patch.splitlines() if x.startswith('-') and not x.startswith('---')]
added_debug = [x for x in debug_patch.splitlines() if x.startswith('+') and not x.startswith('+++')]
if removed != ['-\tdepends on !ARCH_MULTIPLATFORM'] or added_debug != ['+\tdepends on ARCH_BCM_5301X || !ARCH_MULTIPLATFORM']:
    raise SystemExit('FAIL: debug patch changes more than the proven Kconfig dependency.')
print(f'Validated complete DTS patch: {declared} lines; split memory and USB power/PHY')
print('Validated scoped DEBUG_UNCOMPRESS dependency patch')
PY

cd "$source_dir"
dirty=$(git status --porcelain --untracked-files=no)
if [[ -n "$dirty" ]]; then
    echo 'Tracked OpenWrt files already contain changes; leaving them untouched.'
    printf '%s\n' "$dirty"
    exit 2
fi

mkdir -p "$(dirname "$kernel_patch_dst")" "$(dirname "$board_nvram_dst")" "$output_dir"
cleanup_source_changes() {
    git checkout -- target/linux/bcm53xx/image/Makefile \
        target/linux/bcm53xx/base-files/etc/board.d/02_network \
        target/linux/bcm53xx/config-6.12
    rm -f "$kernel_patch_dst" "$debug_patch_dst" "$board_nvram_dst" \
        target/linux/bcm53xx/base-files/etc/uci-defaults/99-c3150-lan-ip \
        arch/arm/boot/dts/broadcom/bcm47094-tplink-archer-c3150-v2.dts
}
trap 'result=$?; cleanup_source_changes; if (( result != 0 )); then printf "\nBUILD FAILED (exit %s). See %s\n" "$result" "$log_file"; fi' EXIT

radio1_mac=$(sed -n 's/^RADIO1_MAC=//p' "$radio_mac_file")
radio2_mac=$(sed -n 's/^RADIO2_MAC=//p' "$radio_mac_file")
[[ $(grep -c '^RADIO1_MAC=' "$radio_mac_file") -eq 1 && $(grep -c '^RADIO2_MAC=' "$radio_mac_file") -eq 1 ]] || {
    echo 'FAIL: radio-macs.txt must contain exactly one RADIO1_MAC and RADIO2_MAC line.'; exit 2;
}
python3 "$nvram_extractor" "$nvram_source" "$board_nvram_dst" "$radio1_mac" "$radio2_mac"
for value in \
    'devpath1=pcie/1/1/' \
    'devpath2=pcie/2/1/'; do
    grep -Fqx "$value" "$board_nvram_dst" || { echo "FAIL: generated board NVRAM lacks $value"; exit 2; }
done
for radio in 1 2; do
    grep -Eq "^${radio}:macaddr=([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$" "$board_nvram_dst" || {
        echo "FAIL: generated board NVRAM lacks a valid radio ${radio} MAC address"; exit 2;
    }
done
if grep -Eiq '(ssid|wpa|psk|password|passwd|wps_pin|http_)' "$board_nvram_dst"; then
    echo 'FAIL: sanitized board NVRAM contains a forbidden configuration key.'
    exit 2
fi
echo 'Validated sanitized dual-radio board NVRAM and physical radio MACs.'

for destination in "$kernel_patch_dst" "$debug_patch_dst"; do
    [[ ! -e "$destination" ]] || { echo "Unexpected patch: $destination"; exit 2; }
done
cp "$kernel_patch" "$kernel_patch_dst"
cp "$debug_patch" "$debug_patch_dst"
git apply --check "$target_patch"
git apply "$target_patch"

# Validate the generated DTS itself, avoiding the V14 truncated-hunk failure.
git apply --check --include='arch/arm/boot/dts/broadcom/bcm47094-tplink-archer-c3150-v2.dts' "$kernel_patch_dst"
git apply --include='arch/arm/boot/dts/broadcom/bcm47094-tplink-archer-c3150-v2.dts' "$kernel_patch_dst"
generated_dts=arch/arm/boot/dts/broadcom/bcm47094-tplink-archer-c3150-v2.dts
declared_lines=$(sed -n 's/^@@ -0,0 +1,\([0-9][0-9]*\) @@.*/\1/p' "$kernel_patch" | head -n1)
[[ -n "$declared_lines" && $(wc -l < "$generated_dts") -eq "$declared_lines" ]] || {
    echo "FAIL: generated DTS line count differs from declared $declared_lines."; exit 2;
}
cmp -s <(sed -n "/^@@ -0,0 +1,$declared_lines @@/,$ { /^+/ { /^+++/! s/^+//p } }" "$kernel_patch") "$generated_dts" || {
    echo 'FAIL: generated DTS differs from the patch payload.'; exit 2;
}
git checkout -- arch/arm/boot/dts/broadcom/Makefile 2>/dev/null || true
rm -f "$generated_dts"

# Pin the exact feed revisions used by the hardware-proven V22 build.  Moving
# feed heads made later retries non-reproducible and introduced unrelated
# Kconfig dependency errors.
declare -A feed_revisions=(
    [packages]=16aaa680ddbec779c8f5623d917cfcd32ab1f1a4
    [luci]=842f055efb1560e6f320629ea4f121d671a14586
    [routing]=4b9891b9136259f93294a424507ed24c5e8c1cbd
    [telephony]=5d68d53c160a325ea9d03fce393e051573bcc736
    [video]=644a66261288b4a95dbc6e46fe805d33cb9f71d9
)
for feed in packages luci routing telephony video; do
    [[ -d "feeds/$feed/.git" ]] || { echo "FAIL: feed checkout missing: $feed"; exit 2; }
    [[ -z $(git -C "feeds/$feed" status --porcelain) ]] || { echo "FAIL: feed has local changes: $feed"; exit 2; }
    git -C "feeds/$feed" cat-file -e "${feed_revisions[$feed]}^{commit}"
    git -C "feeds/$feed" checkout --quiet --detach "${feed_revisions[$feed]}"
    [[ $(git -C "feeds/$feed" rev-parse HEAD) == "${feed_revisions[$feed]}" ]] || { echo "FAIL: feed pin failed: $feed"; exit 2; }
done
echo 'Validated and pinned the exact V22 feed revisions.'
./scripts/feeds install -a
printf '\nCONFIG_DEBUG_UNCOMPRESS=y\n' >> target/linux/bcm53xx/config-6.12

cp "$artifact_dir/configs/v25.seed" .config
make defconfig

# Clean the old kernel tree so the V25 kmod ABI and rootfs are built together.
jobs=$(nproc)
make target/linux/clean V=s
if find build_dir -type f -path 'build_dir/target-*/linux-bcm53xx_generic/linux-6.12.*/arch/arm/Kconfig.debug' -print -quit | grep -q .; then
    echo 'FAIL: target/linux/clean left a stale bcm53xx kernel tree.'
    exit 3
fi
make defconfig
make target/linux/prepare -j"$jobs" V=s

mapfile -t patched_kconfigs < <(find build_dir -type f -path 'build_dir/target-*/linux-bcm53xx_generic/linux-6.12.*/arch/arm/Kconfig.debug' -print)
if (( ${#patched_kconfigs[@]} != 1 )); then
    echo "Expected one patched ARM Kconfig; found ${#patched_kconfigs[@]}."; printf '%s\n' "${patched_kconfigs[@]}"; exit 3
fi
grep -Fqx $'\tdepends on ARCH_BCM_5301X || !ARCH_MULTIPLATFORM' "${patched_kconfigs[0]}" || {
    echo 'Prepared kernel source lacks the scoped dependency.'; exit 3;
}
make target/linux/compile -j"$jobs" V=s

mapfile -t kernel_configs < <(find build_dir -type f -path 'build_dir/target-*/linux-bcm53xx_generic/linux-6.12.*/.config' -print)
if (( ${#kernel_configs[@]} != 1 )); then
    echo "Expected one compiled bcm53xx target kernel config; found ${#kernel_configs[@]}."; printf '%s\n' "${kernel_configs[@]}"; exit 3
fi
for setting in \
    CONFIG_ARCH_MULTIPLATFORM=y CONFIG_ARCH_BCM_5301X=y CONFIG_DEBUG_BCM_5301X=y CONFIG_DEBUG_LL=y \
    'CONFIG_DEBUG_LL_INCLUDE="debug/8250.S"' CONFIG_DEBUG_UART_PHYS=0x18000300 \
    CONFIG_DEBUG_UART_VIRT=0xf1000300 CONFIG_DEBUG_UNCOMPRESS=y; do
    grep -qx "$setting" "${kernel_configs[0]}" || { echo "Compiled kernel setting missing: $setting"; exit 3; }
done
for setting in \
    CONFIG_TARGET_bcm53xx_generic_DEVICE_tplink_archer-c3150-v2=y CONFIG_TARGET_ROOTFS_SQUASHFS=y \
    CONFIG_PACKAGE_luci=y CONFIG_PACKAGE_uhttpd=y CONFIG_PACKAGE_rpcd-mod-luci=y \
    CONFIG_PACKAGE_kmod-brcmfmac=y CONFIG_PACKAGE_brcmfmac-firmware-4366c0-pcie=y \
    CONFIG_PACKAGE_wpad-basic-mbedtls=y CONFIG_PACKAGE_iw=y CONFIG_PACKAGE_iwinfo=y CONFIG_PACKAGE_wireless-regdb=y \
    CONFIG_PACKAGE_kmod-usb2=y CONFIG_PACKAGE_kmod-usb-ohci=y CONFIG_PACKAGE_kmod-usb3=y \
    CONFIG_PACKAGE_kmod-usb-storage=y CONFIG_PACKAGE_kmod-usb-storage-uas=y \
    CONFIG_PACKAGE_block-mount=y CONFIG_PACKAGE_usbutils=y \
    CONFIG_PACKAGE_kmod-fs-ext4=y CONFIG_PACKAGE_kmod-fs-vfat=y CONFIG_PACKAGE_kmod-fs-exfat=y; do
    grep -qx "$setting" .config || { echo "Required setting missing: $setting"; exit 3; }
done
echo 'Validated matched V25 kernel and package configuration.'

make download -j"$jobs"
make -j"$jobs"

mapfile -t staged_roots < <(find staging_dir -mindepth 2 -maxdepth 2 -type d -name root-bcm53xx -print)
mapfile -t final_roots < <(find build_dir -mindepth 2 -maxdepth 2 -type d -name root-bcm53xx -print)
if (( ${#staged_roots[@]} != 1 || ${#final_roots[@]} != 1 )); then
    echo "Expected one staged and one final root; found ${#staged_roots[@]} and ${#final_roots[@]}."; exit 4
fi
staged_root="${staged_roots[0]}"; final_root="${final_roots[0]}"; root="$final_root"
[[ -x "$root/usr/sbin/uhttpd" && -e "$root/www/cgi-bin/luci" && -f "$root/usr/lib/rpcd/luci.so" ]] || {
    echo 'FAIL: LuCI/uhttpd/rpcd runtime is incomplete.'; exit 4;
}
find "$root/lib/modules" -type f -name 'brcmfmac.ko*' -print -quit | grep -q . || { echo 'FAIL: brcmfmac module is absent.'; exit 4; }
[[ -f "$root/lib/firmware/brcm/brcmfmac4366c-pcie.bin" ]] || { echo 'FAIL: BCM4366C0 firmware is absent.'; exit 4; }
cmp -s "$board_nvram_dst" "$final_root/lib/firmware/brcm/brcmfmac4366c-pcie.tplink,archer-c3150-v2.txt" || {
    echo 'FAIL: final root lacks the exact board NVRAM.'; exit 4;
}
([[ -x "$root/usr/sbin/wpad" ]] || [[ -x "$root/usr/sbin/hostapd" ]]) || { echo 'FAIL: AP daemon is absent.'; exit 4; }
[[ -x "$root/usr/sbin/iw" && -x "$root/usr/bin/iwinfo" ]] || { echo 'FAIL: Wi-Fi diagnostic tools are absent.'; exit 4; }
for module in bcma-hcd ehci-hcd ehci-platform ohci-hcd ohci-platform xhci-hcd xhci-plat-hcd usb-storage uas sd_mod ext4 vfat exfat; do
    find "$root/lib/modules" -type f -name "$module.ko*" -print -quit | grep -q . || {
        echo "FAIL: required USB/storage module is absent: $module"; exit 4;
    }
done
[[ -x "$root/usr/libexec/lsusb-usbutils" && -x "$root/sbin/block" ]] || {
    echo 'FAIL: usbutils backend or block-mount runtime is absent.'; exit 4;
}
find build_dir -type f -path '*/usbutils.alternatives' -exec grep -Fqx '200:/usr/bin/lsusb:/usr/libexec/lsusb-usbutils' {} \; -print -quit | grep -q . || {
    echo 'FAIL: usbutils does not declare the /usr/bin/lsusb alternative.'; exit 4;
}
echo 'Validated V25 persistent root: LuCI, Wi-Fi, USB hosts, storage, filesystems, lsusb and block-mount.'

mapfile -t rootfs_candidates < <(find build_dir -type f -path 'build_dir/target-*/linux-bcm53xx_generic/root.squashfs' -print)
mapfile -t kernel_images < <(find build_dir -type f -path 'build_dir/target-*/linux-bcm53xx_generic/zImage' -print)
mapfile -t board_dtbs < <(find build_dir -type f -path 'build_dir/target-*/linux-bcm53xx_generic/image-bcm47094-tplink-archer-c3150-v2.dtb' -print)
if (( ${#rootfs_candidates[@]} != 1 || ${#kernel_images[@]} != 1 || ${#board_dtbs[@]} != 1 )); then
    echo "Expected one rootfs, zImage and DTB; found ${#rootfs_candidates[@]}, ${#kernel_images[@]}, ${#board_dtbs[@]}."; exit 4
fi

kernel_dtb="$output_dir/c3150_openwrt_persistent_usb_v25.zimage"
dtb_copy="$output_dir/.c3150_openwrt_persistent_usb_v25.dtb"
decoded_dts="$output_dir/.c3150_openwrt_persistent_usb_v25.dts"
rootfs="$output_dir/c3150_openwrt_persistent_usb_v25.rootfs.squashfs"
rootfs_partition="$output_dir/c3150_openwrt_persistent_usb_v25.rootfs-partition.bin"
cp "${board_dtbs[0]}" "$dtb_copy"
cat "${kernel_images[0]}" "$dtb_copy" > "$kernel_dtb"
cp "${rootfs_candidates[0]}" "$rootfs"
cp .config "$output_dir/openwrt.config"

python3 - "$kernel_dtb" "$dtb_copy" "$rootfs" "$rootfs_partition" <<'PY'
import pathlib, struct, sys
kernel_path, dtb_path, rootfs_path, part_path = map(pathlib.Path, sys.argv[1:])
kernel, dtb, rootfs = kernel_path.read_bytes(), dtb_path.read_bytes(), rootfs_path.read_bytes()
if len(kernel) < 0x40 or struct.unpack_from('<I', kernel, 0x24)[0] != 0x016F2818:
    raise SystemExit('FAIL: ARM zImage magic is absent')
if not kernel.endswith(dtb) or dtb[:4] != bytes.fromhex('d00dfeed'):
    raise SystemExit('FAIL: exact C3150 DTB is not appended')
if rootfs[:4] != b'hsqs' or len(rootfs) < 96:
    raise SystemExit('FAIL: invalid SquashFS')
bytes_used = struct.unpack_from('<Q', rootfs, 40)[0]
if not 96 <= bytes_used <= len(rootfs):
    raise SystemExit(f'FAIL: invalid SquashFS bytes_used {bytes_used}')
part_size = 0x1a80000
if len(rootfs) > part_size:
    raise SystemExit(f'FAIL: rootfs {len(rootfs)} exceeds partition {part_size}')
part_path.write_bytes(rootfs + b'\xff' * (part_size - len(rootfs)))
if part_path.stat().st_size != part_size:
    raise SystemExit('FAIL: padded rootfs partition size differs')
print(f'Validated kernel+DTB: {len(kernel)} bytes')
print(f'Validated SquashFS: file={len(rootfs)}, bytes_used={bytes_used}')
print(f'Validated full rootfs partition: {part_size} bytes')
PY

kernel_tree=$(dirname "${kernel_configs[0]}")
dtc_path="$kernel_tree/scripts/dtc/dtc"
[[ -x "$dtc_path" ]] || { echo "FAIL: kernel dtc missing: $dtc_path"; exit 5; }
"$dtc_path" -I dtb -O dts -o "$decoded_dts" "$dtb_copy"
python3 - "$decoded_dts" <<'PY'
import pathlib, re, sys
dts = pathlib.Path(sys.argv[1]).read_text()
node = re.search(r'\bmemory@0\s*\{(.*?)\n\s*\};', dts, re.S)
prop = re.search(r'\breg\s*=\s*<([^>]*)>\s*;', node.group(1), re.S) if node else None
cells = [int(x, 0) for x in prop.group(1).split()] if prop else []
if cells != [0, 0x08000000, 0x88000000, 0x08000000]:
    raise SystemExit(f'FAIL: final DTB memory cells differ: {cells}')
for gpio in (0x0d, 0x0c):
    pattern = rf'vcc-gpio\s*=\s*<0x[0-9a-f]+\s+0x{gpio:02x}\s+0x00>\s*;'
    if not re.search(pattern, dts):
        raise SystemExit(f'FAIL: final DTB lacks active-high USB power GPIO {gpio}')
phy = re.search(r'usb3-phy@10\s*\{(.*?)\n\s*\};', dts, re.S)
if not phy or 'status = "okay";' not in phy.group(1):
    raise SystemExit('FAIL: final DTB does not enable the USB3 PHY')
for label in ('boot', 'reserved', 'vendor-calibration', 'nvram'):
    block = re.search(r'partition@[0-9a-f]+\s*\{(?:(?!partition@).)*?label\s*=\s*"' + re.escape(label) + r'";(?:(?!partition@).)*?\};', dts, re.S)
    if not block or 'read-only;' not in block.group(0): raise SystemExit(f'FAIL: {label} is not protected')
for label in ('linux', 'rootfs'):
    block = re.search(r'partition@[0-9a-f]+\s*\{(?:(?!partition@).)*?label\s*=\s*"' + label + r'";(?:(?!partition@).)*?\};', dts, re.S)
    if not block or 'read-only;' in block.group(0): raise SystemExit(f'FAIL: {label} write status differs')
print('Validated final DTB memory, USB power/PHY and flash protection boundaries.')
PY

# Create the reversible RAM-test kernel which mounts flash0.rootfs.
trampoline_src="$artifact_dir/scripts/c3150-v25-trampoline.S"
object="$output_dir/.trampoline.o"; elf="$output_dir/.trampoline.elf"
trampoline="$output_dir/.trampoline.bin"; padded="$output_dir/.trampoline.padded"
ram_test="$output_dir/c3150_openwrt_persistent_usb_v25.ram-test.bin"
gcc_path=$(find "$source_dir/staging_dir" -name arm-openwrt-linux-muslgnueabi-gcc -print -quit)
[[ -n "$gcc_path" ]] || { echo 'OpenWrt ARM cross-compiler was not found.'; exit 5; }
tool_prefix=${gcc_path%gcc}
"$gcc_path" -c -x assembler-with-cpp -march=armv7-a -marm -o "$object" "$trampoline_src"
"${tool_prefix}ld" -Ttext=0x00008000 -e _start -o "$elf" "$object"
"${tool_prefix}objcopy" -O binary "$elf" "$trampoline"
(( $(stat -c %s "$trampoline") > 0 && $(stat -c %s "$trampoline") <= 4096 )) || { echo 'FAIL: trampoline size invalid'; exit 5; }
dd if=/dev/zero of="$padded" bs=4096 count=1 status=none
dd if="$trampoline" of="$padded" conv=notrunc status=none
cat "$padded" "$kernel_dtb" > "$ram_test"
python3 - "$ram_test" "$kernel_dtb" <<'PY'
import hashlib, pathlib, struct, sys
wrapped, kernel = map(lambda p: pathlib.Path(p).read_bytes(), sys.argv[1:])
if wrapped[4096:] != kernel or struct.unpack_from('<I', wrapped, 4096 + 0x24)[0] != 0x016f2818:
    raise SystemExit('FAIL: RAM wrapper payload differs')
if 0x8000 + len(wrapped) >= 0x00f00000:
    raise SystemExit(f'FAIL: RAM test overlaps CFE at 0x00f00000 ({len(wrapped)} bytes)')
print(f'V25 RAM-test bytes: {len(wrapped)}; load end: 0x{0x8000 + len(wrapped):08x}')
print(f'V25 RAM-test SHA256: {hashlib.sha256(wrapped).hexdigest()}')
PY

# Package the matching kernel with the exact V20-proven TP-Link header method.
lzma="$source_dir/staging_dir/host/bin/lzma"
kernel_lzma="$output_dir/c3150_openwrt_persistent_usb_v25.kernel-payload.lzma"
decoded="$output_dir/.kernel-payload.decoded"
kernel_full="$output_dir/c3150_openwrt_persistent_usb_v25.kernel-full-4MiB.bin"
stock_kernel_body="$output_dir/c3150_stock_kernel_body_after_header.RECOVERY.bin"
[[ -x "$lzma" ]] || { echo "FAIL: OpenWrt LZMA tool missing: $lzma"; exit 5; }
"$lzma" e "$kernel_dtb" -d16 "$kernel_lzma"
"$lzma" d "$kernel_lzma" "$decoded"
cmp -s "$kernel_dtb" "$decoded" || { echo 'FAIL: kernel LZMA round trip differs.'; exit 5; }
python3 - "$stock_kernel" "$kernel_dtb" "$kernel_lzma" "$kernel_full" "$stock_kernel_body" <<'PY'
from pathlib import Path
import hashlib, lzma, struct, sys
stock_path,kernel_path,payload_path,full_path,recovery_path=map(Path,sys.argv[1:])
stock,kernel,payload=stock_path.read_bytes(),kernel_path.read_bytes(),payload_path.read_bytes()
PART,HDR=0x400000,0x200
if len(stock)!=PART or stock[:4]!=bytes.fromhex('03000003'):
    raise SystemExit('FAIL: input stock kernel is not a supported 4 MiB TP-Link partition')
checks={0x6c:0x80008000,0x74:HDR,0x7c:0x400000,0x80:0x00ebc000}
for off,want in checks.items():
    got=struct.unpack_from('<I',stock,off)[0]
    if got!=want: raise SystemExit(f'FAIL: stock header field {off:#x}: {got:#x} != {want:#x}')
if payload[:5]!=bytes.fromhex('5d00000100') or int.from_bytes(payload[5:13],'little')!=len(kernel):
    raise SystemExit('FAIL: V25 LZMA header differs from proven format')
if lzma.decompress(payload,format=lzma.FORMAT_ALONE)!=kernel:
    raise SystemExit('FAIL: V25 LZMA payload decode differs')
if HDR+len(payload)>PART: raise SystemExit('FAIL: V25 kernel payload exceeds 4 MiB partition')
header=bytearray(stock[:HDR]); struct.pack_into('<I',header,0x78,len(payload))
changed=[i for i,(a,b) in enumerate(zip(stock[:HDR],header)) if a!=b]
expected=[i for i in range(0x78,0x7c) if stock[i]!=header[i]]
if changed!=expected: raise SystemExit(f'FAIL: header changes escaped kernel length: {changed}')
full=bytes(header)+payload+b'\xff'*(PART-HDR-len(payload))
if len(full)!=PART: raise SystemExit('FAIL: V25 kernel image is not 4 MiB')
v20_hash='193d05ba7db4972d50cd957d7a948477d54f29e29909c26ac39896321a5cd7e1'
full_hash=hashlib.sha256(full).hexdigest()
if full_hash==v20_hash:
    raise SystemExit('FAIL: V25 kernel unexpectedly equals V20 despite the USB DTB change')
full_path.write_bytes(full); recovery_path.write_bytes(stock[HDR:])
print(f'Validated V25 compressed kernel: {len(payload)} bytes; full partition: {len(full)} bytes')
print(f'Input stock kernel SHA256: {hashlib.sha256(stock).hexdigest()}')
print(f'Header bytes changed only for kernel length: {[hex(i) for i in changed]}')
print(f'Validated new V25 kernel partition SHA256: {full_hash}')
print(f'Confirmed V25 differs from installed V20 as required: {v20_hash}')
PY

# Preserve exact stock recovery images from verified local dumps.
stock_rootfs="$output_dir/c3150_stock_rootfs_original.RECOVERY.bin"
[[ -f "$stock_flash" && $(stat -c %s "$stock_flash") -eq 33554432 ]] || {
    echo 'FAIL: input/stock-flash.bin must be an exact 32 MiB flash dump.'; exit 6;
}
[[ $(dd if="$stock_flash" bs=1 skip=$((0x480000)) count=4 status=none | od -An -tx1 | tr -d ' \n') == 68737173 ]] || {
    echo 'FAIL: stock flash rootfs partition does not begin with SquashFS magic.'; exit 6;
}
dd if="$stock_flash" of="$stock_rootfs" bs=65536 skip=72 count=424 status=none

(
    cd "$output_dir"
    sha256sum \
        "$(basename "$kernel_dtb")" \
        "$(basename "$kernel_lzma")" \
        "$(basename "$kernel_full")" \
        "$(basename "$rootfs")" \
        "$(basename "$rootfs_partition")" \
        "$(basename "$ram_test")" \
        "$(basename "$stock_rootfs")" \
        "$(basename "$stock_kernel_body")" | tee SHA256SUMS
)
cat > "$output_dir/README.txt" <<'EOF'
C3150 V25 matched persistent USB validation set

v25-usb-rootfs.bin        full 0x1a80000-byte flash0.rootfs image
v25-usb-ram-test.bin      RAM-only matching kernel which mounts flash0.rootfs
v25-usb-kernel-full.bin   complete 0x400000-byte flash0.kernel image

Stage 1 writes rootfs, then RAM-boots the matching V25 kernel. After hardware
validation, upload the complete V25 kernel partition and write it from running
OpenWrt with mtd. Never pass the full kernel file to CFE flash -noheader.
Never write boot, reserved, vendor-calibration or NVRAM partitions.
EOF
rm -f "$object" "$elf" "$trampoline" "$padded" "$dtb_copy" "$decoded_dts" "$decoded"
printf '\nV25 MATCHED PERSISTENT USB BUILD OK\n'
echo "Artifacts: $output_dir"
echo "Stage 1 rootfs:  $rootfs_partition"
echo "Stage 1 RAM test: $ram_test"
echo "Stage 2 kernel:   $kernel_full (write from OpenWrt with mtd only)"
echo 'Router unchanged by this build.'
