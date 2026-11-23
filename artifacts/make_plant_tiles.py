# M11 Meadow tile author — project-original CC0 pixel art. Method: paint 8px
# left-halves as (x, char) strokes on a bg canvas; the CODE counts, asserts
# enforce len/symmetry/palette; mirror to 16. Same discipline as sapling
# r7/r8. Fully opaque tiles per house atlas law (texture_test alpha>0.999);
# plants sit on the sapling-family leafy backdrop. Heads are compact domes
# (max 8px wide), NOT the fat sapling canopy.
import zlib, struct, hashlib, os

BG   = (24, 84, 28, 255)
STEM = (56, 118, 42, 255)
LEAFG= (74, 148, 56, 255)
T_MID = (44, 132, 44, 255); T_HI = (82, 170, 66, 255); T_DK = (30, 100, 34, 255)
CY = (232, 196, 76, 255)

FLOWERS = {  # atlas-name: (petal_bright, petal_dark, center)
    "flower_red":    ((208, 64, 64, 255), (152, 34, 34, 255), CY),
    "flower_blue":   ((86, 122, 220, 255), (50, 74, 168, 255), CY),
    "flower_yellow": ((240, 206, 66, 255), (196, 152, 36, 255), (148, 104, 26, 255)),
    "flower_pink":   ((234, 130, 184, 255), (190, 82, 138, 255), CY),
    "flower_orange": ((238, 140, 48, 255), (190, 96, 24, 255), (120, 66, 20, 255)),
}

def canvas_rows():
    return [["b"] * 8 for _ in range(16)]

def paint(rows, y, xs, ch, soft=False):
    for x in xs:
        assert 0 <= x < 8, (y, xs)
        if rows[y][x] != "b":
            if soft:
                continue
            raise AssertionError("OVERLAP r%d x%d %s on %s" % (y, x, ch, rows[y][x]))
        rows[y][x] = ch

def flower_rows():
    # Lobed bloom (vision ruling 15:44: first cap read as a mushroom hat):
    # notched 4-lobed crown rows 0-3, pistil ringed by petals row 4, dark
    # under-rim rows 5-6, sepals row 7, stem+leaves 8-14. All centered on
    # the screen 7|8 axis (left-half cols 4..7). Every row EXACTLY 8.
    r = canvas_rows()
    paint(r, 0, [6, 7], "a")                                  # petal tips (outer pair)
    paint(r, 1, [5, 6], "a"); paint(r, 1, [7], "a")           # 5,6 inner + 7: notch at col4? lobe gap
    paint(r, 2, [4, 5], "a"); paint(r, 2, [6, 7], "a")        # lobes spread (gap shows crown edge)
    paint(r, 3, [4, 5, 6, 7], "a")                            # petal band solid
    paint(r, 4, [4, 5, 6], "a"); paint(r, 4, [7], "c")        # pistil ON-AXIS (col7|8), ringed
    paint(r, 5, [4, 5, 6, 7], "q")                            # dark under-rim
    paint(r, 6, [4, 5, 6, 7], "q")                            # rim thickness
    paint(r, 7, [5, 6], "g")                                  # sepals
    paint(r, 8, [6], "s")                                     # stem (mirror -> cols 7|8)
    paint(r, 9, [4], "g"); paint(r, 9, [6], "s")              # upper leaf pair
    paint(r, 10, [5], "g"); paint(r, 10, [6], "s")
    for y in (11, 12, 13, 14):
        paint(r, y, [6], "s")
    paint(r, 12, [5], "g")                                    # lower leaf
    return r

def tuft_rows():
    # Vision ruling 15:44 v1: blade-line fan with a base BAND read as a
    # planter box + floating tips. v2: four clean lines rooted at the SAME
    # base pixels (col 5-7, rows 11-13), no band, tips taper naturally.
    r = canvas_rows()
    for x, y in bresen(6, 13, 7, 2):  paint(r, y, [x], "h", soft=True)   # upright spine
    for x, y in bresen(6, 13, 4, 3):  paint(r, y, [x], "m", soft=True)   # mid-left blade
    for x, y in bresen(6, 13, 1, 5):  paint(r, y, [x], "d", soft=True)   # far-left sweep
    for x, y in bresen(7, 12, 5, 4):  paint(r, y, [x], "m", soft=True)   # inner crossing
    for x, y in bresen(6, 13, 2, 8):  paint(r, y, [x], "d", soft=True)   # low left
    return r

def bresen(x0, y0, x1, y1):
    # integer line -> list of (x, y) INCLUDING both endpoints
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy; pts = []
    x, y = x0, y0
    while True:
        pts.append((x, y))
        if (x, y) == (x1, y1):
            return pts
        e2 = 2 * err
        if e2 >= dy: err += dy; x += sx
        if e2 <= dx: err += dx; y += sy

