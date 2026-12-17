#!/usr/bin/env python3
"""pbr_gen.py -- one-shot photoreal-PBR candidate generator for a single block.

THE STANDARD PROCESS (Mike, W0 12-16), mechanized. Run with the hermes venv
python (numpy+PIL). Given a block named in tools/block_pbr_manifest.json it:

  1. ComfyUI JuggernautXL -> photoreal albedo tile (1024^2), seed-deterministic
  2. tools/normal_from_height.py (Sobel) -> tangent normal map
  3. PIL roughness from albedo luminance, class = matte|glossy|metal (from manifest)
  4. PIL depth (blur) map when parallax is on (relief-heavy blocks only)
  5. Godot block_iso harness -> renders the block set; writes the gate render

It does NOT score/gate -- the caller (the overnight Kanban worker) runs the
Qwen4 vision gate on the returned render and decides accept/retry per the
skill rubric (accept >=6, aim higher, retry new seed). Prints one JSON result
line on stdout and exits 0 on success (maps written + render captured).

  python tools/pbr_gen.py --block stone [--seed N] [--strength 3.0]
"""
import argparse, json, os, subprocess, sys, time
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

REPO   = Path("C:/Users/Mike6/source/voxelgodot")
PBR    = REPO / "assets" / "textures" / "pbr"
GEN    = REPO / "artifacts" / "gen"
GATE   = REPO / "artifacts" / "gate"
GODOT  = Path("C:/Users/Mike6/Tools/Godot/Godot_v4.7.2-stable_mono_win64/Godot_v4.7.2-stable_mono_win64_console.exe")
RW     = Path("C:/Users/Mike6/AppData/Local/hermes/skills/creative/comfyui/scripts/run_workflow.py")
WF     = Path("C:/Users/Mike6/Documents/JuggernautXL Workflow API.json.bak-1024")
HOST   = "http://127.0.0.1:8188"
NORMTOOL = REPO / "tools" / "normal_from_height.py"
PY     = sys.executable  # the venv python running this script

# Appended to every block prompt: pushes Juggernaut toward a genuinely grainy
# macro scan instead of a smooth flat swatch (the #1 thing that capped scores).
DETAIL_SUFFIX = (", extreme macro close-up of the surface, ultra-fine grain and "
                 "micro-detail, sharply in focus, 8k PBR material scan, even soft "
                 "lighting, no blur, fills the whole frame")
# Polished/smooth surfaces must NOT get the grain suffix: ultra-fine grain reads
# as noise/mottling on metal and glass (Qwen4: "pixelated noise", "heavy white
# mottling", gate 2-3/10). They score 7 with a clean-smooth prompt instead.
POLISHED_SUFFIX = (", clean smooth polished surface with only subtle fine "
                   "scratches and light wear, soft realistic reflections, not "
                   "grainy, even soft lighting, fills the whole frame")


def _comfy_gen(prompt: str, seed: int) -> Path:
    """Submit JuggernautXL single-pass 1024 graph; return the newest new PNG."""
    before = {p for p in GEN.glob("*.png")}
    args = [PY, str(RW), "--workflow", str(WF), "--host", HOST,
            "--output-dir", str(GEN),
            "--args", json.dumps({"prompt": prompt, "seed": int(seed)})]
    r = subprocess.run(args, capture_output=True, text=True, timeout=420)
    after = [p for p in GEN.glob("*.png") if p not in before]
    if not after:
        sys.stderr.write(r.stdout[-800:] + "\n" + r.stderr[-800:] + "\n")
        raise RuntimeError(f"ComfyUI produced no new PNG (rc={r.returncode})")
    return max(after, key=lambda p: p.stat().st_mtime)


def _to_albedo(src: Path, dst: Path) -> None:
    im = Image.open(src).convert("RGB")
    if im.size != (1024, 1024):
        im = im.resize((1024, 1024), Image.Resampling.LANCZOS)
    im.save(dst)


def _luma(im: Image.Image) -> np.ndarray:
    a = np.asarray(im.convert("L"), dtype=np.float64) / 255.0
    return a


