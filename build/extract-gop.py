#!/usr/bin/env python3
# Pull the GM2xx UEFI GOP option ROM out of NVIDIA's DisplayPort firmware updater.
#   ./extract-gop.py NVIDIA_DisplayPort_Firmware_Updater_1.0-x64.exe gop-gm2xx.efirom
# The exe carries three EFI option ROMs back to back (gp1xx, gm2xx, gmxxx).
# They are EFI-compressed, so they are told apart here by size, not by name.
import re, struct, sys

exe = open(sys.argv[1], 'rb').read()
SIZE_GM2XX = 0x11800

for m in re.finditer(rb'\x55\xaa..\xf1\x0e\x00\x00', exe, re.S):
    off = m.start()
    pcir = off + struct.unpack_from('<H', exe, off + 0x18)[0]
    if exe[pcir:pcir + 4] != b'PCIR':
        continue
    size = struct.unpack_from('<H', exe, pcir + 0x10)[0] * 512
    if size == SIZE_GM2XX:
        open(sys.argv[2], 'wb').write(exe[off:off + size])
        print('wrote %s (%d bytes, from offset %#x)' % (sys.argv[2], size, off))
        break
else:
    sys.exit('GM2xx image not found')
