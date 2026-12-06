"""Bakes the two noise volumes the volumetric clouds are carved from (VolumetricClouds).

    python tools/vfx/bake_sky_clouds.py

Writes assets/sky/cloud_shape.png (64 slices of 64 x 64, an 8 x 8 atlas) and
assets/sky/cloud_detail.png (32 slices of 32 x 32, 8 x 4), single-channel and
tiling in all three directions. The game stacks the slices back into 3D
textures at load (VolumetricClouds.noise). Fixed seeds: the same bytes every run.

After Schneider, "The Real-time Volumetric Cloudscapes of Horizon Zero Dawn"
(SIGGRAPH 2015): the shape is Perlin-Worley (billowy Perlin, its gaps opened up
by inverted Worley) eroded by three octaves of Worley, folded into one value
here rather than four channels; the detail is three octaves of Worley, which
the shader uses to wisp the edges.

Also assets/sky/cloud_dither.png, 64 x 64 of blue noise (Ulichney's
void-and-cluster, 1993): where along its first step each pixel's ray starts.
Its error has no rows, columns or clumps in it, so it reads as a fine even
grain and not as a pattern.
"""

import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def worley(n: int, cells: int, rng: np.random.Generator) -> np.ndarray:
	"""1 - the distance to the nearest of one random point a cell, tiling at n."""
	pts = rng.random((cells, cells, cells, 3))
	g = (np.arange(n) + 0.5) / n * cells
	x, y, z = np.meshgrid(g, g, g, indexing="ij")
	cx, cy, cz = np.floor(x).astype(int), np.floor(y).astype(int), np.floor(z).astype(int)
	best = np.full(x.shape, 9.0)
	for dx in (-1, 0, 1):
		for dy in (-1, 0, 1):
			for dz in (-1, 0, 1):
				ix, iy, iz = cx + dx, cy + dy, cz + dz
				p = pts[ix % cells, iy % cells, iz % cells]
				d = (ix + p[..., 0] - x) ** 2 + (iy + p[..., 1] - y) ** 2 + (iz + p[..., 2] - z) ** 2
				best = np.minimum(best, d)
	return 1.0 - np.clip(np.sqrt(best), 0.0, 1.0)


def worley_fbm(n: int, cells: int, rng: np.random.Generator) -> np.ndarray:
	return worley(n, cells, rng) * 0.625 + worley(n, cells * 2, rng) * 0.25 + worley(n, cells * 4, rng) * 0.125


def perlin(n: int, cells: int, rng: np.random.Generator) -> np.ndarray:
	"""Gradient noise tiling at n, about -1..1."""
	grads = rng.normal(size=(cells, cells, cells, 3))
	grads /= np.linalg.norm(grads, axis=-1, keepdims=True)
	# (shifted off the lattice, where gradient noise is always zero: aligned
	# octaves stamped a grid of dark dots)
	g = (np.arange(n) + 0.5) / n * cells
	shift = rng.random(3) * cells
	x, y, z = np.meshgrid(g + shift[0], g + shift[1], g + shift[2], indexing="ij")
	i0 = [np.floor(a).astype(int) for a in (x, y, z)]
	f = [a - np.floor(a) for a in (x, y, z)]
	fade = [t * t * t * (t * (t * 6 - 15) + 10) for t in f]
	out = np.zeros(x.shape)
	for dx in (0, 1):
		for dy in (0, 1):
			for dz in (0, 1):
				gv = grads[(i0[0] + dx) % cells, (i0[1] + dy) % cells, (i0[2] + dz) % cells]
				dot = gv[..., 0] * (f[0] - dx) + gv[..., 1] * (f[1] - dy) + gv[..., 2] * (f[2] - dz)
				w = (fade[0] if dx else 1 - fade[0]) * (fade[1] if dy else 1 - fade[1]) * (fade[2] if dz else 1 - fade[2])
				out += w * dot
	return out


def remap(v, lo, hi, nlo, nhi):
	return nlo + (v - lo) / (hi - lo) * (nhi - nlo)


