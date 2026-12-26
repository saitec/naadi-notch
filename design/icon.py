"""Draws the app icon: a flat, softly glowing line mark on near-black.

    python design/icon.py out.png [size]      needs: pip install numpy scipy pillow

The mark is the diamond at the heart of a birth chart, one planet inside it, and an orbit
that passes in front and goes round the back. finish_icon.swift trims it to Apple's shape.
"""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

out, size = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1024
LINE, GAP, N = 0.062, 0.042, 6000                      # half a line's width; the space where one passes another

# One unit is half the tile; y runs up.
g = ((np.arange(size) + 0.5) / size * 2 - 1) * 1024 / 824
X, Y = np.meshgrid(g, -g); at = np.stack([X, Y], -1).reshape(-1, 2); pixel = 2 * 1024 / 824 / size
def away(points): return cKDTree(points).query(at)[0].reshape(X.shape)

def diamond(w, h, round):
    """A diamond whose corners are rounded and whose sides stay straight."""
    corner = np.array([(w, 0), (0, h), (-w, 0), (0, -h), (w, 0)]); t = np.linspace(0, 4, N, endpoint=False); k = t.astype(int)
    p = corner[k] + (corner[k + 1] - corner[k]) * (t - k)[:, None]
    bell = np.exp(-0.5 * (np.arange(-3 * round, 3 * round + 1) / round) ** 2); bell /= bell.sum()
    return np.stack([np.convolve(np.r_[c[-3 * round:], c, c[:3 * round]], bell, "valid") for c in p.T], 1)

chart, tilt, a = diamond(0.60, 0.80, 170), np.radians(17), np.linspace(0, 2 * np.pi, N, endpoint=False)
wide, tall = 0.80, 0.235
orbit = np.stack([wide * np.cos(a) * np.cos(tilt) - tall * np.sin(a) * np.sin(tilt), wide * np.cos(a) * np.sin(tilt) + tall * np.sin(a) * np.cos(tilt)], 1)
to_chart, to_front, to_back = away(chart), away(orbit[a >= np.pi]), away(orbit[a < np.pi])
angle = np.arctan2(chart[:, 1], chart[:, 0]); order = np.argsort(angle)
within = np.hypot(X, Y) < np.interp(np.arctan2(Y, X), angle[order], np.hypot(*chart[order].T), period=2 * np.pi)

# How deep each point lies inside the mark; below zero is outside it.
front = LINE - to_front
back = np.minimum(LINE - to_back, np.where(within, -1, to_chart - LINE - GAP))
frame = np.minimum(LINE - to_chart, to_front - LINE - GAP)
shape = np.maximum.reduce([front, back, frame, 0.125 - np.hypot(X, Y - 0.12)])
mark = np.clip(shape / pixel + 0.5, 0, 1)

lamp = np.exp(-(X / 0.62) ** 2) * np.exp(-np.maximum(1 - Y, 0) / 0.75)
light = np.array([5, 5, 16.0]) + lamp[..., None] * np.array([26, 24, 92.0])
halo = 0.50 * gaussian_filter(mark, 0.012 * size) + 0.34 * gaussian_filter(mark, 0.045 * size)
light = light + halo[..., None] * np.array([92, 84, 235.0])
edge = 0.55 * np.exp(-np.maximum(shape, 0) / 0.011)[..., None]
ink = np.array([184, 178, 255.0]) * (1 - edge) + np.array([226, 223, 255.0]) * edge
light = light * (1 - mark[..., None]) + ink * mark[..., None] + np.random.default_rng(1).normal(0, 1, (size, size, 1))
Image.fromarray(np.clip(light + 0.5, 0, 255).astype(np.uint8)).save(out)
