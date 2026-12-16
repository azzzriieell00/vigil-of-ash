#!/usr/bin/env python3
"""Generate original, tileable PBR texture sets for Vigil of Ash.

Every texture here is synthesized from seeded noise -- no third-party images.
Outputs albedo / normal (OpenGL, Y+) / roughness PNGs into assets/textures/<set>/.

Usage:  python3 tools/generate_textures.py [output_root]
"""
import os
import sys

import cv2
import numpy as np
from scipy.spatial import cKDTree

N = 512
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "textures")


def fnoise(rng, scale, n=N):
    """Tileable band-limited noise in [0,1] via FFT filtering (periodic by construction)."""
    white = rng.standard_normal((n, n))
    fx = np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(n)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    sigma = 1.0 / max(scale, 1e-3)
    filt = np.exp(-(f / sigma) ** 2)
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * filt))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def fbm(rng, base_scale, octaves=5):
    acc = np.zeros((N, N))
    amp, tot, s = 1.0, 0.0, base_scale
    for _ in range(octaves):
        acc += fnoise(rng, s) * amp
        tot += amp
        amp *= 0.5
        s *= 2.0
    return acc / tot


def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save_set(name, albedo, height, rough, nstrength=6.0):
    d = os.path.join(ROOT, name)
    os.makedirs(d, exist_ok=True)
    a = np.clip(albedo * 255, 0, 255).astype(np.uint8)
    cv2.imwrite(os.path.join(d, "albedo.png"), cv2.cvtColor(a, cv2.COLOR_RGB2BGR))
    cv2.imwrite(os.path.join(d, "normal.png"), cv2.cvtColor(normal_from_height(height, nstrength), cv2.COLOR_RGB2BGR))
    cv2.imwrite(os.path.join(d, "roughness.png"), np.clip(rough * 255, 0, 255).astype(np.uint8))
    print("wrote", name)


def tint(gray, rgb):
    return gray[..., None] * np.array(rgb)[None, None, :]


def bricks(rng, rows, min_w, max_w, mortar):
    """Ashlar layout: returns (block id map, distance-to-mortar map), tileable."""
    row_h = N // rows
    ids = np.zeros((N, N), np.int32)
    edge = np.zeros((N, N))
    uid = 0
    for r in range(rows):
        widths, total = [], 0
        while total < N:
            w = int(rng.integers(min_w, max_w))
            widths.append(w)
            total += w
        widths[-1] -= total - N  # close row exactly so it tiles
        if widths[-1] < min_w // 2 and len(widths) > 1:
            widths[-2] += widths.pop()
        x = int(rng.integers(0, N))
        y0 = r * row_h
        for w in widths:
            uid += 1
            for dx in range(w):
                xx = (x + dx) % N
                ids[y0:y0 + row_h, xx] = uid
                ex = min(dx, w - 1 - dx)
                col = np.minimum(np.arange(row_h), np.arange(row_h)[::-1])
                edge[y0:y0 + row_h, xx] = np.minimum(col, ex)
            x += w
    m = np.clip((edge - mortar) / 6.0, 0, 1)
    return ids, m


def stone_blocks(seed, name, rows, base_rgb, wmin, wmax):
    rng = np.random.default_rng(seed)
    ids, m = bricks(rng, rows, wmin, wmax, 2.0)
    per = rng.random(ids.max() + 1)
    block_tone = per[ids]
    grain = fbm(rng, 40, 5)
    big = fbm(rng, 6, 3)
    chips = (fnoise(rng, 30) > 0.72).astype(float) * (1 - m * 0.5)
    height = m * 0.8 + grain * 0.25 - chips * 0.25 + block_tone * 0.1
    g = 0.45 + 0.25 * grain + 0.18 * (block_tone - 0.5) + 0.12 * big
    g = g * (0.35 + 0.65 * m) - chips * 0.08
    grime = np.clip(1 - big * 1.4, 0, 1) * 0.25
    albedo = tint(np.clip(g - grime, 0, 1), base_rgb)
    rough = 0.78 + 0.18 * (1 - m) + 0.06 * grain
    save_set(name, albedo, height, rough, 7.0)


