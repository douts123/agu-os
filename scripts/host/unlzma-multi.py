#!/usr/bin/env python3
"""Decompress a SliTaz rootfs.gz (one or more concatenated lzma/xz/gzip
streams) to stdout."""
import sys, lzma, zlib
data = open(sys.argv[1], 'rb').read()
out = sys.stdout.buffer
while data:
    if data[:2] == b'\x1f\x8b':
        d = zlib.decompressobj(31)
    else:
        d = lzma.LZMADecompressor(format=lzma.FORMAT_AUTO)
    out.write(d.decompress(data))
    data = d.unused_data.lstrip(b'\0')
