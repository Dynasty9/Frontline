extends UnitTest
## A commander's screen is read for his fellow commanders (where he looks,
## what he's lining up) only when one of them is there to see it: the host
## alone, or with only the enemy connected, sends nothing, and doesn't walk the
## camera's rays over the ground ten times a second for nobody. A friend or an
## observer joining is seen at once.


func test_only_a_friend_or_observer_is_sent_presence() -> void:
	var saved: Dictionary = Net.players.duplicate(true)
	Net.players = {1: {"team": 0}, 2: {"team": 1}, 3: {"team": 0}, 4: {"team": -1}}
	var world := World.new()
	var co := CoCommand.new()
	co.world = world
	world.local_peer = 1
	world.ready_peers = []
	check(not co._anyone_sees(1), "alone, nobody sees the host at work")
	world.ready_peers = [2]
	check(not co._anyone_sees(1), "nor does the enemy")
	world.ready_peers = [2, 3]
	check(co._anyone_sees(1), "a commander on his side does")
	world.ready_peers = [4]
	check(co._anyone_sees(1), "and so does an observer")
	world.ready_peers = [1]
	check(not co._anyone_sees(1), "he isn't sent his own")
	co.free()
	world.free()
	Net.players = saved
