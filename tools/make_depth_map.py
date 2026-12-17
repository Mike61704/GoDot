# Write a depth/height map for pixel-parallax from the dirt albedo's luminance.
# Godot reads the RED channel as height (higher = closer). Slightly blurred so the
# parallax raymarch is smooth (grit detail stays on the normal map, not jittering depth).
# Run with the hermes venv python (has PIL). Deterministic.
from PIL import Image, ImageFilter
import sys
src = r"C:/Users/Mike6/source/voxelgodot/assets/textures/pbr/dirt_albedo.png"
dst = r"C:/Users/Mike6/source/voxelgodot/assets/textures/pbr/dirt_depth.png"
radius = float(sys.argv[1]) if len(sys.argv) > 1 else 1.2
invert = len(sys.argv) > 2 and sys.argv[2] == "inv"
im = Image.open(src).convert("L")
lum = im.filter(ImageFilter.GaussianBlur(radius))
if invert:
    from PIL import ImageOps
    lum = ImageOps.invert(lum)
lum = lum.convert("RGB")  # R=G=B=height; Godot samples red
lum.save(dst)
print("DEPTH_MAP_OK", dst, lum.size, "radius=", radius, "invert=", invert)
