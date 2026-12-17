#!/usr/bin/env python3
"""Derive a tangent-space normal map from a height/albedo PNG using Sobel gradients.
Stdlib only (zlib+struct) -- same decoder style as png_stats.py, plus a minimal PNG writer.
  python3 tools/normal_from_height.py IN.png OUT.png [strength] [green_flip 0|1]
Bumps: light areas rise, dark areas sink. Green-channel sign is swappable because
Godot/Unity disagree with Blender on Y direction -- flip if relief looks inverted.
"""
import sys, zlib, struct
import numpy as np  # optional; falls back below

def _decode_png(path):
    d = open(path, "rb").read()
    assert d[:8] == b"\x89PNG\r\n\x1a\n"
    pos = 8; w = h = colt = bitd = 0; idat = b""
    while pos < len(d):
        ln = struct.unpack(">I", d[pos:pos+4])[0]; typ = d[pos+4:pos+8]
        data = d[pos+8:pos+8+ln]
        if typ == b"IHDR":
            w, h, bitd, colt = struct.unpack(">IIBB", data[:10])
        elif typ == b"IDAT":
            idat += data
        elif typ == b"IEND":
            break
        pos += 12 + ln
    assert bitd == 8, "only 8-bit supported"
    ch = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[colt]
    raw = zlib.decompress(idat)
    stride = w * ch
    out = bytearray(h * stride)
    prev = bytearray(stride)
    p = 0
    for y in range(h):
        f = raw[p]; p += 1
        line = bytearray(raw[p:p+stride]); p += stride
        if f == 1:
            for x in range(ch, stride): line[x] = (line[x] + line[x-ch]) & 255
        elif f == 2:
            for x in range(stride): line[x] = (line[x] + prev[x]) & 255
        elif f == 3:
            for x in range(stride):
                a = line[x-ch] if x >= ch else 0
                line[x] = (line[x] + ((a + prev[x]) >> 1)) & 255
        elif f == 4:
            for x in range(stride):
                a = line[x-ch] if x >= ch else 0
                b = prev[x]; c = prev[x-ch] if x >= ch else 0
                pp = a + b - c; pa, pb, pc = abs(pp-a), abs(pp-b), abs(pp-c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        out[y*stride:(y+1)*stride] = line
        prev = line
    return w, h, ch, bytes(out)

def _write_png(path, w, h, rgb):
    def chunk(typ, data):
        c = typ + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xffffffff)
    stride = w * 3
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw += rgb[y*stride:(y+1)*stride]
    idat = zlib.compress(bytes(raw), 9)
    with open(path, "wb") as fp:
        fp.write(b"\x89PNG\r\n\x1a\n")
        fp.write(chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)))
        fp.write(chunk(b"IDAT", idat))
        fp.write(chunk(b"IEND", b""))

def _lum_field(w, h, ch, px):
    lum = np.empty((h, w), dtype=np.float64)
    for y in range(h):
        base = y * w * ch
        for x in range(w):
            i = base + x * ch
            lum[y, x] = 0.299*px[i] + 0.587*px[i+1] + 0.114*px[i+2] if ch >= 3 else px[i]
    return lum

def main():
    inp, outp = sys.argv[1], sys.argv[2]
    strength = float(sys.argv[3]) if len(sys.argv) > 3 else 3.0
    gflip = 1 if (len(sys.argv) > 4 and sys.argv[4] == "1") else 0

    w, h, ch, px = _decode_png(inp)
    L = _lum_field(w, h, ch, px) / 255.0
    Lp = np.pad(L, 1, mode="edge")
    kx = np.array([[-1, 0, 1], [-2, 0, 2], [-1, 0, 1]], float)
    ky = np.array([[-1,-2,-1], [0,0,0], [1,2,1]], float)
    gx = np.zeros_like(L); gy = np.zeros_like(L)
    for i in range(3):
        for j in range(3):
            gx += kx[i, j] * Lp[i:i+h, j:j+w]
            gy += ky[i, j] * Lp[i:i+h, j:j+w]
    # tangent normal: (-dx, -dy, 1), green flipped if requested
    dz = np.ones_like(gx)
    nx = -gx * strength
    ny = -(gy * strength) * (-1 if gflip else 1)
    inv = 1.0 / np.sqrt(nx*nx + ny*ny + dz*dz)
    nx *= inv; ny *= inv; dz *= inv
    rgb = bytearray(w * h * 3)
    for y in range(h):
        o = y * w * 3
        for x in range(w):
            k = o + x * 3
            rgb[k]   = int(max(0.0, min(255.0, (nx[y, x] * 0.5 + 0.5) * 255)))
            rgb[k+1] = int(max(0.0, min(255.0, (ny[y, x] * 0.5 + 0.5) * 255)))
            rgb[k+2] = int(max(0.0, min(255.0, (dz[y, x] * 0.5 + 0.5) * 255)))
    _write_png(outp, w, h, bytes(rgb))
    print(f"NORMAL_FROM_HEIGHT ok {inp} -> {outp}  {w}x{h} strength={strength} gflip={gflip}")

if __name__ == "__main__":
    main()
