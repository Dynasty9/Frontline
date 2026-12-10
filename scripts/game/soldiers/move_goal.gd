class_name MoveGoal
extends RefCounted
## Why a soldier is heading where he is, as `Soldier.goal_kind` holds it.
## Compare against these, not a typed-out string: a misspelt constant fails to
## compile, a misspelt string just never matches. Folded in when the script that
## names it compiles: no run-time cost.

const COVER := "cover"
const CRAWL := "crawl"
const SLOT := "slot"