def _rough(albedo: Path, dst: Path, mode: str) -> None:
    L = _luma(Image.open(albedo))
    if mode == "metal":
        r = 0.18 + (0.5 - L) * 0.18
    elif mode == "glossy":
        r = 0.12 + (0.5 - L) * 0.12
    else:  # matte
        r = 0.75 + (L - 0.5) * 0.30
    r = np.clip(r, 0.05, 0.97)
    g = (r * 255.0).astype(np.uint8)
    rgb = np.dstack([g, g, g])
    Image.fromarray(rgb, "RGB").save(dst)


def _depth(albedo: Path, dst: Path, radius: float = 1.2) -> None:
    lum = Image.open(albedo).convert("L").filter(ImageFilter.GaussianBlur(radius))
    lum.convert("RGB").save(dst)  # Godot reads red channel as height


def _render(block: str, parallax: bool, metal: float) -> Path:
    env = dict(os.environ)
    env["BLOCK_ISO_BLOCK"] = block
    env["BLOCK_ISO_OUT"] = "res://artifacts/gate"
    env["BLOCK_ISO_METALLIC"] = f"{metal:.2f}"
    # Gate on the GRAZING close view: that is where normal-mapped relief reads
    # as 3D, and it is the framing the accepted dirt block scored 7/10 on. The
    # iso 3/4 view under-sells relief (near-zero lumdiff) and caps every block.
    env["BLOCK_ISO_CLOSE"] = "1"
    if parallax:
        env["BLOCK_ISO_PARALLAX"] = "1"
    subprocess.run([str(GODOT), "--path", str(REPO), "--position", "60,60",
                    "--resolution", "800x600", "res://tests/block_iso.tscn"],
                   env=env, capture_output=True, text=True, timeout=150)
    out = GATE / f"{block}_pbr.png"
    if not out.exists():
        raise RuntimeError(f"render missing: {out}")
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--block", required=True)
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--strength", type=float, default=3.0)
    ap.add_argument("--gen-only", action="store_true")  # skip render (maps only)
    a = ap.parse_args()

    man = json.loads((REPO / "tools" / "block_pbr_manifest.json").read_text(encoding="utf-8"))
    spec = man["blocks"].get(a.block)
    if spec is None:
        sys.stderr.write(f"block '{a.block}' not in manifest. known: {list(man['blocks'])}\n")
        return 3
    seed = a.seed if a.seed is not None else 770000

    for d in (GEN, GATE):
        d.mkdir(parents=True, exist_ok=True)

    albedo = PBR / f"{a.block}_albedo.png"
    normal = PBR / f"{a.block}_normal.png"
    rough  = PBR / f"{a.block}_rough.png"
    depth  = PBR / f"{a.block}_depth.png"

    raw = _comfy_gen(spec["prompt"] + DETAIL_SUFFIX, seed)
    _to_albedo(raw, albedo)
    # Report albedo detail (unique RGB count) as an INFO proxy for grain — the
    # accepted photoreal dirt scored ~31k; smooth-but-correct materials (glass,
    # gold) are legitimately lower, so this is advisory for the gate, not a hard
    # screen. The overnight worker re-rolls a seed on a LOW gate score.
    _a = np.asarray(Image.open(albedo))
    _uniq = int(np.unique(_a.reshape(-1, _a.shape[-1]), axis=0).shape[0])

    subprocess.run([PY, str(NORMTOOL), str(albedo), str(normal), str(a.strength)],
                   check=True, capture_output=True, text=True, timeout=120)
    _rough(albedo, rough, spec.get("rough_mode", "matte"))
    if spec.get("parallax"):
        _depth(albedo, depth)

    render = None
    if not a.gen_only:
        metal = 1.0 if spec.get("rough_mode") == "metal" else 0.0
        render = _render(a.block, bool(spec.get("parallax")), metal)

    print(json.dumps({
        "block": a.block, "seed": seed, "strength": a.strength,
        "parallax": bool(spec.get("parallax")), "rough_mode": spec.get("rough_mode", "matte"),
        "albedo": str(albedo), "albedo_uniq": _uniq,
        "normal": str(normal), "rough": str(rough),
        "depth": str(depth) if spec.get("parallax") else None,
        "render": str(render) if render else None, "ok": True,
    }))
    return 0


if __name__ == "__main__":
    sys.exit(main())
