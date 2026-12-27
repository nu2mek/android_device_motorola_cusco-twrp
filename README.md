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
- [x] FBE decryption with PIN
- [ ] MTP (ffs.mtp over configfs, 22B8:2E76; reads + ADB verified), fastbootd, backup/restore, ZIP install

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

## Credits

- TeamWin TWRP, Motorola-Parrot, Sebas-Git-Tail (cuscoi tree this is adapted from)
- Kernel/DTB/vendor blobs: Motorola stock firmware (owners retain rights)
- Source firmware: lolinet mirrors, XT2429-1 RETLA W1UU36H.21-14-3