def cobbles(seed, name, count, base_rgb):
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2)) * N
    tiles = np.concatenate([pts + np.array([dx, dy]) * N for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    tree = cKDTree(tiles)
    yy, xx = np.mgrid[0:N, 0:N]
    q = np.stack([xx.ravel(), yy.ravel()], 1)
    d, idx = tree.query(q, k=2)
    f1, f2 = d[:, 0].reshape(N, N), d[:, 1].reshape(N, N)
    cell = (idx[:, 0] % count).reshape(N, N)
    edge = np.clip((f2 - f1) / 10.0, 0, 1)
    dome = np.sqrt(edge)
    tone = rng.random(count)[cell]
    grain = fbm(rng, 50, 4)
    height = dome * 0.9 + grain * 0.15
    g = (0.32 + 0.3 * tone + 0.2 * grain) * (0.25 + 0.75 * dome)
    albedo = tint(g, base_rgb)
    rough = 0.7 + 0.25 * (1 - dome) - 0.1 * tone * dome
    save_set(name, albedo, height, rough, 8.0)


def wood(seed, name, base_rgb):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N] / N
    warp = fbm(rng, 4, 3)
    rings = np.sin((xx * 18 + warp * 3.0) * 2 * np.pi) * 0.5 + 0.5
    fibre = fnoise(rng, 120)
    planks = (np.abs(((xx * 4) % 1) - 0.5) < 0.485).astype(float)
    g = (0.35 + 0.25 * rings + 0.15 * fibre) * (0.4 + 0.6 * planks)
    height = rings * 0.3 + fibre * 0.2 + planks * 0.5
    save_set(name, tint(g, base_rgb), height, 0.65 + 0.25 * fibre, 5.0)


def metal(seed, name, base_rgb):
    rng = np.random.default_rng(seed)
    raw = rng.random((N, N))
    brushed = sum(np.roll(raw, k, 1) for k in range(-15, 16)) / 31.0  # tileable horizontal blur
    brushed = (brushed - brushed.min()) / (brushed.max() - brushed.min())
    scratch = np.zeros((N, N), np.float32)
    for _ in range(260):
        x0, y0 = rng.integers(0, N, 2)
        ang = rng.uniform(0, np.pi)
        ln = rng.integers(10, 70)
        x1, y1 = int(x0 + np.cos(ang) * ln), int(y0 + np.sin(ang) * ln)
        cv2.line(scratch, (int(x0), int(y0)), (x1, y1), 1.0, 1, cv2.LINE_AA)
    scratch = np.maximum(scratch, np.roll(scratch, N // 2, (0, 1)))
    dirt = fbm(rng, 8, 4)
    g = 0.55 + 0.15 * brushed + 0.2 * scratch - 0.35 * np.clip(dirt - 0.45, 0, 1)
    rough = 0.32 + 0.12 * brushed - 0.15 * scratch + 0.45 * np.clip(dirt - 0.4, 0, 1)
    save_set(name, tint(np.clip(g, 0, 1), base_rgb), brushed * 0.1 - scratch * 0.25 + dirt * 0.1, rough, 3.0)


def cloth(seed, name, base_rgb):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    weave = (np.sin(xx * np.pi / 2) * np.sin(yy * np.pi / 2)) * 0.5 + 0.5
    wear = fbm(rng, 6, 4)
    g = (0.5 + 0.2 * weave) * (0.6 + 0.5 * wear)
    save_set(name, tint(np.clip(g, 0, 1), base_rgb), weave * 0.4 + wear * 0.2, 0.9 + 0.08 * weave, 4.0)


def ground(seed, name, base_rgb):
    rng = np.random.default_rng(seed)
    big = fbm(rng, 5, 4)
    fine = fbm(rng, 60, 4)
    pebbles = np.clip((fnoise(rng, 70) - 0.68) * 5, 0, 1)
    g = 0.3 + 0.25 * big + 0.15 * fine + 0.2 * pebbles
    save_set(name, tint(g, base_rgb), big * 0.3 + fine * 0.3 + pebbles * 0.5, 0.85 - 0.15 * pebbles, 6.0)


def bark(seed, name, base_rgb):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N] / N
    warp = fbm(rng, 6, 3)
    ridges = np.abs(np.sin((xx * 14 + warp * 1.5) * np.pi))
    g = 0.25 + 0.35 * ridges + 0.15 * fnoise(rng, 80)
    save_set(name, tint(g, base_rgb), ridges, 0.9 - 0.1 * ridges, 9.0)


if __name__ == "__main__":
    stone_blocks(11, "castle_wall", 8, (0.62, 0.6, 0.57), 70, 150)
    stone_blocks(12, "cathedral_stone", 6, (0.66, 0.63, 0.6), 90, 200)
    stone_blocks(13, "flagstone", 4, (0.5, 0.49, 0.47), 110, 200)
    cobbles(14, "cobblestone", 140, (0.55, 0.53, 0.5))
    wood(15, "old_wood", (0.42, 0.3, 0.2))
    metal(16, "steel", (0.78, 0.78, 0.8))
    metal(17, "blackened_bronze", (0.5, 0.38, 0.26))
    cloth(18, "cloth", (0.8, 0.78, 0.74))
    ground(19, "ash_ground", (0.42, 0.4, 0.38))
    bark(20, "bark", (0.35, 0.3, 0.26))
