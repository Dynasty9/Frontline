#!/usr/bin/env python3
"""Bakes the sea's wind waves: assets/water/sea_waves.png.

A patch of open sea, L metres square, simulated the way films do it
(Tessendorf, "Simulating Ocean Water"): a spectrum of waves running before
the wind, each wavelength at its own deep-water speed, summed with a Fourier
transform. The patch tiles, and every wave's frequency is rounded to a whole
number of turns in T seconds, so the animation loops. FRAMES moments of it are
stored, 8 x 8 on one sheet, each texel:

  R, G  the surface's slope downwind and across (x SLOPE)
  B     whitecaps: where the crests have bunched up enough to break (the
        Jacobian of the water's sideways movement), left to fade as foam
        does; the game shows more or less of it as the wind gets up
  A     the surface's height (x HEIGHT)

Only wavelengths between L / 16 and L / 2 are in it. Deep-water waves are all
alike but for their size: the same patch drawn S times smaller and played
sqrt(S) times faster is the sea's smaller waves, so the game lays it down at
several sizes (WaterView.SEA_CASCADES) and one bake carries every wavelength
from the ripples to the swell.

    python tools/vfx/bake_sea_waves.py [--out assets/water/sea_waves.png]

Needs NumPy and Pillow. The same seed gives the same file.
"""

import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image

N = 128  # texels a side
L = 40.0  # metres a side
T = 16.0  # seconds a loop
FRAMES = 64
G = 9.81
WIND = 9.0  # m/s, blowing toward +x
RMS_SLOPE = 0.16  # the patch's slopes, root mean square (the game scales them by the weather)
CHOP = 1.6  # how far the crests are drawn in on themselves
FOLD = 0.62  # a crest breaks where the water's bunched to less than this of its room...
FOLD_FULL = 0.22  # ...and is white all over by this
FOAM_FADE = 2.2  # seconds a whitecap's foam lasts
SLOPE = 0.75  # the slope stored as 1.0
HEIGHT = 0.6  # the height (m) stored as 1.0


def spectrum(rng: np.random.Generator):
	k1 = 2.0 * math.pi * np.fft.fftfreq(N, d=L / N)
	kx, kz = np.meshgrid(k1, k1, indexing="xy")
	k = np.hypot(kx, kz)
	k[0, 0] = 1.0
	# Phillips: the sea a steady wind raises, falling off as k^-4, nothing longer than the wind can build
	reach = WIND * WIND / G
	power = np.exp(-1.0 / (k * reach) ** 2) / k**4
	# running before the wind, the short waves spread wider about it than the long
	cos = kx / k
	spread = np.clip((k - 2.0 * math.pi / (L / 2)) / (2.0 * math.pi / (L / 16)), 0.0, 1.0)
	along = np.where(cos > 0.0, cos**4, 0.02 * cos**2)
	power *= along * (1.0 - 0.55 * spread) + 0.22 * spread * np.where(cos > -0.2, 1.0, 0.15)
	# only the band this patch carries, let in and out gently so no wavelength rings
	lo = 2.0 * math.pi / (L / 2.0)
	hi = 2.0 * math.pi / (L / 16.0)
	lk = np.log(k)
	band = np.clip((lk - math.log(lo * 0.8)) / math.log(1.25), 0.0, 1.0) * np.clip((math.log(hi * 1.25) - lk) / math.log(1.25), 0.0, 1.0)
	band = band * band * (3.0 - 2.0 * band)
	amp = np.sqrt(power) * band
	amp[0, 0] = 0.0
	h0 = amp * (rng.standard_normal((N, N)) + 1j * rng.standard_normal((N, N)))
	# each wave's frequency, a whole number of turns a loop
	turn = 2.0 * math.pi / T
	omega = np.maximum(np.round(np.sqrt(G * k) / turn), 1.0) * turn
	return kx, kz, k, h0, omega


def fields(kx, kz, k, h0, omega, t: float):
	h = h0 * np.exp(-1j * omega * t)
	f = lambda a: np.real(np.fft.ifft2(a))
	height = f(h)
	sx = f(1j * kx * h)
	sz = f(1j * kz * h)
	dxx = f(kx * kx / k * h)
	dzz = f(kz * kz / k * h)
	dxz = f(kx * kz / k * h)
	return height, sx, sz, dxx, dzz, dxz


def bake(seed: int):
	rng = np.random.default_rng(seed)
	kx, kz, k, h0, omega = spectrum(rng)
	_, sx, sz, *_ = fields(kx, kz, k, h0, omega, 0.0)
	h0 *= RMS_SLOPE / math.sqrt(float(np.mean(sx * sx + sz * sz)))
	foam = np.zeros((N, N))
	dt = T / FRAMES
	fade = math.exp(-dt / FOAM_FADE)
	frames = []
	covered = []
	# (twice round, so the foam left at the loop's end is there at its start)
	for lap in range(2):
		for i in range(FRAMES):
			height, sx, sz, dxx, dzz, dxz = fields(kx, kz, k, h0, omega, i * dt)
			jac = (1.0 - CHOP * dxx) * (1.0 - CHOP * dzz) - (CHOP * dxz) ** 2
			# the crests drawn in: steeper where the water has bunched, flatter in the troughs
			bunch = np.clip(1.0 - CHOP * (dxx + dzz), 0.45, 1.6)
			sx = sx / bunch
			sz = sz / bunch
			foam = np.maximum(foam * fade, np.clip((FOLD - jac) / (FOLD - FOLD_FULL), 0.0, 1.0))
			if lap == 1:
				covered.append(float(np.mean(foam > 0.5)))
				rgba = np.stack([sx / SLOPE * 0.5 + 0.5, sz / SLOPE * 0.5 + 0.5, foam, height / HEIGHT * 0.5 + 0.5], axis=-1)
				frames.append(np.clip(np.round(rgba * 255.0), 0, 255).astype(np.uint8))
	return frames, {"rms_height": float(np.sqrt(np.mean(height * height))), "max_height": float(np.max(np.abs(height))),
		"max_slope": float(max(np.max(np.abs(sx)), np.max(np.abs(sz)))), "whitecaps": float(np.mean(covered))}


def main() -> None:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("--out", default="assets/water/sea_waves.png")
	ap.add_argument("--seed", type=int, default=7)
	a = ap.parse_args()
	frames, stats = bake(a.seed)
	side = int(math.isqrt(FRAMES))
	sheet = np.zeros((side * N, side * N, 4), dtype=np.uint8)
	for i, fr in enumerate(frames):
		y, x = divmod(i, side)
		sheet[y * N:(y + 1) * N, x * N:(x + 1) * N] = fr
	out = Path(a.out)
	out.parent.mkdir(parents=True, exist_ok=True)
	Image.fromarray(sheet, "RGBA").save(out, optimize=True)
	print(f"{out}: {side}x{side} frames of {N} px, {out.stat().st_size / 1e6:.2f} MB")
	print("   " + ", ".join(f"{key} {value:.3f}" for key, value in stats.items()))


if __name__ == "__main__":
	main()
