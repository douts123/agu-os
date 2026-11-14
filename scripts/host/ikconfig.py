#!/usr/bin/env python3
"""Print the IKCONFIG embedded in a bzImage (xz/gzip/lzma/zstd-less payloads).
Used to double-check the *built* image, independent of the build tree."""
import sys, lzma, zlib

def payloads(d):
    for magic, fn in ((b'\xfd7zXZ\x00', lambda b: lzma.LZMADecompressor().decompress(b)),
                      (b'\x1f\x8b\x08', lambda b: zlib.decompressobj(31).decompress(b)),
                      (b'\x5d\x00\x00', lambda b: lzma.LZMADecompressor(format=lzma.FORMAT_ALONE).decompress(b))):
        i = d.find(magic)
        while i >= 0:
            try:
                out = fn(d[i:])
                if len(out) > 1_000_000:
                    yield out
            except Exception:
                pass
            i = d.find(magic, i + 1)

data = open(sys.argv[1], 'rb').read()
for v in payloads(data):
    i = v.find(b'IKCFG_ST')
    if i >= 0:
        sys.stdout.write(zlib.decompressobj(31).decompress(v[i + 8:]).decode())
        sys.exit(0)
sys.exit("no IKCONFIG found")
