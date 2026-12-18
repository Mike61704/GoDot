#!/usr/bin/env python3
"""pbr_derive.py -- derivative textures that INHERIT their base (Mike 12-17).

Rule: any texture that will sit next to an accepted base block in-world must be
built ON that base, not from an independent SDXL roll (fresh rolls invent their
own stone/dirt matrix that clashes with the world's).

Two mechanisms:
  --ore NAME        img2img from assets/textures/pbr/stone_albedo.png through
                    ComfyUI JuggernautXL at denoise ~0.62: keeps the base
                    stone's actual structure/grain, prompt adds the mineral.
  --grass-side      deterministic composite, no GPU: base = our accepted dirt,
                    top band = our accepted grass, jagged feathered seam +
                    drips. Albedo colors are EXACT base colors, so it blends
                    with both neighbors by construction.
Both then rebuild normal (Sobel via normal_from_height.py) + rough + depth
(ores: parallax) and render the block_iso gate view, reusing pbr_gen helpers.

Run with the hermes venv python. ComfyUI must be up on :8188 for --ore.
"""
import argparse, json, subprocess, sys, time
import urllib.request
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import importlib.util
_spec = importlib.util.spec_from_file_location("pbr_gen", Path(__file__).resolve().parent / "pbr_gen.py")
assert _spec is not None and _spec.loader is not None
pbr = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(pbr)

REPO, PBR, GEN, HOST = pbr.REPO, pbr.PBR, pbr.GEN, pbr.HOST
WF_PATH = pbr.WF
DETAIL_SUFFIX = pbr.DETAIL_SUFFIX
PY = sys.executable


