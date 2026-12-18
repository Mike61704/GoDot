#!/usr/bin/env python3
"""seam_weave.py -- make pbr/ block textures genuinely seamless (Mike+Codex spec 12-18).

Per tile:
  1. flat-field: subtract low-frequency baked lighting gradient (big Gaussian)
     while keeping high-frequency blade/grain detail (no flatten/smear/blur of
     borders; whole-field frequency split). grass_side removes HORIZONTAL
     gradients only (sigma_y small) so its intentional grass->dirt vertical
     banding survives.
  2. true wrap: 50% offset (roll), quadratic blend cross (band px) across the
     wrapped seams, roll back -> opposite edges now agree exactly enough that
     tiled copies show no square boundary.
  3. same transform applied to normal (RG tilt removed via same flat-field,
     B untouched then re-normalized) and rough maps so all maps tile together.

Usage: python seam_weave.py grass [grass_side ...] [--band 48] [--preview out.png]
Writes *_albedo.png/_normal.png/_rough.png (backup .preweave.png alongside).
"""
import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PBR = ROOT / "assets" / "textures" / "pbr"


def _fft_gauss_axis(a, sigma, axis):
    n = a.shape[axis]
    x = np.arange(n) - n // 2
    k = np.exp(-0.5 * (x / sigma) ** 2)
    k /= k.sum()
    kp = np.concatenate([k[n // 2:], k[:n // 2]])
    kk = np.fft.rfft(kp)
    if axis == 0:
        kk = kk.reshape((-1,) + (1,) * (a.ndim - 1))
    f = np.fft.rfft(a, axis=axis) * kk
    return np.real(np.fft.irfft(f, n=n, axis=axis))


def blur_x(a, sigma):
    """wrap-aware 1D Gaussian along x only (keeps vertical structure)."""
    return _fft_gauss_axis(a, sigma, 1)


def blur2d_wrap(a, sigma):
    """separable wrap-aware Gaussian (tile is genuinely periodic)."""
    return _fft_gauss_axis(_fft_gauss_axis(a, sigma, 1), sigma, 0)


def flat_field(a, sx, sy):
    """remove frequencies broader than sigma, keep global mean.
    sy >= sx*4 -> x-only (wrap-aware), preserving vertical bands."""
    bg = blur_x(a, sx) if sy >= sx * 4 else blur2d_wrap(a, sx)
    out = a - bg + bg.mean()
    return np.clip(out, 0, 255)


def roll_blend(a, band, ax_x=True, ax_y=True, seed=1218):
    """50%-offset stochastic-interleave weave: inside the blend band, take each
    pixel from the original or the half-offset copy with smoothstep
    probability (hard per-pixel choice, NOT an average) -> no contrast dip,
    no low-frequency ghost ramp; stats continuous across the seam. a: float HxW."""
    H, W = a.shape
    rng = np.random.default_rng(seed + (0 if ax_x else 1) + (0 if ax_y else 2))
    b = a.copy()
    if ax_x:
        shifted = np.roll(b, W // 2, axis=1)
        xs = np.arange(W)
        c, half = W // 2 - 0.5, band / 2.0
        t = np.clip((xs - (c - half)) / band, 0, 1)
        p = (t * t * (3 - 2 * t))[None, :]
        mask = rng.random((H, W)) < p
        b = np.where(mask, shifted, b)
    if ax_y:
        shifted = np.roll(b, H // 2, axis=0)
        ys = np.arange(H)
        c, half = H // 2 - 0.5, band / 2.0
        t = np.clip((ys - (c - half)) / band, 0, 1)
        p = (t * t * (3 - 2 * t))[:, None]
        mask = rng.random((H, W)) < p
        b = np.where(mask, shifted, b)
    return np.roll(np.roll(b, -(H // 2) if ax_y else 0, axis=0), -(W // 2) if ax_x else 0, axis=1)


def weave_rgb(a, band, sx, sy, ax_x, ax_y):
    out = np.empty_like(a)
    for ch in range(a.shape[2]):
        c = flat_field(a[:, :, ch], sx, sy)
        out[:, :, ch] = roll_blend(c, band, ax_x, ax_y)
    return out


def renormalize_normal(n):
    """n in [0,255] RGB; rebuild unit vectors from RG so shading stays legal."""
    rg = n[:, :, :2].astype(np.float64) / 255.0 * 2.0 - 1.0
    b = np.sqrt(np.clip(1.0 - rg[..., 0] ** 2 - rg[..., 1] ** 2, 1e-4, 1.0))
    rgb = np.stack([(rg[..., 0] + 1) / 2, (rg[..., 1] + 1) / 2, (b + 1) / 2], axis=2)
    return np.clip(rgb * 255.0, 0, 255)


def seam_score(img):
    """wrap-continuity: mean|col-1 - col0| & |row-1 - row0| vs mean interior
    neighbour diff. ratio ~1.0 = seamless, >>1 = visible edge."""
    g = img.astype(np.float64).mean(axis=2) if img.ndim == 3 else img.astype(np.float64)
    edge = (np.abs(g[:, -1] - g[:, 0]).mean() + np.abs(g[-1] - g[0]).mean()) / 2.0
    inner = (np.abs(np.diff(g, axis=1)).mean() + np.abs(np.diff(g, axis=0)).mean()) / 2.0
    return edge / max(inner, 1e-6)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("blocks", nargs="+")
    ap.add_argument("--band", type=int, default=48)
    ap.add_argument("--sigma", type=float, default=48.0)
    ap.add_argument("--preview", default="")
    args = ap.parse_args()
    report = {}
    for blk in args.blocks:
        side = blk == "grass_side"
        for kind in ("albedo", "normal", "rough"):
            p = PBR / f"{blk}_{kind}.png"
            src = np.asarray(Image.open(p).convert("RGB"), dtype=np.float64)
            before = seam_score(src)
            sx = args.sigma
            sy = 4.0 if side else args.sigma
            out = weave_rgb(src, args.band, sx, sy, ax_x=True, ax_y=not side)
            if kind == "normal":
                out = renormalize_normal(out)
            after = seam_score(out)
            p.with_suffix(".preweave.png").write_bytes(p.read_bytes()) if not p.with_suffix(".preweave.png").exists() else None
            Image.fromarray(np.uint8(out)).save(p)
            report[f"{blk}.{kind}"] = {"seam_ratio_before": round(before, 2), "after": round(after, 2)}
    if args.preview:
        a = np.asarray(Image.open(PBR / f"{args.blocks[0]}_albedo.png").convert("RGB"))
        tile4 = np.concatenate([np.concatenate([a] * 4, axis=1)] * 4, axis=0)
        Image.fromarray(tile4).save(args.preview)
    print(__import__("json").dumps(report, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
