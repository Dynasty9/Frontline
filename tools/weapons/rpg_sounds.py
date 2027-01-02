"""A shoulder-fired rocket's sounds (assets/audio/sfx), put together from the game's own recordings and shaped noise.

The shot is the cannon's and the sniper rifle's reports with a thump under them, and the rocket tearing away out of the bang.
Its motor (a loop, carried by the rocket) is the jet engine's roar with the bottom taken out, hissing and spitting. Going past,
it is that motor heard from a few feet off its path: pitch and loudness worked out from how near it is, loudest 0.42 s in
(Projectile.PASS_PEAK).

    pip install numpy
    python tools/weapons/rpg_sounds.py
"""

from __future__ import annotations

import numpy as np
from shotgun_sounds import RATE, fade, lay, low, read, slowed, write

PASS_PEAK = 0.42
RNG = np.random.default_rng(11)


def loud(a: np.ndarray) -> np.ndarray:
    return a / np.sqrt(np.mean(a**2)) * 0.2


def motor(seconds: float) -> np.ndarray:
    n = int(seconds * RATE)
    roar = np.resize(read("jet_engine"), n)
    roar = roar - low(roar, 240)
    hiss = RNG.normal(size=n)
    hiss = low(hiss, 7500) - low(hiss, 1500)
    # (it burns unevenly: a flutter in the hiss, and grains going off in it)
    flutter = 1 + 0.5 * low(RNG.normal(size=n), 35) / np.std(low(RNG.normal(size=n), 35))
    spit = np.zeros(n)
    at = RNG.integers(0, n, int(seconds * 70))
    spit[at] = RNG.normal(size=len(at))
    ring = np.exp(-np.arange(200) / 30)
    spit = np.convolve(spit, ring * RNG.normal(size=200))[:n]
    return loud(roar) + loud(hiss * np.clip(flutter, 0.2, 2.2)) * 0.9 + loud(spit) * 0.5


def looped(a: np.ndarray, over: float) -> np.ndarray:
    """Its end run into its start, so it goes round without a seam."""
    n = int(over * RATE)
    k = np.linspace(0, 1, n)
    out = a[:-n].copy()
    out[:n] = out[:n] * np.sqrt(k) + a[-n:] * np.sqrt(1 - k)
    return out


def past(seconds: float, speed: float, miss: float) -> np.ndarray:
    """The motor going by `miss` m off at `speed` m/s (faster than it flies, and so a harder drop in pitch, as films have it)."""
    t = np.arange(int(seconds * RATE)) / RATE
    along = (t - PASS_PEAK) * speed
    far = np.hypot(along, miss)
    pitch = 343 / (343 + speed * along / far)
    src = motor(seconds * 2)
    a = np.interp(np.cumsum(pitch * 0.85), np.arange(len(src)), src)
    near = miss / far
    # (the air takes the top off it far away: it opens up as it comes and closes again behind)
    a = low(a, 1400) * np.sqrt(near) * 0.8 + a * near**1.2
    # the air it shoves aside, felt more than heard as it draws level
    shove = np.sin(2 * np.pi * 62 * (t - PASS_PEAK)) * np.exp(-(((t - PASS_PEAK - 0.02) / 0.07) ** 2))
    return a * np.minimum(t / 0.05, 1) + shove * 0.35


def main() -> None:
    t = np.arange(int(0.5 * RATE)) / RATE
    thump = np.sin(2 * np.pi * (44 * t + 75 * 0.035 * (1 - np.exp(-t / 0.035)))) * np.exp(-t / 0.11)
    going = motor(1.9)
    u = np.arange(len(going)) / RATE
    # tearing away: full behind the bang, then thinner and duller the further off it is
    going = (going * np.exp(-u / 0.2) + low(going, 1500) * np.exp(-u / 0.55)) * np.minimum(u / 0.03, 1)
    shot = lay(
        1.9,
        (fade(slowed(read("cannon"), 1.18), 0.1, 0.16), 0, 1.0),
        (fade(read("sniper"), 0.03, 0.06), 0, 0.8),
        (thump, 0, 0.9),
        (going, 0.035, 1.5),
    )
    write("rpg_fire", shot, 0.95)
    write("rpg_by", past(1.35, 95, 3.0), 0.95)
    write("rpg_burn", looped(motor(2.4), 0.3), 0.6, loop=True)


if __name__ == "__main__":
    main()
