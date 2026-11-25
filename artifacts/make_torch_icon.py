#!/usr/bin/env python3
"""M13l-G (t_897290ff): author assets/icons/torch.png — 16x16 RGBA,
TRANSPARENT background (item icons live OUTSIDE the atlas, so alpha is
allowed; this is the whole point of the migration). Deterministic:
stdlib zlib/struct PNG writer, no timestamps, fixed pixel table.

Art: brown stick (x7-8, rows 7-15) + warm flame blob (rows 2-6), the same
flame-brown family as the old atlas tile / held rig light color."""
import struct, zlib

W = H = 16
px = [[(0, 0, 0, 0) for _ in range(W)] for _ in range(H)]

def put(x, y, c):
    px[y][x] = c

# stick: two columns, darker left edge for a hint of roundness
for y in range(7, 16):
    put(7, y, (110, 72, 34, 255))
    put(8, y, (146, 98, 48, 255))
# charred top of the stick under the flame
put(7, 7, (70, 45, 25, 255)); put(8, 7, (82, 52, 28, 255))

# flame: hot core up top, cooling toward the stick
flame = {
    2: [(7, (255, 224, 110, 255)), (8, (255, 210, 90, 255))],
    3: [(6, (255, 190, 70, 255)), (7, (255, 235, 130, 255)),
        (8, (255, 220, 100, 255)), (9, (255, 180, 60, 255))],
    4: [(5, (245, 140, 45, 255)), (6, (255, 190, 70, 255)),
        (7, (255, 230, 120, 255)), (8, (255, 215, 95, 255)),
        (9, (255, 175, 60, 255)), (10, (240, 130, 40, 255))],
    5: [(6, (235, 115, 38, 255)), (7, (255, 175, 60, 255)),
        (8, (250, 155, 50, 255)), (9, (230, 110, 35, 255))],
    6: [(7, (215, 95, 32, 255)), (8, (225, 105, 35, 255))],
}
for y, cells in flame.items():
    for x, c in cells:
        put(x, y, c)

raw = b"".join(b"\x00" + b"".join(bytes(px[y][x]) for x in range(W)) for y in range(H))

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

png = (b"\x89PNG\r\n\x1a\n"
       + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
       + chunk(b"IDAT", zlib.compress(raw, 9))
       + chunk(b"IEND", b""))

out = "C:/Users/Mike6/source/wt-torch/assets/icons/torch.png"
with open(out, "wb") as f:
    f.write(png)
print("TORCH_ICON_OK bytes=%d" % len(png))
