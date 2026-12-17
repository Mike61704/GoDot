#!/usr/bin/env python3
"""pbr_gate.py -- Qwen4 texture gate with self-consistency voting.

A SINGLE Qwen4 score on the same render swings +-3 (measured 12-17: brick raw
7 vs tool 3, stone raw 4 vs tool 6, dirt flip-flopped in W0). So one call is
NOT an accept/reject decision. This gate samples the same rubric N times
(default 3) at temperature 0.2 against llama.cpp :8092 (model qwen4-35b-a3b,
the same judge vision_analyze uses) and takes the MEDIAN -- that collapses
most of the noise and is stable enough to bank a texture on.

Gate = median >= accept (6). Unparseable samples are retried once, then
dropped from the median (needs >= 2 parsed, else status ERR).

Usage:
  python tools/pbr_gate.py                      # all renders in artifacts/gate
  python tools/pbr_gate.py --blocks grass sand  # specific blocks
  python tools/pbr_gate.py --n 5                # more samples
  python tools/pbr_gate.py --resize-test NAME   # same image at 512 vs native

Writes artifacts/gate_results.json {block: {median, samples, status}} and
prints a scorecard. Sequential on purpose: :8092 is a single llama-swap slot;
parallel requests queue and time out.
"""
import argparse, base64, json, re, statistics, sys, time, urllib.request
from pathlib import Path
from PIL import Image

REPO  = Path("C:/Users/Mike6/source/voxelgodot")
GATE  = REPO / "artifacts" / "gate"
URL   = "http://127.0.0.1:8092/v1/chat/completions"
MODEL = "qwen4-35b-a3b"

# What the judge must SEE per block (kept short + material-specific; the
# rubric wording is what makes Qwen4 harsh enough to be a useful gate).
JUDGE = {
    "stone": "grey natural rock, mineral grain and cracks",
    "cobblestone": "rounded stones with dark mortar grooves",
    "grass": "distinct green grass blades, not a flat green wash",
    "dirt": "brown soil crumbs with fine grain",
    "sand": "fine sand with ripples",
    "sandstone": "tan rock with layered sedimentary strata",
    "gravel": "many small pebbles and stones",
    "log": "oak bark with deep vertical grooves",
    "planks": "wood planks with grain, seams and knots",
    "brick": "red clay bricks with grey mortar courses",
    "stone_bricks": "cut stone masonry blocks with mortar lines",
    "obsidian": "glossy near-black volcanic glass with dark reflections",
    "glass": "pale bluish translucent-looking window pane, mostly clear",
    "iron_block": "brushed silver-grey iron, subtle scratches",
    "gold_block": "polished warm gold, smooth reflective metal",
    "diamond_block": "pale cyan crystalline facets, bright highlights",
}

RUBRIC = ("STRICT texture gate, voxel game, grazing close, normal-mapped {b} "
          "block+ground. 0-10 photorealism: real {m}, believable bumpy relief/"
          "micro-shadows, not flat? Rubric: 0-2 flat; 3-5 mottling; 6-8 "
          "convincing; 9-10 photographic. Answer <=35 words: SCORE=X/10, one "
          "line detail/relief, one line lighting.")


def _key() -> str:
    return open(r"C:\AI\llama2070\api.key").read().strip()


def _ask(img64: str, block: str, key: str, timeout: int = 240):
    q = RUBRIC.format(b=block.upper(), m=JUDGE.get(block, "photoreal surface detail"))
    body = {"model": MODEL, "max_tokens": 160, "temperature": 0.2,
            "messages": [{"role": "user", "content": [
                {"type": "text", "text": q},
                {"type": "image_url", "image_url": {"url": "data:image/png;base64," + img64}}]}]}
    req = urllib.request.Request(URL, data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json",
                                          "Authorization": "Bearer " + key})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        d = json.loads(r.read().decode())
    txt = d["choices"][0]["message"]["content"]
    m = re.search(r"SCORE\s*=\s*(\d+)", txt)
    return (int(m.group(1)) if m else None), txt


def _img64(p: Path, resize: "int | None" = None) -> str:
    im = Image.open(p).convert("RGB")
    if resize:
        im = im.resize((resize, resize), Image.Resampling.LANCZOS)
    import io
    buf = io.BytesIO(); im.save(buf, "PNG")
    return base64.b64encode(buf.getvalue()).decode()


def gate(p: Path, block: str, n: int, key: str) -> dict:
    raw64 = _img64(p)
    samples = []
    for i in range(n):
        s = None
        for _try in (1, 2):
            try:
                s, txt = _ask(raw64, block, key)
                if s is not None:
                    break
            except Exception as e:
                print(f"  [{block}] sample {i} err {repr(e)[:80]}", flush=True)
                time.sleep(3)
        samples.append(s)
        time.sleep(0.5)
    parsed = [x for x in samples if x is not None]
    if len(parsed) < 2:
        return {"block": block, "status": "ERR", "samples": samples}
    med = int(statistics.median(parsed))
    return {"block": block, "status": "ok", "median": med,
            "accept": med >= 6, "samples": samples}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--blocks", nargs="*")
    ap.add_argument("--n", type=int, default=3)
    ap.add_argument("--resize-test", metavar="BLOCK")
    a = ap.parse_args()

    key = _key()
    # Pre-warm: the first call cold-loads the vision model (~90s+); do it once
    # against the tiny text-only so real samples run hot.
    try:
        _ask(_img64(GATE / (f"{a.resize_test or 'stone'}_pbr.png"))[:2000], "stone", key)
    except Exception:
        pass

    results = {}
    if a.resize_test:
        b, p = a.resize_test, GATE / f"{a.resize_test}_pbr.png"
        for sz in (None, 512):
            tag = "native" if sz is None else "512"
            vals = []
            for _ in range(3):
                try:
                    s, _ = _ask(_img64(p, sz), b, key)
                    vals.append(s)
                except Exception:
                    vals.append(None)
            print(f"RESIZE {b} {tag}: {vals}", flush=True)
            results[f"{b}:{tag}"] = vals
        return 0

    blocks = a.blocks or sorted({p.stem.replace("_pbr", "") for p in GATE.glob("*_pbr.png")})
    for b in blocks:
        p = GATE / f"{b}_pbr.png"
        if not p.exists():
            print(f"{b:14s} NO RENDER"); continue
        r = gate(p, b, a.n, key)
        results[b] = r
        if r["status"] == "ok":
            print(f"{b:14s} median={r['median']}  samples={r['samples']}  "
                  f"{'ACCEPT' if r['accept'] else 'retry'}", flush=True)
        else:
            print(f"{b:14s} ERR samples={r['samples']}", flush=True)

    out = GATE.parent / "gate_results.json"
    prev = json.loads(out.read_text()) if out.exists() else {}
    prev.update(results)
    out.write_text(json.dumps(prev, indent=1))
    print("wrote", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
