# TWRP 3.7.1_14 for Motorola Edge 50 Fusion XT2429-1 (cusco, LATAM RETLA)

> **NOT FOR cuscoi (XT2429-2, Snapdragon 7s Gen 2).** This tree is only for
> **XT2429-1 cusco / Snapdragon 6 Gen 1 (SM6450, parrot)**, e.g. build
> cusco_g-user 16 W1UU36H.21-14-3 (RETLA, cid50). Flashing the wrong
> codename can brick the phone. Verify with fastboot getvar product -> cusco.

Unofficial TWRP based on the proven cuscoi tree by Sebas-Git-Tail /
Motorola-Parrot, adapted for cusco:

- Prebuilt kernel + DTB extracted from stock RETLA firmware
  XT2429-1_CUSCO_RETLA_16_W1UU36H.21-14-3 (boot.img kernel 45 MB, vendor_boot dtb 379 KB).
  Recovery partition is header-v4, kernel-less, LZ4 ramdisk, 128 MiB (same as stock recovery.img).
- Fingerprint set to the RETLA Android 16 build above (no 2099 patch-date hack).
- Decryption patches (patches/, bases in patches/BASES) are the same safety
  patches as cuscoi: vold/keystore2 must not delete keys and PIN handling for
  main user only. /data is mounted read-write after a successful PIN decrypt
  (the temporary read-only guard was removed once decryption was verified on
  cusco hardware; MTP writes, ZIP installs and backups need rw /data).
- Touch/charger modules are loaded from vendor_dlkm on the device
  (TW_LOAD_VENDOR_MODULES); exact names may need adjustment after first boot test.

## Status

- [x] Builds in GitHub Actions
- [x] Boots on XT2429-1, screen/touch/ADB, CPU temperature indicator
- [x] FBE decryption with PIN (verified on Evolution X 17, encrypted /data mounted rw)
- [x] MTP + ADB at the same time (ffs.mtp over configfs, 22B8:2E76); reads, writes and ZIP install verified
- [x] Magisk 31.0 install via patched ZIP (see "Magisk" below)
- [ ] fastbootd flashing (gadget enumeration fix in tree, pending on-device test), backup/restore

Notes from hardware testing:

