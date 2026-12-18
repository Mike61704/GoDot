# v11c: flatten bevel light/dark edge bands of every atlas tile to deep-core
# averages, then bleed clean edges into the 8px gutter. Root cause of user's
# "stitched" lines & lit block edges: source tiles carry a baked bevel
# (dark one side, light other) that reads as seams when tiled.
from PIL import Image

PITCH, GUT, TILE, BAND = 272, 8, 256, 6


def avg4(samples):
    return tuple(sum(s[c] for s in samples) // len(samples) for c in range(4))


def fix(path):
    im = Image.open(path).convert("RGBA")
    px = im.load()
    for rx in range(im.width // PITCH):
        x0 = rx * PITCH + GUT
        for y in range(GUT, GUT + TILE):
            src_l = avg4([px[x0 + 20 + j, y] for j in range(6)])
            src_r = avg4([px[x0 + TILE - 26 + j, y] for j in range(6)])
            for b in range(BAND):
                px[x0 + b, y] = src_l
                px[x0 + TILE - 1 - b, y] = src_r
        for x in range(GUT, GUT + TILE):
            src_t = avg4([px[x, GUT + 20 + j] for j in range(6)])
            src_b = avg4([px[x, GUT + TILE - 26 + j] for j in range(6)])
            for b in range(BAND):
                px[x, GUT + b] = src_t
                px[x, GUT + TILE - 1 - b] = src_b
        for k in range(TILE):
            for j in range(GUT):
                px[x0 - 1 - j, GUT + k] = px[x0, GUT + k]
                px[x0 + TILE + j, GUT + k] = px[x0 + TILE - 1, GUT + k]
                px[x0 + k, GUT - 1 - j] = px[x0 + k, GUT]
                px[x0 + k, GUT + TILE + j] = px[x0 + k, GUT + TILE - 1]
    im.save(path)
    return path


if __name__ == "__main__":
    import statistics
    base = "assets/textures/atlas_pbr/"
    for n in ("atlas_albedo", "atlas_normal", "atlas_orm"):
        print("flattened", fix(base + n + ".png"))
    al = Image.open(base + "atlas_albedo.png").convert("L").load()
    for rx, name in ((2, "grass_top"), (3, "grass_side"), (1, "dirt")):
        x0 = rx * PITCH + GUT
        rws = range(GUT, GUT + TILE)
        eL = statistics.mean(al[x0 + k, y] for y in rws for k in (0, 1, 2))
        eR = statistics.mean(al[x0 + 253 + k, y] for y in rws for k in (0, 1, 2))
        core = statistics.mean(al[x0 + k, y] for y in rws for k in range(120, 136))
        print(name, "L", round(eL), "R", round(eR), "core", round(core))