def _post(url, data, boundary=None, timeout=60):
    if boundary:
        body = data
        req = urllib.request.Request(url, data=body,
              headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    else:
        body = json.dumps(data).encode()
        req = urllib.request.Request(url, data=body, headers={"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())


def _upload(png: Path) -> str:
    """POST /upload/image multipart; return the name LoadImage expects."""
    boundary = "----pbrderive"
    fields = f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; " \
             f"filename=\"{png.name}\"\r\nContent-Type: image/png\r\n\r\n".encode() \
             + png.read_bytes() \
             + f"\r\n--{boundary}\r\nContent-Disposition: form-data; name=\"type\"\r\n\r\ninput\r\n" \
               f"--{boundary}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n" \
               f"--{boundary}--\r\n".encode()
    r = _post(f"{HOST}/upload/image", fields, boundary)
    name = r["name"]
    if r.get("subfolder"):
        name = r["subfolder"] + "/" + name
    return name


def img2img(base_png: Path, prompt: str, seed: int, denoise: float, steps: int = 24) -> Path:
    """JuggernautXL img2img: clone the txt2img graph, swap EmptyLatent for
    LoadImage+VAEEncode, lower denoise. Returns the generated PNG in GEN."""
    wf = json.loads(WF_PATH.read_text(encoding="utf-8"))
    upname = _upload(base_png)
    wf["8"] = {"class_type": "LoadImage", "inputs": {"image": upname}}
    wf["9"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["8", 0], "vae": ["1", 2]}}
    k = wf["5"]["inputs"]
    k["latent_image"] = ["9", 0]
    k["denoise"] = float(denoise)
    k["seed"] = int(seed)
    k["steps"] = int(steps)
    wf["2"]["inputs"]["text"] = prompt + DETAIL_SUFFIX
    pid = _post(f"{HOST}/prompt", {"prompt": wf, "client_id": "pbr-derive"})["prompt_id"]
    for _ in range(600):
        time.sleep(1.0)
        h = json.loads(urllib.request.urlopen(f"{HOST}/history/{pid}", timeout=30).read())
        if pid in h:
            ev = h[pid].get("status", {})
            if ev.get("status_str") == "error":
                raise RuntimeError(f"comfy error in {pid}")
            imgs = h[pid].get("outputs", {}).get("images") or []
            if not imgs:
                # THIS ComfyUI keys outputs by NODE id ({"7":{"images":[...]}}),
                # not the normalized top-level "images" -- pollers that assume
                # the standard shape never see success (measured 12-17: two
                # successful rolls timed out at 600s each).
                outs = h[pid].get("outputs", {})
                for node_out in outs.values():
                    if isinstance(node_out, dict) and node_out.get("images"):
                        imgs = node_out["images"]
                        break
            if imgs:
                im = imgs[0]
                q = f"?filename={im['filename']}&subfolder={im.get('subfolder','')}&type={im.get('type','output')}"
                blob = urllib.request.urlopen(f"{HOST}/view{q}", timeout=60).read()
                out = GEN / f"i2i_{Path(im['filename']).stem}_{seed}.png"
                out.write_bytes(blob)
                return out
    raise TimeoutError(f"comfy img2img {pid} never finished")


def _maps(blk: str, rough_mode: str, parallax: bool, metallic_for_render: float,
          nsrc_blur: float = 0.0, nstrength: float = 3.0):
    alb = PBR / f"{blk}_albedo.png"
    nsrc = alb
    if nsrc_blur > 0:
        # Composite/synthetic albedos carry hard 1px steps; Sobel on those makes
        # std-57 salt noise that renders as mud. Bake normals from a blurred
        # source (map-baker practice) so relief reads as bumps, not buzz.
        nsrc = GEN / f"{blk}_nsrc.png"
        Image.open(alb).filter(ImageFilter.GaussianBlur(nsrc_blur)).save(nsrc)
    subprocess.run([PY, str(pbr.NORMTOOL), str(nsrc), str(PBR / f"{blk}_normal.png"),
                    str(nstrength)], check=True, capture_output=True, timeout=180)
    pbr._rough(alb, PBR / f"{blk}_rough.png", rough_mode)
    if parallax:
        Image.open(alb).convert("L").filter(ImageFilter.GaussianBlur(6)).save(PBR / f"{blk}_depth.png")
    return pbr._render(blk, parallax, metallic_for_render)


def grass_side(seed: int = 770300) -> Path:
    """Composite: our dirt + our grass top band, jagged feathered seam + drips."""
    dirt = Image.open(PBR / "dirt_albedo.png").convert("RGB")
    grass = Image.open(PBR / "grass_albedo.png").convert("RGB")
    W = 1024
    rng = np.random.default_rng(seed)
    # Seam y(x): base 150px + smooth wobble 0-90 + occasional deep drips.
    x = np.arange(W)
    wob = 45 * (0.5 + 0.5 * np.sin(x * 0.011 + rng.uniform(0, 6)) * np.sin(x * 0.0031 + rng.uniform(0, 6)))
    # jitter smoothed at pebble scale (lateral sigma ~7px): the soil edge is
    # ragged at stone size, NOT per-pixel — per-pixel jitter = Sobel salt.
    n = np.convolve(rng.normal(0, 8, W), np.exp(-0.5 * (np.linspace(-2, 2, 29)) ** 2), "same")
    seam = 150 + wob + n
    drip = np.zeros(W, dtype=int)
    for _ in range(9):
        cx = int(rng.integers(0, W)); wdt = int(rng.integers(20, 60)); deep = int(rng.integers(50, 150))
        xs = (np.arange(cx - wdt, cx + wdt)) % W
        env = np.clip(1 - np.abs(np.arange(-wdt, wdt)) / max(wdt, 1), 0, 1) ** 1.8
        drip[xs] = np.maximum(drip[xs], (deep * env).astype(int))
    seam = (seam + drip).astype(np.float64)
    # LIGHT 1-D smoothing (sigma ~5px): removes stair-steps, KEEPS ragged edges.
    k = np.exp(-0.5 * (np.linspace(-2, 2, 25)) ** 2); k /= k.sum()
    seam = np.convolve(np.r_[seam[-12:], seam, seam[:12]], k, "same")[12:-12]
    seam_i = np.clip(seam.astype(int), 40, W - 90)

    ga = np.asarray(Image.open(PBR / "grass_albedo.png").convert("RGB")).astype(np.float64)
    oa = np.asarray(dirt).astype(np.float64)
    D = np.arange(W)[:, None] - seam[None, :]          # >0 = below seam (dirt side)
    m = np.clip((3 - D) / 6.0, 0, 1)                   # grass above, tight 6px feather
    blended = ga * m[..., None] + oa * (1 - m[..., None])
    # Strong root wash (the dirt's own contrast eats anything subtler than ~40%):
    root = np.clip(1 - np.clip(D, 0, None) / 42.0, 0, 1) * 0.42
    blended = blended * (1 - root[..., None]) + (ga * 0.8) * root[..., None]
    # Contact shadow: 30% darker for 12px under the edge.
    sh = 1 - 0.30 * np.clip(1 - np.clip(D, 0, None) / 12.0, 0, 1)
    blended *= sh[..., None]
    # Tapered curved blades hanging into the soil, colored from the grass EDGE
    # row (not the flat texture) so hues match the boundary exactly.
    for _n in range(150):
        sx = int(rng.integers(0, W))
        ln = int(rng.integers(8, 40))
        s0 = int(seam_i[sx])
        curve = rng.uniform(-0.05, 0.05)
        hue = rng.uniform(0.7, 1.05)
        src = ga[max(s0 - 6, 0), sx] * hue
        for t in range(ln):
            yy = min(s0 + t, W - 1)
            xx = (sx + int(round(curve * t * t / max(ln, 1)))) % W
            faded = src * (1 - 0.45 * t / ln)          # darker toward the tip
            blended[yy, xx] = faded
            if t < ln * 0.3:                            # wider at the root
                blended[yy, (xx + 1) % W] = faded * 0.9
    Image.fromarray(blended.astype(np.uint8), "RGB").save(PBR / "grass_side_albedo.png")
    return _maps("grass_side", "matte", False, 0.0, nsrc_blur=1.2, nstrength=2.6)


def grass_side_i2i(seed: int, denoise: float) -> Path:
    """img2img from OUR dirt: SDXL must model the grass fringe in perspective
    (aerial turf photos composited onto side-view dirt always read pasted --
    measured 12-17: composite gates 2-3/10 vs original SDXL roll 7/10). The
    dirt base keeps the world's soil matrix."""
    src = img2img(PBR / "dirt_albedo.png",
                  "photorealistic vertical wall of brown soil and small stones "
                  "with lush green grass growing along the top edge, blades and "
                  "roots hanging down into the soil, dark contact shadow under "
                  "the grass, lower three quarters bare dirt",
                  seed, denoise)
    pbr._to_albedo(src, PBR / "grass_side_albedo.png")
    return _maps("grass_side", "matte", False, 0.0)


def ore(blk: str, prompt: str, seed: int, denoise: float) -> Path:
    base = PBR / "stone_albedo.png"
    src = img2img(base, prompt, seed, denoise)
    pbr._to_albedo(src, PBR / f"{blk}_albedo.png")
    return _maps(blk, "matte", True, 0.0)


OrePROMPTS = {
    # Chunk shape/contrast language (12-17): at 0.62 with plain "chunks" the
    # dark/rust minerals hide inside the stone's own cracks (gates 3/10);
    # bright minerals (gold, diamond) survived. Larger angular bolder shapes.
    "ore_coal":    "photorealistic grey natural stone rock surface with LARGE angular matte-black coal boulders embedded, thick chunky clusters with sharp edges and subtle glossy highlights, high contrast against the grey stone, clearly raised above the surface",
    "ore_iron":    "photorealistic grey natural stone rock surface with LARGE clustered tan-orange iron ore boulders embedded, thick chunky rounded clusters with metallic rusty-brown faces and dark edges, high contrast against the grey stone, clearly raised above the surface",
    "ore_gold":    "photorealistic grey natural stone rock surface with scattered bright golden-yellow metal nuggets embedded in it",
    "ore_diamond": "photorealistic grey natural stone rock surface with LARGE faceted translucent pale-cyan diamond crystals embedded, sharp geometric gemstone facets, glassy brilliant reflections, glowing ice-blue, strong contrast against the grey stone",
}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--grass-side", action="store_true")
    ap.add_argument("--grass-side-i2i", action="store_true")
    ap.add_argument("--ore", choices=list(OrePROMPTS))
    ap.add_argument("--seed", type=int, default=770300)
    ap.add_argument("--denoise", type=float, default=0.62)
    a = ap.parse_args()
    if a.grass_side_i2i:
        out = grass_side_i2i(a.seed, a.denoise)
        print(json.dumps({"block": "grass_side", "mode": "i2i", "render": str(out)}))
    elif a.grass_side:
        out = grass_side(a.seed)
        print(json.dumps({"block": "grass_side", "render": str(out)}))
    elif a.ore:
        out = ore(a.ore, OrePROMPTS[a.ore], a.seed, a.denoise)
        print(json.dumps({"block": a.ore, "render": str(out)}))