- The decrypt screen used to show `Failed to mount '/system_dlkm' (Block device required)` in
  red even though decryption succeeded ("User 0 Decrypted Successfully / Data successfully
  decrypted"). Current cusco ROMs expose no dm device for `system_dlkm`, so the entry was
  removed from `recovery.fstab`; older builds still show it and it is harmless.
- The `usbotg` `voldmanaged` line made TWRP enumerate internal UFS LUNs as
  `/storage/usbotg-*` and flood the log with `Unable to locate parent partition` errors.
  Removed; no OTG auto-mount for now.
- MTP transfers are now fast in this build (ffs.mtp over configfs). Dolphin/gvfs may still
  briefly show a copy as "Stalled" while the file actually arrives complete; for very large
  files `adb push` / `adb pull` (~40-90 MB/s in recovery) remain the most reliable option.

Treat this as **beta1**: do not flash until the Actions build succeeds and you
have backed up stock recovery.

## Build (GitHub Actions - recommended)

1. Create a new GitHub repo, push this whole folder to it (keep .github/workflows/build.yml).
2. Repo -> Actions -> **Build TWRP cusco** -> Run workflow.
3. Download artifact twrp-cusco-RETLA-beta1 from the finished run.
   Expected: twrp-3.7.1_14-cusco-RETLA-W1UU36H.21-14-3-beta1.img + .sha256

Local equivalent:

    mkdir -p ~/android/twrp && cd ~/android/twrp
    repo init -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-14.1
    repo sync -j$(nproc --all)
    git clone <this-repo-url> -b twrp-14.1 device/motorola/cusco
    device/motorola/cusco/tools/apply-patches.sh
    repo sync external/guava
    export ALLOW_MISSING_DEPENDENCIES=true
    source build/envsetup.sh && lunch twrp_cusco-ap2a-eng && mka recoveryimage
    device/motorola/cusco/tools/pack.sh twrp-cusco.img

CUSCO_NOCRYPTO=true builds without decryption.

## Install (only after a successful build)

Keep a copy of your stock recovery.img from the RETLA firmware first.
Unlocking the bootloader wipes the phone.

    adb reboot bootloader
    fastboot getvar product        # must say cusco
    fastboot getvar current-slot
    fastboot flash recovery_a twrp-3.7.1_14-cusco-RETLA-W1UU36H.21-14-3-beta1.img  # _b if slot is b
    fastboot reboot recovery

To go back: flash stock recovery.img to the same slot. **Never relock the
bootloader with custom partitions** - on newer Motorolas that can leave
"No valid operating system".

## Magisk

cusco keeps kernel + generic ramdisk in `boot_a`/`boot_b` and leaves
`init_boot_a`/`init_boot_b` completely zeroed. The stock Magisk ZIP (v27+ / v31)
sees an `init_boot` partition on kernel >= 5.10 and tries to patch
`init_boot_b`, which fails with `! Unable to unpack boot image` **after** it has
already overwritten `/data/adb/magisk` with the new version (leaving it out of
sync with the Magisk still patched into `boot_b`).

Use one of these instead:

    # Option A (preferred on current builds): in TWRP this tree removes the
    # zeroed init_boot_by-name nodes in early-init, so even the STOCK
    # Magisk-v31.0.zip falls back to boot_b. Just Install the unmodified zip
    # and confirm the log prints "Target image: /dev/block/by-name/boot_b".
    #
    # Option A-fallback (older TWRP builds that still expose init_boot):
    # patched ZIP, then flash it in TWRP (Install -> select zip)
    tools/patch-magisk-for-cusco.sh Magisk-v31.0.zip Magisk-v31.0-cusco.zip
    adb push Magisk-v31.0-cusco.zip /sdcard/Download/
    # in TWRP: Install -> Magisk-v31.0-cusco.zip (target must print boot_b)

    # Option B: Magisk app -> Install -> Select and Patch a File -> boot.img
    # (dump boot_b from TWRP: adb shell dd if=/dev/block/by-name/boot_b of=/sdcard/boot.img)
    # then flash the patched image to the boot partition (NOT init_boot).

The patched ZIP only changes `find_boot_image()` so `init_boot` is used only when
it starts with the `ANDROID!` boot magic; otherwise Magisk falls back to
`boot$SLOT`. TWRP itself lives in `recovery_b`, so patching `boot_b` does not
overwrite TWRP. Keep a raw backup of `boot_b` on /sdcard before flashing; the
Magisk installer also stores the unpatched image in `/data/magisk_backup_<sha1>/`.
Verify after flashing: `/data/adb/magisk/magisk -c` should print
`31.0:MAGISK:R (31000)`.

## Credits

- TeamWin TWRP, Motorola-Parrot, Sebas-Git-Tail (cuscoi tree this is adapted from)
- Muse Ember 1.1 and DeepSeek 4.1 Flash (builds 12-14) for the code
- Kernel/DTB/vendor blobs: Motorola stock firmware (owners retain rights)
- Source firmware: lolinet mirrors, XT2429-1 RETLA W1UU36H.21-14-3

## Build your own

You do not need a release build to try this tree. Either build it yourself on
GitHub Actions (recommended, no local setup) or locally on Linux.

### Option 1: GitHub Actions (recommended)

1. Fork this repository (or clone it into a new GitHub repo, keeping
   `.github/workflows/build.yml`).
2. Go to the **Actions** tab -> **Build TWRP cusco (XT2429-1 LATAM)** ->
   **Run workflow**. Leave "Build without crypto" unchecked unless you want a
   no-decryption build (`CUSCO_NOCRYPTO=true`).
3. Wait for the run to finish (~1h15m on a GitHub-hosted runner). The runner
   frees disk space, adds a 16G swapfile (soong's Go heap would otherwise eat
   the runner's RAM), syncs `twrp-14.1`, applies the cusco patches
   (`patches/`, see `patches/BASES`), builds `recoveryimage`, then repacks it
   stock-style (header v4, kernel-less, LZ4 ramdisk, 128 MiB).
4. Download the run artifact **`twrp-cusco-RETLA-beta1`**:

       twrp-3.7.1_14-cusco-RETLA-W1UU36H.21-14-3-beta1.img
       twrp-3.7.1_14-cusco-RETLA-W1UU36H.21-14-3-beta1.img.sha256

   Verify the image against the `.sha256` file before flashing.

### Option 2: Local build (Linux)

Needs a large checkout (tens of GB free) and the usual Android build deps
(`git-core gnupg flex bison build-essential zip curl zlib1g-dev libc6-dev
libncurses5 libx11-dev rsync tofrodos python3 ccache liblz4-tool zstd`).

    mkdir -p ~/android/twrp && cd ~/android/twrp
    repo init -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-14.1 --depth=1
    repo sync -j$(nproc --all) --force-sync
    git clone https://github.com/nu2mek/android_device_motorola_cusco-twrp.git -b twrp-14.1 device/motorola/cusco
    device/motorola/cusco/tools/apply-patches.sh
    repo sync external/guava || true
    export ALLOW_MISSING_DEPENDENCIES=true
    export GOMEMLIMIT="9GiB" GOGC=50
    source build/envsetup.sh
    lunch twrp_cusco-ap2a-eng
    mka recoveryimage -j$(nproc --all)
    device/motorola/cusco/tools/pack.sh twrp-cusco.img

`tools/apply-patches.sh` checks out each patched project at the pinned base in
`patches/BASES` and applies `patches/<project>/*.patch` in order. Do not edit
the synced tree directly; edit the patches here and re-run the script.

Optional: `CUSCO_NOCRYPTO=true` before `mka` builds without decryption support.

### Flashing your build

See "Install (only after a successful build)" above. Always keep a backup of
your stock `recovery.img`, confirm `fastboot getvar product` prints `cusco`,
and never relock the bootloader with custom partitions.
