# MSI GTX 970 Gaming 4G: no picture on DisplayPort until the OS loads

Black screen on DisplayPort during POST, BIOS setup and the boot loader. The picture
only shows up once the NVIDIA driver loads. HDMI/DVI are not affected.

The card ships with a UEFI GOP driver from June 2015 (version 0x2000B) that fails to
bring up newer DisplayPort monitors. NVIDIA fixed this in GOP 0x20011 (January 2017)
and shipped it in a Windows-only updater. This repo has the fixed image for one
specific MSI card and what is needed to flash it from Linux.

Tested on one card, a B760 board with CSM off, a 1440p 165 Hz DP monitor, Ubuntu,
NVIDIA driver 580. After flashing, the BIOS shows on DisplayPort.

## Is this your card

`nvflash --version` must show all of these:

    Sign-On Message : MSINV316MH.1K0   (or .1K1)
    Version         : 84.04.84.00.29
    Device ID       : 0x13C2
    Subsystem       : 1462-3161
    Board ID        : 0xE908
    UEFI Version    : 0x2000B

If anything differs, do not flash these images. MSI made several GTX 970 Gaming 4G
variants (NV316MH.186, different memory, subsystem 3160) and they are not interchangeable.

## Images

| file | what |
|---|---|
| `roms/NV316MH_1K0_stock.rom` | what my card came with |
| `roms/NV316MH_1K1_msi.rom` | MSI's later 1K1, from the MSI forum. Same GOP 0x2000B. Does not fix it. |
| `roms/NV316MH_1K1_gop20011.rom` | 1K1 with GOP 0x20011. This is the fix. |

Checksums are in `roms/SHA256SUMS`. The fixed image differs from MSI's 1K1 only in
the EFI block. The legacy image, NVIDIA's signed blocks and the certificate are untouched.

## Flashing

You need a second machine to SSH in from, because the local screen goes black while
the driver is unloaded.

1. Get nvflash for Linux (5.867) from TechPowerUp and put `x64/nvflash` next to `flash.sh`.
2. Secure Boot must not be enforcing, otherwise kernel lockdown blocks nvflash.
   `cat /sys/kernel/security/lockdown` has to show `[none]`.
3. Over SSH, inside `screen` or `tmux`:

       sudo ./flash.sh write roms/NV316MH_1K1_gop20011.rom

   nvflash shows the current and the new version and asks for `y`. Both sides must
   show the same version and IDs with no mismatch warning. If it warns, press `n`.
4. The script reads the chip back and compares it with the image. Reboot.

`flash.sh` saves the current firmware to `backup-<date>.rom` before writing. To go
back, flash that file or one of the images above the same way.

`sudo ./flash.sh read out.rom` only reads.

Do not cut power while it writes. A bad flash on a machine with no other display
output is recoverable only over SSH or with a SPI programmer.

## How the fixed image was made

`nvflash --updateuefi` is the command NVIDIA's updater runs internally. On this card,
nvflash 5.867 merges the new GOP, passes its certificate check, then aborts with

    ERROR: Inforom Image size is zero
    Error: Incompatible ROM and EFI image, or the EEPROM on this graphics card
           is too small to support this firmware update.

because the card has no InfoROM. So I let nvflash do the merge and took the result
out of its memory before that step:

    build/extract-gop.py NVIDIA_DisplayPort_Firmware_Updater_1.0-x64.exe gop-gm2xx.efirom
    sudo gdb -q -batch -x build/capture.gdb --args ./nvflash --updateuefi gop-gm2xx.efirom
    build/extract-merged.py nvflash.core current.rom gop-gm2xx.efirom merged.rom

The merged image is then flashed as a normal full image, which works. nvflash only
changes the IDs, class code, three length fields and the checksum byte in NVIDIA's
EFI ROM and pads it to the old block size. The compressed driver is not modified, so
its Microsoft signature stays valid.

## Things that cost me time

- After the `--updateuefi` failure nvflash "restores" by rewriting the whole chip from
  its own backup. It is not a dry run.
- udev reloads the nvidia driver a few seconds after `rmmod`. It has to be blocked
  (`install nvidia /bin/false` in `/run/modprobe.d`) for the duration.
- `/sys/bus/pci/devices/.../rom` gives an incomplete dump (no IFR header, no NVIDIA
  extension blocks). Use `nvflash --save` for backups.
- Killing nvflash mid-run leaves the ROM BAR pointing at the raw chip
  (`Invalid PCI ROM header signature: expecting 0xaa55, got 0x564e`). A clean nvflash
  run or a reboot fixes it.
- nvflash will not run without a terminal.

## Disclaimer

Firmware images belong to MSI and NVIDIA. No warranty. You can brick your card.
