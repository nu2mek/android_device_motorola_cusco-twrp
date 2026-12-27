#!/usr/bin/env bash
# Makes a Magisk installer ZIP (v27+ / v31 tested) work on Motorola cusco.
#
# Why: cusco keeps kernel + generic ramdisk in boot_a/boot_b and leaves
# init_boot_a/init_boot_b completely zeroed. Magisk's find_boot_image() sees an
# init_boot partition on kernel >= 5.10 (is_gt_gki_13) and tries to unpack
# init_boot_b, which fails with "! Unable to unpack boot image" (and because the
# script already rewrote /data/adb/magisk before unpacking, it leaves a version
# mismatch with the Magisk still patched into boot_b).
#
# This script patches assets/util_functions.sh so init_boot is only used when it
# actually starts with the "ANDROID!" boot-image magic; otherwise Magisk falls
# back to boot$SLOT like it does on devices without init_boot.
#
# Usage: tools/patch-magisk-for-cusco.sh Magisk-v31.0.zip Magisk-v31.0-cusco.zip
set -euo pipefail
IN=${1:?input Magisk zip}
OUT=${2:-${IN%.zip}-cusco.zip}

python3 - "$IN" "$OUT" <<'PY'
import sys, zipfile

src, dst = sys.argv[1], sys.argv[2]
old = '''  elif [ -e "/dev/block/by-name/init_boot$SLOT" ] && is_gt_gki_13; then
    # init_boot is only used with GKI 13+. It is possible that some devices with init_boot
    # partition still uses Android 12 GKI or previous kernels, so we need to explicitly detect that scenario.
    BOOTIMAGE="/dev/block/by-name/init_boot$SLOT"
'''
new = '''  elif [ -e "/dev/block/by-name/init_boot$SLOT" ] && is_gt_gki_13 && \\
    [ "$(dd if="/dev/block/by-name/init_boot$SLOT" bs=8 count=1 2>/dev/null | od -An -tx1 | tr -d ' \\n')" = "414e44524f494421" ]; then
    # init_boot is only used with GKI 13+ when it actually holds a boot image (magic "ANDROID!").
    # Some Motorola stock layouts (cusco) leave init_boot zeroed and keep kernel+ramdisk in boot.
    BOOTIMAGE="/dev/block/by-name/init_boot$SLOT"
'''

with zipfile.ZipFile(src) as zin:
    uf = zin.read('assets/util_functions.sh').decode()
    if new not in uf:
        if old not in uf:
            sys.exit('error: unsupported Magisk zip (find_boot_image pattern not found); '
                     'use the Magisk app "Select and Patch a File" with boot.img instead')
        uf = uf.replace(old, new)
    with zipfile.ZipFile(dst, 'w') as zout:
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename == 'assets/util_functions.sh':
                data = uf.encode()
            zi = zipfile.ZipInfo(item.filename, date_time=item.date_time)
            zi.compress_type = item.compress_type
            zi.external_attr = item.external_attr
            zi.internal_attr = item.internal_attr
            zi.create_system = item.create_system
            zout.writestr(zi, data)
print('wrote', dst)
PY
