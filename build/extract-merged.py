#!/usr/bin/env python3
# Find the merged ROM in the nvflash core dump made with capture.gdb.
#   ./extract-merged.py nvflash.core current.rom gop-gm2xx.efirom merged.rom
# current.rom is what the card holds (nvflash --save). The merged image is that
# ROM with the EFI block replaced, so look for the new GOP payload preceded by
# the unchanged legacy image.
import re, struct, sys

core = open(sys.argv[1], 'rb').read()
cur = open(sys.argv[2], 'rb').read()
gop = open(sys.argv[3], 'rb').read()

IFR = 0x800                                   # NVGI header in front of the PCI images
legacy_len = struct.unpack_from('<H', cur, IFR + struct.unpack_from('<H', cur, IFR + 0x18)[0] + 0x10)[0] * 512
legacy = cur[IFR:IFR + legacy_len]

for m in re.finditer(re.escape(gop[0x100:0x140]), core):
    start = m.start() - 0x100 - legacy_len
    if start >= 0 and core[start:start + legacy_len] == legacy:
        merged = cur[:IFR] + core[start:start + len(cur) - IFR]
        open(sys.argv[4], 'wb').write(merged)
        print('wrote %s (%d bytes)' % (sys.argv[4], len(merged)))
        break
else:
    sys.exit('merged image not found in core')
