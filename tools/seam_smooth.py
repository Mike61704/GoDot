# De-stitch the PBR atlases. NOTE 12-18: layout is 256 px TILES inside 272 px
# CELLS (8 px gutter), not the 16 px grid this tool originally assumed -- the
# grid check below makes it a safe no-op until re-calibrated. The real
# "stitched line" was BLACK GUTTER PIXELS being sampled by _uv_for_tile
# (fixed in playtest.gd 12-18), not tile bevels.
import sys
from PIL import Image

TS, COLS, ROWS = 272, 22, 1  # cell pitch; 5984/272=22 cells, 272/272=1 row


def smooth(path: str, check_color: bool) -> str:
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    if (w // TS, h // TS) != (COLS, ROWS):
        return f"{path}: SKIP grid {w // TS}x{h // TS}"
    px = im.load()
    touched = 0
    # 2 px deep: many source tiles carry bevel rings 2 px wide; 1 px was not
    # enough (Mike saw no difference at v8, 12-18)
    for ty in range(ROWS):
        for tx in range(COLS):
            x0, y0 = tx * TS, ty * TS
            for k in range(TS):
                for (ex, ey, ix, iy) in (
                    (0, k, 2, k),          # left border <- inner cols 2/1
                    (1, k, 2, k),
                    (TS - 1, k, TS - 3, k),  # right
                    (TS - 2, k, TS - 3, k),
                    (k, 0, k, 2),          # top
                    (k, 1, k, 2),
                    (k, TS - 1, k, TS - 3),  # bottom
                    (k, TS - 2, k, TS - 3),
                ):
                    X, Y = x0 + ex, y0 + ey
                    Ix, Iy = x0 + ix, y0 + iy
                    a, b = px[X, Y], px[Ix, Iy]
                    if check_color:
                        # protect deliberate edge art: only blend when the
                        # border is a near-match of the interior (a bevel)
                        dr, dg, db = abs(a[0] - b[0]), abs(a[1] - b[1]), abs(a[2] - b[2])
                        if dr + dg + db > 90:
                            continue
                    px[X, Y] = b
                    touched += 1
    im.save(path)
    return f"{path}: smoothed {touched} border px"


if __name__ == "__main__":
    base = "assets/textures/atlas_pbr/"
    print(smooth(base + "atlas_normal.png", False))
    print(smooth(base + "atlas_orm.png", False))
    print(smooth(base + "atlas_albedo.png", True))
    sys.exit(0)
