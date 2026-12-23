"""Original periodic timber, roof and masonry materials. Run before bake_atlas.py."""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "assets/textures"
NAMES = ["log_wall", "hewn_oak", "timber_frame", "limewash", "thatch", "oak_shingles", "ashlar"]
rng = np.random.default_rng(321789)
y, x = np.indices((255, 255)) / 255


def noise(w, h):
    # Periodic bicubic lattice, including the samples outside the tile.
    lattice = rng.standard_normal((h, w)).astype("float32")
    src = Image.fromarray(np.tile(lattice, (3, 3)))
    return np.asarray(src.resize((765, 765), Image.Resampling.BICUBIC))[255:510, 255:510]


def paint(rgb, light):
    return np.array(rgb) * light[..., None]


def write(name, rgb, height, roughness):
    def slope(axis):
        return (np.roll(height, 1, axis) - np.roll(height, -1, axis)) * .5
    n = np.stack([slope(1), -slope(0), np.ones_like(height)], axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    for channel, pixels in [("albedo", rgb), ("normal", 127.5 * (n + 1)), ("rough", roughness)]:
        pixels = np.pad(pixels, [(0, 1), (0, 1)] + [(0, 0)] * (pixels.ndim - 2), mode="wrap")
        im = Image.fromarray(np.clip(pixels, 0, 255).astype("uint8")).convert("RGB")
        im.save(ROOT / "pbr" / f"{name}_{channel}.png")
        if channel == "albedo":
            im.resize((16, 16), Image.Resampling.LANCZOS).save(ROOT / "raw16" / f"{name}.png")


def joint(t):
    return np.abs((t + .5) % 1 - .5)


def bevel(distance, width):
    return np.clip(distance / width, 0, 1)


def generate():
    fine, cloud, warp = noise(165, 165), noise(6, 6), noise(4, 17)
    rings = np.sin(2*np.pi*(y*46 + warp*.53 + noise(3, 4)))
    grain = .08*noise(9, 142) + .035*fine + .042*rings + .075*noise(3, 21)
    plaster = 1 + .035*cloud + .022*noise(28, 28) + .034*fine
    oak = paint([135, 83, 46], 1 + grain)
    course = joint(3*y + .5 + .015*noise(5, 7))
    lip = bevel(course, .08)
    rounded = np.sin(np.pi*course)
    write("log_wall", oak * (.47 + .42*lip + .13*rounded)[..., None],
          4*lip + 6*rounded + grain*2, 188 + 40*grain)
    write("hewn_oak", paint([99, 59, 36], 1 + grain.T + .06*cloud), grain.T*3, 193 + grain.T*62)
    daub = paint([216, 195, 158], plaster)
    vertical = joint(x) < .07
    brace = joint(x - y) < .083
    mask = vertical | brace
    timber = paint([91, 51, 30], 1 + np.where(vertical, grain.T, noise(32, 32)*.064 + fine*.04))
    write("timber_frame", np.where(mask[..., None], timber, daub),
          mask*2.5 + np.where(mask, grain.T*2, plaster*3), np.where(mask, 184, 220) + fine*7)
    write("limewash", daub, 4*plaster + cloud*.4, 220 + fine*8)
    straw = noise(185, 5)*.14 + noise(63, 4)*.082 + fine*.038
    row = (y*3 + .048*noise(67, 4) + .4) % 1
    write("thatch", paint([186, 139, 66], 1 + straw - .28*np.exp(-row*10)),
          row*2 + straw*3, 217 + straw*34)
    course = (y*4 + .5) % 4
    u = x*5 + (np.floor(course) % 2)*.5
    v = course % 1
    gaps = bevel(joint(u), .055)*bevel(joint(v), .075)
    chip = np.sin(43*np.floor(u % 5) + 19*np.floor(course))
    write("oak_shingles", paint([118, 81, 56], (.6 + .39*gaps + .12*chip + grain.T) * (.8 + .24*v)),
          v*2 + 1.7*gaps + grain.T*2, 194 + grain.T*40)
    course = (y*4 + .5 + .012*noise(24, 28)) % 4
    u = x*2 + (np.floor(course) % 2)*.5 + .007*noise(19, 23)
    d = np.minimum(joint(u)*2, joint(course))
    cut = bevel(d-.016, .065)
    shade = .06*np.cos(54*np.floor(u % 2) + 7*np.floor(course))
    rock = .049*noise(46, 43) + .048*fine + .041*cloud
    write("ashlar", paint([158, 150, 133], .64 + .36*cut + rock + shade),
          2.6*cut + rock*3, 206 + rock*44)


if __name__ == "__main__":
    generate()
