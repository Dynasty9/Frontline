class_name SoldierTask
extends RefCounted
## What a soldier is busy with besides fighting, as `Soldier.task` holds it ("" when
## nothing). Compare against these, not a typed-out string: a misspelt constant
## fails to compile, a misspelt string just never matches. Folded in when the
## script that names it compiles: no run-time cost.

const AID := "aid"
const BOARD := "board"
const BREACH := "breach"
const BUILD := "build"
const CAPTOR := "captor"
const DEMOLISH := "demolish"
const DUGOUT := "dugout"
const ESCORT := "escort"
const FEED := "feed"
const GKICK := "gkick"
const GRENADE_PICKUP := "grenade_pickup"
const HEAL := "heal"
const LIMP := "limp"
const MAN := "man"
const MOURN := "mourn"
const PILOT := "pilot"
const RESCUE := "rescue"
const RESUPPLY := "resupply"
const RETREAT := "retreat"
const SMOTHER := "smother"
const STRETCHER := "stretcher"
const THROW := "throw"
const TUNNEL := "tunnel"
