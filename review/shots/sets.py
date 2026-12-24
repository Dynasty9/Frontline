#!/usr/bin/env python3
"""Prints one set's arguments: sets.py NAME. Names alone: sets.py"""
import math, sys
YAW = 5.59
RIGHT = (0.770, 0.638)
FACE = 140.4
# name: (zoom, pitch, turn, gap, [kind:team])
SETS = {
    "pickup-front": (9, -16, 32, 0, ["technical:-1"]),
    "pickup-rear": (9, -18, 150, 0, ["technical:-1"]),
    "cars-street": (12, -16, 32, 4.4, ["hatchback:-1", "suv:-1", "offroad:-1"]),
    "cars-field": (12, -16, 32, 4.4, ["van_ambulance:-1", "mb4wd:-1", "offroad_hmg:-1"]),
    "trucks-front": (17, -16, 32, 5.4, ["supply_truck:0", "hemtt:0", "tempest:0", "zamak:1"]),
    "armoured-front": (19, -16, 32, 4.4, ["humvee:0", "jltv:0", "tigr:1", "hunter:0", "ifrit:1", "strider:0"]),
    "helis-front": (30, -16, 32, 13.0, ["heli:0", "gunship:0", "huron:0", "hummingbird:0"]),
    "ground-front": (13, -16, 32, 5.0, ["btr:1", "tractor:-1", "quadbike:0"]),
}
if len(sys.argv) < 2:
    print("\n".join(SETS)); sys.exit()
zoom, pitch, turn, gap, kinds = SETS[sys.argv[1]]
out = []
for i, k in enumerate(kinds):
    s = (i - (len(kinds) - 1) / 2) * gap
    kind, team = k.split(":")
    out.append(f"{kind}:3:{-20 + RIGHT[0] * s:.2f}:{-10 + RIGHT[1] * s:.2f}:{FACE + turn:.1f}:{team}")
print(f"--showcase-models={','.join(out)} --zoom={zoom} --pitch={pitch} --cam-yaw={YAW} --focus=-20,-10")
