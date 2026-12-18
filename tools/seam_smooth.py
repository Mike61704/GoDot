# De-stitch the PBR atlases: the source tiles were baked with 1 px bright/dark
# edge rings, which read as grout lines under the sun (Mike's "seams everywhere",
# 12-18). Mirror the inner pixel over each tile's border ring so faces continue
# across block boundaries. Albedo borders are only smoothed when they match the
# interior (protects intentional design like the grass-side fringe lip).
# Layout contract: 16 px tiles, 374 cols x 17 rows (see _uv_for_tile / gallery).
import sys
from PIL import Image

TS, COLS, ROWS = 16, 374, 17


def smooth(path: str, check_color: bool) -> str:
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    if (w // TS, h // TS) != (COLS, ROWS):
        return f"{path}: SKIP grid {w // TS}x{h // TS}"
    px = im.load()
    touched = 0
    for ty in range(ROWS):
        for tx in range(COLS):
            x0, y0 = tx * TS, ty * TS
            for k in range(TS):
                for (ex, ey, ix, iy) in (
                    (0, k, 1, k),          # left border <- inner col
                    (TS - 1, k, TS - 2, k),  # right
                    (k, 0, k, 1),          # top
                    (k, TS - 1, k, TS - 2),  # bottom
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