def atlas(vol: np.ndarray, across: int) -> Image.Image:
	n = vol.shape[0]
	down = n // across
	img = np.zeros((down * n, across * n), dtype=np.uint8)
	b = np.clip(np.round(vol * 255.0), 0, 255).astype(np.uint8)
	for s in range(n):
		r, c = divmod(s, across)
		# slice s is the volume at depth (z) s: rows are y, columns x
		img[r * n:(r + 1) * n, c * n:(c + 1) * n] = b[:, :, s].T
	return Image.fromarray(img, mode="L")


def blue_noise(n: int, rng: np.random.Generator) -> np.ndarray:
	"""Ranks 0..1 over an n x n tile, every threshold of them evenly spread."""
	f = np.fft.fftfreq(n)
	fx, fy = np.meshgrid(f, f, indexing="ij")
	kernel = np.exp(-2.0 * (np.pi * 1.9) ** 2 * (fx * fx + fy * fy))  # (a gaussian, sigma 1.9, in frequency)

	def energy(b: np.ndarray) -> np.ndarray:
		return np.real(np.fft.ifft2(np.fft.fft2(b) * kernel))

	ones = n * n // 10
	b = np.zeros(n * n)
	b[rng.choice(n * n, ones, replace=False)] = 1.0
	b = b.reshape(n, n)
	while True:  # even the start out: the tightest cluster's point to the largest void
		tight = np.argmax(np.where(b > 0, energy(b), -np.inf))
		b.flat[tight] = 0.0
		void = np.argmin(np.where(b > 0, np.inf, energy(b)))
		b.flat[void] = 1.0
		if void == tight:
			break
	rank = np.zeros(n * n)
	c = b.copy()
	for r in range(ones - 1, -1, -1):
		tight = np.argmax(np.where(c > 0, energy(c), -np.inf))
		c.flat[tight] = 0.0
		rank[tight] = r
	for r in range(ones, n * n):
		void = np.argmin(np.where(b > 0, np.inf, energy(b)))
		b.flat[void] = 1.0
		rank[void] = r
	return rank.reshape(n, n) / (n * n - 1)


def main() -> int:
	rng = np.random.default_rng(2015)
	n = 64
	pf = sum(perlin(n, 4 * 2 ** o, rng) * 0.5 ** o for o in range(3))
	pf = np.clip(pf * 0.5 + 0.5, 0.0, 1.0)
	w4 = worley_fbm(n, 4, rng)
	perlin_worley = remap(pf, 0.0, 1.0, w4, 1.0)
	low = w4 * 0.625 + worley_fbm(n, 8, rng) * 0.25 + worley_fbm(n, 16, rng) * 0.125
	shape = np.clip(remap(perlin_worley, low - 1.0, 1.0, 0.0, 1.0), 0.0, 1.0)
	# stretch to the full range: the shader's thresholds were tuned on it
	shape = (shape - shape.min()) / (shape.max() - shape.min())
	atlas(shape, 8).save(os.path.join(ROOT, "assets/sky/cloud_shape.png"), optimize=True)

	m = 32
	rng = np.random.default_rng(2016)
	detail = worley_fbm(m, 2, rng) * 0.625 + worley_fbm(m, 4, rng) * 0.25 + worley_fbm(m, 8, rng) * 0.125
	detail = (detail - detail.min()) / (detail.max() - detail.min())
	atlas(detail, 8).save(os.path.join(ROOT, "assets/sky/cloud_detail.png"), optimize=True)
	blue = blue_noise(64, np.random.default_rng(1993))
	Image.fromarray(np.round(blue * 255.0).astype(np.uint8), mode="L").save(os.path.join(ROOT, "assets/sky/cloud_dither.png"), optimize=True)
	print("cloud volumes baked: shape %d^3 (mean %.2f), detail %d^3 (mean %.2f)" % (n, shape.mean(), m, detail.mean()))
	return 0


if __name__ == "__main__":
	sys.exit(main())
