class_name SquadDrill
extends RefCounted
## The battle drill a squad is in, as `Squad.drill` holds it ("" when none).
## Compare against these, not a typed-out string: a misspelt constant fails to
## compile, a misspelt string just never matches. Folded in when the script that
## names it compiles: no run-time cost.

const CONTACT := "contact"
const DISPLACE := "displace"
const DUGOUT := "dugout"
const NUKE := "nuke"
const ROUT := "rout"
const WITHDRAW := "withdraw"
