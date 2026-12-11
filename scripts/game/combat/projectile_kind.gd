class_name ProjectileKind
extends RefCounted
## Every kind of projectile, as `Projectile.ptype` holds it: the text replays
## and network messages carry. Compare against these, not a typed-out string:
## a misspelt constant fails to compile, a misspelt string just never matches.
## Folded in when the script that names it compiles: no run-time cost.

const A10 := "a10"
const AC105 := "ac105"
const AC130 := "ac130"
const AC25 := "ac25"
const AC40 := "ac40"
const ARTY := "arty"
const ATGM := "atgm"
const BOMB := "bomb"
const FRAG := "frag"
const GRAD := "grad"
const JET := "jet"
const MORTAR := "mortar"
const MORTAR_ILLUM := "mortar_illum"
const MORTAR_SMOKE := "mortar_smoke"
const NAVAL := "naval"  # a battleship's 16-inch shell (Warship)
const NUKE := "nuke"
const RECOILLESS := "recoilless"
const ROCKET := "rocket"
const SAM := "sam"
const SMOKE := "smoke"
const TORPEDO := "torpedo"  # runs just under the water at a ship (Warship, Projectile._torpedo)