def emit(name, left, colmap, outdir="assets/textures", transparent_bg=False):
    assert len(left) == 16
    art = []
    for y in range(16):
        assert len(left[y]) == 8, (name, y, "".join(left[y]))
        row = "".join(left[y]) + "".join(left[y])[::-1]
        assert row == row[::-1] and len(row) == 16
        for ch in row:
            assert ch in colmap, (name, y, ch)
        art.append(row)
    cm = dict(colmap)
    if transparent_bg:
        cm["b"] = (0, 0, 0, 0)   # M11b cutout: zero-RGB alpha-0 (no fringe bleed)
    raw = b""
    for row in art:
        raw += b"\x00" + b"".join(bytes(cm[ch]) for ch in row)
    def ck(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    png = (b"\x89PNG\r\n\x1a\n"
           + ck(b"IHDR", struct.pack(">IIBBBBB", 16, 16, 8, 6, 0, 0, 0))
           + ck(b"IDAT", zlib.compress(raw, 9)) + ck(b"IEND", b""))
    open(os.path.join(outdir, name + ".png"), "wb").write(png)
    print("%-16s sha=%s %s" % (name, hashlib.sha256(png).hexdigest()[:10], outdir))
    return art

LEAFROWS = ["hhhhhhhh", "hmhhhmhm", "mmhmmmdm", "mmhmdmmm", "hhhmhmhh",
	"hmhmhmdm", "mmmhmmmm", "mhhmdhmm", "hmdmmmhm", "mhmdmmhm",
	"hhmmhmhm", "mhmmdmmh", "mmhmmhmm", "hmmhhmdm", "hmhmmhmm",
	"mmdhhmhm"]  # ALL 16 rows painted: a leaf BLOCK face is a full-coverage
	# texture (unlike plant X-planes whose bottom rows are legitimately
	# empty); alpha holes come from the lace pattern, not from padding.
LEAFCM = {"h": (118, 178, 66, 255), "m": (94, 150, 54, 255), "d": (64, 110, 40, 255),
	"b": (0, 0, 0, 255)}  # RGBA per entry (house convention; emit's transparent
	# branch rewrites ONLY "b" to alpha-0 — 3-tuples would write 3-byte pixels
	# into a colour-type-6 IHDR = corrupt PNG (Godot err=43, 11-22 13:05))
BASE = {"b": BG, "s": STEM, "g": LEAFG}
TUFTC = {"b": BG, "h": T_HI, "m": T_MID, "d": T_DK}
arts = {}
arts["grass_tuft"] = emit("grass_tuft", tuft_rows(), TUFTC)
for name in FLOWERS:
    cm = dict(BASE)
    P, D, C = FLOWERS[name]
    cm.update({"a": P, "q": D, "c": C})
    arts[name] = emit(name, flower_rows(), cm)

order = ["grass_tuft"] + list(FLOWERS.keys())

def col_of(nm, ch):
    if ch == "b": return BG
    if nm == "grass_tuft": return TUFTC[ch]
    P, D, C = FLOWERS[nm]
    return {"s": STEM, "g": LEAFG, "a": P, "q": D, "c": C}[ch]

# M11b: transparent cutout twins for the RENDER path (X-plane quads use
# these via TexturesPlants; alpha-0 backdrop pixels vanish, no green
# banners). The opaque atlas tiles above stay as-is — atlas law is
# 100% opaque and texture_test enforces it on the atlas, not on these.
os.makedirs("assets/plants", exist_ok=True)
CUT = {}
arts["grass_tuft_cut"] = emit("grass_tuft", tuft_rows(), TUFTC,
                              outdir="assets/plants", transparent_bg=True)
CUT["leaf"] = emit("leaves", list(LEAFROWS), LEAFCM,
                   outdir="assets/plants", transparent_bg=True)  # M11c
for name in FLOWERS:
    cm = dict(BASE)
    P, D, C = FLOWERS[name]
    cm.update({"a": P, "q": D, "c": C})
    CUT[name] = emit(name, flower_rows(), cm,
                     outdir="assets/plants", transparent_bg=True)

S = 10; Wpx = len(order) * 16 * S
big = bytearray()
for y in range(16 * S):
    big += b"\x00"
    for nm in order:
        row = arts[nm][y // S]
        for x in range(16):
            if row[x] == "b":
                big += b"\x00\x00\x00\x00" * S   # M11b: sheet shows the CUTOUT
            else:
                big += bytes(col_of(nm, row[x])) * S
def ck2(tag, data):
    c = struct.pack(">I", len(data)) + tag + data
    return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
open("artifacts/meadow_sheet.png", "wb").write(
    b"\x89PNG\r\n\x1a\n" + ck2(b"IHDR", struct.pack(">IIBBBBB", Wpx, 16*S, 8, 6, 0, 0, 0))
    + ck2(b"IDAT", zlib.compress(bytes(big), 9)) + ck2(b"IEND", b""))
print("SHEET artifacts/meadow_sheet.png %dx%d" % (Wpx, 16 * S))
