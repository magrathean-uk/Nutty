#!/usr/bin/env python3
"""less-mip.py IN.ktx OUT.ktx : leave out the largest level of an ASTC picture in a KTX 1 file.

For a picture that is never looked at so closely. The other levels stay as they are, bit for bit, so
nothing is compressed a second time. Everything that names a level of it in a shader moves by one.
"""
import struct
import sys

MAGIC = b"\xabKTX 11\xbb\r\n\x1a\n"

data = open(sys.argv[1], "rb").read()
assert data[:12] == MAGIC, "not a KTX 1 file"
head = list(struct.unpack("<13I", data[12:64]))
order, _, _, _, _, _, wide, high, deep, layers, faces, levels, extra = head
assert order == 0x04030201 and deep == 0 and layers == 0 and faces == 1 and levels > 1
at = 64 + extra
size = struct.unpack("<I", data[at:at + 4])[0]
at += 4 + (size + 3) // 4 * 4
head[6], head[7], head[11] = wide // 2, high // 2, levels - 1
with open(sys.argv[2], "wb") as out:
    out.write(MAGIC + struct.pack("<13I", *head) + data[64:64 + extra] + data[at:])
