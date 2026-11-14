#!/usr/bin/env python3
"""qmp-shot.py <monitor.sock> <out.png>: QEMU HMP 'screendump' -> PNG
(PPM converted with the standard library only)."""
import os, socket, sys, time, zlib, struct

sock_path, png = sys.argv[1], sys.argv[2]
ppm = png[:-4] + '.ppm'
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect(sock_path)
s.settimeout(2)
try:
    s.recv(65536)
except socket.timeout:
    pass
s.sendall(f'screendump {ppm}\n'.encode())
for _ in range(50):
    time.sleep(0.2)
    if os.path.exists(ppm) and os.path.getsize(ppm) > 100:
        time.sleep(0.5)
        break
s.close()

data = open(ppm, 'rb').read()
parts, pos = [], 0
while len(parts) < 4:                       # P6 W H MAX, '#' comments
    while data[pos:pos + 1].isspace():
        pos += 1
    if data[pos:pos + 1] == b'#':
        pos = data.index(b'\n', pos) + 1
        continue
    end = pos
    while not data[end:end + 1].isspace():
        end += 1
    parts.append(data[pos:end]); pos = end
pos += 1
w, h = int(parts[1]), int(parts[2])
raw = data[pos:pos + w * h * 3]
rows = b''.join(b'\0' + raw[y * w * 3:(y + 1) * w * 3] for y in range(h))

def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)

with open(png, 'wb') as f:
    f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b''))
os.remove(ppm)
print(f'{png}: {w}x{h}')
