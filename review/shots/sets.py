#!/usr/bin/env python3
"""Prints every line-up as JSON for vehicle-shots.gd."""
import math, sys
YAW = 5.59
RIGHT = (0.770, 0.638)
FACE = 140.4
# name: (zoom, pitch, turn, gap, [kind:team])
SETS = {
    "pickup-front": (9, -30, 32, 0, ["technical:-1"]),
    "pickup-rear": (9, -30, 150, 0, ["technical:-1"]),
    "cars-street": (12, -26, 32, 4.4, ["hatchback:-1", "suv:-1", "offroad:-1"]),
    "cars-field": (12, -26, 32, 4.4, ["van_ambulance:-1", "mb4wd:-1", "offroad_hmg:-1"]),
    "trucks-front": (17, -22, 32, 5.4, ["supply_truck:0", "hemtt:0", "tempest:0", "zamak:1"]),
    "armoured-front": (18, -22, 32, 4.4, ["humvee:0", "jltv:0", "tigr:1", "hunter:0", "ifrit:1", "strider:0"]),
    "helis-front": (30, -20, 32, 13.0, ["heli:0", "gunship:0", "huron:0", "hummingbird:0"]),
    "ground-front": (13, -26, 32, 5.0, ["btr:1", "tractor:-1", "quadbike:0"]),
}
import json
shots = []
for name, (zoom, pitch, turn, gap, kinds) in SETS.items():
    models = []
    for i, k in enumerate(kinds):
        s = (i - (len(kinds) - 1) / 2) * gap
        kind, team = k.split(":")
        models.append([kind, 3, -20 + RIGHT[0] * s, -10 + RIGHT[1] * s, FACE + turn, int(team)])
    shots.append({"name": name, "zoom": zoom, "pitch": pitch, "models": models})
print(json.dumps(shots))
