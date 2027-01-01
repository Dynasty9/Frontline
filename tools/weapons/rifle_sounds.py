"""What's heard of a rifle worked in the player's own hands (assets/audio/sfx), cut from the game's own recordings: no new ones are fetched.

A magazine pulled out of its well or driven home, an empty one on the ground, the M4's bolt let go on a new round and the AKM's
hauled back and let fly; a pistol: its report and its slide; and a grenade got ready and thrown. Each is short and hard, and is heard at the very moment it happens (RifleReload).

    pip install numpy
    python tools/weapons/rifle_sounds.py
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shotgun_sounds import RATE, fade, lay, low, read, scrape, slowed, write


def main() -> None:
    out, home = read("mag_out"), read("mag_in")
    rack, action, click, land = read("rack_release"), read("own_action"), read("click"), read("land")
    clack = home[int(0.33 * RATE) :]  # (the magazine striking its catch)
    # the catch pressed, and the magazine sliding out past it
    write("own_mag_out", lay(0.26, (slowed(click, 1.2), 0, 0.7), (scrape(0.09, 1.2), 0.01, 0.22), (fade(slowed(out, 0.95), 0.12, 0.04), 0.02, 0.6)), 0.6)
    # driven home with the heel of his hand: the slap of his glove, and the catch snapping in behind it
    write("own_mag_in", lay(0.3, (low(land, 700), 0, 0.7), (slowed(clack, 0.9), 0, 1.0), (slowed(click, 0.75), 0.028, 0.6)), 0.8)
    # an empty box of thin steel on the ground, twice
    thud = fade(slowed(read("brass"), 0.42), 0.03, 0.05)
    write("own_mag_drop", lay(0.42, (low(land, 900), 0, 0.6), (thud, 0.004, 0.5), (slowed(clack, 1.3), 0.01, 0.25), (thud, 0.17, 0.22)), 0.45)
    # the M4's bolt let go: one blow, and the spring in the stock ringing after it
    write("own_bolt_drop", lay(0.3, (slowed(clack, 0.78), 0, 0.9), (slowed(rack, 1.0), 0.002, 0.9), (slowed(action, 0.9), 0.012, 0.45)), 0.85)
    # the AKM's handle hauled back to its stop, and let fly
    write("own_charge_back", lay(0.3, (scrape(0.1, 0.9), 0, 0.34), (slowed(rack, 0.88), 0.085, 0.75), (slowed(clack, 0.85), 0.095, 0.5)), 0.75)
    write("own_charge_home", lay(0.32, (slowed(clack, 0.68), 0, 1.0), (slowed(rack, 0.8), 0.003, 0.95), (slowed(action, 0.78), 0.02, 0.5)), 0.9)
    # a pistol's report: a crack with little under it, gone at once, and its slide clattering home
    t = np.arange(int(0.12 * RATE)) / RATE
    knock = np.sin(2 * np.pi * (95 * t + 90 * 0.012 * (1 - np.exp(-t / 0.012)))) * np.exp(-t / 0.03)
    for take in range(3):
        crack = fade(slowed(read(f"own_m4_{take}"), (1.12, 1.18, 1.06)[take]), 0.045, 0.05)
        parts = ((crack, 0, 1.0), (fade(slowed(read("sniper"), 1.3), 0.012, 0.025), 0, 0.55), (knock, 0, 0.55), (slowed(action, 1.35), 0.035, 0.16))
        write(f"own_pistol_{take}", lay(0.42, *parts), 0.92)
    # the slide drawn back with his hand over it, and let fly on a new round: lighter and higher than a rifle's bolt
    write("own_slide_back", lay(0.22, (scrape(0.07, 1.35), 0, 0.3), (slowed(rack, 1.25), 0.06, 0.6), (slowed(clack, 1.2), 0.066, 0.4)), 0.6)
    write("own_slide_home", lay(0.24, (slowed(clack, 1.02), 0, 0.95), (slowed(rack, 1.22), 0.003, 0.85), (slowed(action, 1.15), 0.014, 0.4)), 0.85)

    # a grenade: his glove at the pouch, the pin's wire dragged out of its hole with the ring ringing on it, the lever
    # struck off by its spring, and his sleeve as his arm comes over
    write("own_frag_up", lay(0.26, (rush(0.2, 300, 1800), 0, 0.5), (low(land, 500), 0.03, 0.35), (slowed(click, 0.7), 0.13, 0.12)), 0.35)
    ring = fade(slowed(read("brass"), 1.7), 0.05, 0.12)
    write("own_pin", lay(0.36, (scrape(0.05, 1.7), 0, 0.5), (slowed(click, 1.5), 0.045, 0.9), (ring, 0.05, 0.5), (ring, 0.13, 0.16)), 0.6)
    write("own_spoon", lay(0.4, (slowed(click, 1.05), 0, 0.8), (fade(slowed(read("brass"), 0.95), 0.08, 0.16), 0.004, 0.75), (slowed(clack, 1.6), 0.002, 0.35)), 0.65)
    write("own_throw", lay(0.36, (rush(0.3, 250, 1500), 0, 1.0), (rush(0.12, 900, 4200), 0.11, 0.3)), 0.5)

    # his rifle swung round butt first, quicker than an arm, its sling and swivels rattling; the butt landing on a man in his
    # kit: dull and heavy, no ring to it; and a glove slapped down on stone with his weight coming on after it
    write("own_swing", lay(0.34, (rush(0.24, 350, 2600), 0, 1.0), (slowed(click, 0.8), 0.03, 0.12), (slowed(click, 0.65), 0.21, 0.1)), 0.5)
    blow = np.sin(2 * np.pi * (62 * t + 70 * 0.016 * (1 - np.exp(-t / 0.016)))) * np.exp(-t / 0.035)
    write("own_butt", lay(0.34, (blow, 0, 1.0), (low(land, 1100), 0, 0.8), (slowed(clack, 0.7), 0, 0.3), (rush(0.16, 300, 2200), 0.01, 0.25)), 0.98)
    write("own_plant", lay(0.4, (rush(0.14, 300, 2400), 0, 0.35), (low(land, 2200), 0.11, 1.0), (scrape(0.12, 0.8), 0.16, 0.12)), 0.55)
    # his canopy filling: the silk running out of the pack, the crack as it snaps full, and it shivering after
    shiver = rush(0.5, 200, 1400) * (0.6 + 0.4 * np.sin(2 * np.pi * 17 * np.arange(int(0.5 * RATE)) / RATE))
    write("own_canopy", lay(1.0, (rush(0.3, 500, 4500), 0, 0.5), (low(slowed(read("land"), 0.55), 1600), 0.2, 1.0), (blow, 0.2, 0.7), (rush(0.12, 400, 5000), 0.19, 0.8), (shiver, 0.32, 0.35)), 0.85)
    # and his boots on the ground under it, one and then the other, all his kit coming down on his shoulders after them, a
    # buckle let go and the silk sighing down behind him
    write("own_touchdown", lay(1.3, (blow, 0, 0.9), (low(land, 1500), 0, 1.0), (low(slowed(land, 0.86), 1900), 0.075, 0.9), (slowed(clack, 0.75), 0.1, 0.22), (rush(0.2, 300, 2400), 0.08, 0.4),
        (slowed(click, 0.85), 0.34, 0.4), (slowed(clack, 1.5), 0.37, 0.16), (rush(0.75, 350, 3200), 0.45, 0.3)), 0.85)

    # crawling: one haul of his sleeves and his kit through the grass, a swivel knocking; and his hip and his boot sliding
    # over the ground, hard at first and slowing
    write("own_crawl", lay(0.6, (rush(0.5, 250, 3000), 0, 0.9), (low(land, 420), 0.02, 0.35), (rush(0.22, 900, 5200), 0.16, 0.3), (slowed(click, 0.7), 0.27, 0.07)), 0.3)
    slid = rush(0.95, 180, 3600) * (0.75 + 0.25 * np.random.default_rng(5).normal(size=int(0.95 * RATE)))
    write("own_ground", lay(1.0, (slid[int(0.2 * RATE) :], 0, 1.0), (scrape(0.5, 0.55), 0.03, 0.14), (slowed(clack, 0.9), 0.05, 0.1)), 0.5)


def rush(seconds: float, lowest: float, highest: float) -> np.ndarray:
    """Cloth and air: a soft rush of noise that swells and is gone."""
    n = int(seconds * RATE)
    hiss = np.random.default_rng(11).normal(size=n)
    hiss = low(hiss, highest) - low(hiss, lowest)
    return hiss / np.abs(hiss).max() * np.sin(np.pi * np.linspace(0, 1, n) ** 0.8) ** 2


if __name__ == "__main__":
    main()
