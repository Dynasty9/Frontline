# Sound effects

One mono 32 kHz file per sound, named as `Sfx._recipes` names it. They were generated for Frontline on
Higgsfield with its Mirelo SFX 2.0 text-to-sound model, then trimmed, levelled to the synthesised sound each one
replaced and, for the loops, joined so the end runs into the start. None is taken from a sound library.

The player's own rifle (`own_m4_*`, `own_ak_*`, `own_action`, `own_tail`, `brass`) is made the same way; its shots are
layered with the crack of `rifle` and a synthesised thump. `own_quiet_*` and `quiet` are `own_m4_*` and `rifle` again, cut short
with the top taken off, as a suppressor does. The pistol (`own_pistol_*`, `own_slide_*`) is the M4's shot quickened and the same metal
parts, and so are a grenade got ready and thrown (`own_frag_up`, `own_pin`, `own_spoon`, `own_throw`), a blow with a rifle butt and a hand slapped on a wall (`own_swing`, `own_butt`, `own_plant`; `tools/weapons/rifle_sounds.py`). The shotgun (`own_shotgun_*`, `shotgun`, `pump_*`, `shell_*`) is laid together from
these same files by `tools/weapons/shotgun_sounds.py`.

Godot compresses them on import (QOA). Loops (`drone`, `rotor`, `prop`, `jet_engine`, `falling_air`, `wind`, `rain`,
`fire`) have their loop set in the `.import` file. `whistle` and `arty_whistle` last exactly 1.4 s and 2 s and are
loudest just before their end, because they are started that long before the shell lands.

The map pings, the objective chimes, the medal and the ringing in the ears are exact notes and stay synthesised.
