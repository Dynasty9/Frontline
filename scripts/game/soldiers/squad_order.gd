class_name SquadOrder
extends RefCounted
## The order a squad is carrying out, as `Squad.order` holds it: the text
## commands, replays and network messages carry. Compare against these, not a
## typed-out string: a misspelt constant fails to compile, a misspelt string just
## never matches. Folded in when the script that names it compiles: no run-time cost.

const ASSAULT := "assault"
const ATTACK := "attack"
const BUILD := "build"
const DEFEND := "defend"
const HOLD := "hold"
const MOVE := "move"
const TUNNEL := "tunnel"
const WITHDRAW := "withdraw"
