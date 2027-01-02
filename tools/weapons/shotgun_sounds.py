"""The pump shotgun's sounds (assets/audio/sfx), put together from the game's own recordings: no new ones are fetched.

A shot is the AKM's report slowed to a 12 gauge's weight, with the sniper rifle's crack at its front and a low thump under it.
Its works are the click, the magazine and the missile rack's release again, cut up, slowed and laid over one another: the pump
is a scrape that ends in a clack one way and a harder, lower one the other.

    pip install numpy
    python tools/weapons/shotgun_sounds.py
"""

from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parents[2] / "assets" / "audio" / "sfx"
RATE = 32000


def read(name: str) -> np.ndarray:
    with wave.open(str(HERE / f"{name}.wav")) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768


def write(name: str, a: np.ndarray, peak: float, loop: bool = False) -> None:
    # (soft at the top, as a loud thing is in a microphone, and never a click where it's cut)
    a = np.tanh(a / np.abs(a).max() * 1.6)
    if not loop:
        a[-400:] *= np.linspace(1, 0, 400)
    a *= peak / np.abs(a).max()
    with wave.open(str(HERE / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((a * 32767).astype("<i2").tobytes())


def slowed(a: np.ndarray, by: float) -> np.ndarray:
    return np.interp(np.arange(0, len(a) - 1, by), np.arange(len(a)), a)


def low(a: np.ndarray, hz: float) -> np.ndarray:
    s = np.fft.rfft(a, len(a) * 2)
    f = np.fft.rfftfreq(len(a) * 2, 1 / RATE)
    return np.fft.irfft(s / (1 + (f / hz) ** 4), len(a) * 2)[: len(a)]


def fade(a: np.ndarray, after: float, over: float) -> np.ndarray:
    t = np.arange(len(a)) / RATE
    return a * np.exp(-np.maximum(t - after, 0) / over)


def lay(seconds: float, *parts: tuple[np.ndarray, float, float]) -> np.ndarray:
    """Each of `parts` is a sound, when it starts (s) and how loud it is."""
    out = np.zeros(int(seconds * RATE))
    for a, at, loud in parts:
        i = int(at * RATE)
        n = min(len(a), len(out) - i)
        out[i : i + n] += a[:n] * loud
    return out


def shot(take: int) -> np.ndarray:
    t = np.arange(int(0.4 * RATE)) / RATE
    # (falling as it goes, like the push of the gas it is)
    thump = np.sin(2 * np.pi * (48 * t + 60 * 0.03 * (1 - np.exp(-t / 0.03)))) * np.exp(-t / 0.085)
    pitch = (0.64, 0.6, 0.68)[take]
    return lay(
        0.85,
        (fade(slowed(read(f"own_ak_{take}"), pitch), 0.2, 0.14), 0, 1.0),
        (fade(read("sniper"), 0.03, 0.05), 0, 0.7),
        (fade(slowed(read("cannon"), 1.25 + 0.1 * take), 0.05, 0.12), 0, 0.5),
        (thump, 0, 0.9),
    )


def scrape(seconds: float, pitch: float) -> np.ndarray:
    """Steel run along steel: the rattle of the magazine's rounds and a hiss, swelling as it's hauled faster."""
    n = int(seconds * RATE)
    hiss = np.random.default_rng(7).normal(size=n)
    hiss = low(hiss, 5200 * pitch) - low(hiss, 1700 * pitch)
    swell = np.linspace(0, 1, n) ** 1.5
    return hiss / np.abs(hiss).max() * swell


def main() -> None:
    out, home = read("mag_out"), read("mag_in")
    rack, action, click = read("rack_release"), read("own_action"), read("click")
    for take in range(3):
        write(f"own_shotgun_{take}", shot(take), 0.95)
    write("shotgun", lay(1.4, (shot(1), 0, 1.0), (slowed(read("rifle"), 0.72), 0, 0.45), (fade(slowed(read("sniper"), 0.85), 0.5, 0.25), 0.02, 0.35)), 0.89)
    clack = home[int(0.33 * RATE) :]  # (the magazine striking its catch)
    # hauled back: the bars unlock, the bolt runs back and strikes its stop
    write("pump_back", lay(0.36, (slowed(click, 1.1), 0, 0.5), (scrape(0.13, 1.0), 0.01, 0.3), (slowed(rack, 0.95), 0.11, 0.8), (slowed(clack, 0.8), 0.125, 0.55)), 0.8)
    # and slammed home: two blows, the bolt on the shell and the lock behind it
    write("pump_home", lay(0.36, (slowed(clack, 0.62), 0, 1.0), (slowed(rack, 0.72), 0.004, 0.9), (slowed(action, 0.7), 0.03, 0.5), (low(read("land"), 500), 0, 0.35)), 0.9)
    # a shell past the gate and the stop snapping out behind it
    write("shell_in", lay(0.26, (scrape(0.07, 0.7), 0, 0.22), (slowed(out[int(0.05 * RATE) : int(0.11 * RATE)], 0.75), 0.05, 0.75), (slowed(click, 0.8), 0.052, 0.6)), 0.7)
    write("shell_drop", lay(0.22, (slowed(click, 0.62), 0, 0.8), (slowed(read("brass"), 0.55)[: int(0.1 * RATE)], 0.012, 0.35)), 0.55)


if __name__ == "__main__":
    main()
