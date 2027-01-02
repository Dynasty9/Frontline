extends Node
## Key bindings: every action the keyboard (or an extra mouse button) does,
## grouped the way the Controls page shows them, each with up to two
## bindings. Saved to user://keybinds.cfg (only what differs from the
## defaults, so a new default reaches players who never changed that key).
##
## A binding is one int: a key's keycode with its modifier masks
## (KEY_MASK_CTRL and the like), or minus a mouse button with its masks.
## The game asks `action_for(event, ids)` which of a list of actions a key
## press means (the closest match: exact modifiers first, then the binding
## with the most of the held modifiers, so holding Shift while pressing R
## still retreats), and `held(id)` whether an action's key is down (camera
## movement).

signal changed

const PATH := "user://keybinds.cfg"
const NONE := 0

## Contexts: where an action is listened for. Two bindings clash when their
## contexts can be live at once: anything against "cam" or "ui" (always on in
## a battle), or two of the same. Placing a building takes its keys before the
## commands do, and an observer's keys only matter to an observer, so those
## don't clash with the commands.
const GLOBAL_CTX := ["cam", "ui"]
## Photo mode's keys are live only while it's on, when everything else is off
## but the interface's own keys (the photo mode key itself, the overlay, the
## console): they clash with those and with each other, and nothing else.
const PHOTO_CTX := "photo"
## The same for a vehicle's controls and the commander's own: live only
## while the player has his hands on them, when the commander's camera and
## orders are off. A vehicle's weapons and views ("pilot") are live with its
## driving keys or its flying keys (never both: she drives or she flies), and
## a man on foot has none of them.
const PILOT_CTX := "pilot"
const HANDS := {"pilot": ["pilot", "drive", "fly", "sea"], "drive": ["drive", "pilot", "sea"], "sea": ["pilot", "drive", "sea"], "fly": ["fly", "pilot"], "foot": ["foot"], "photo": ["photo"]}

## The categories in the order they're listed.
const CATEGORIES := ["Camera", "Saved views", "Orders", "Abilities & fire support", "Building", "Control groups",
	"Co-commanders", "On foot", "Driving", "Flying", "Vehicle weapons and view", "Sea Battles", "Interface", "Photo mode", "God mode", "Observer"]

## [id, label, category, context, default, default (second), what it does]
const ACTIONS := [
	["motion_freelook", "Free look (motion lab)", "Observer", "motion", KEY_ALT, NONE, ""],
	["motion_work", "Work (motion lab)", "Observer", "motion", KEY_F, NONE, ""],
	["motion_prone", "Prone (motion lab)", "Observer", "motion", KEY_Z, NONE, ""],
	["motion_grenade", "Throw grenade (motion lab)", "Observer", "motion", KEY_G, NONE, ""],
	["motion_impact", "Test impact (motion lab)", "Observer", "motion", KEY_H, NONE, ""],
	["motion_jump", "Jump (motion lab)", "Observer", "motion", KEY_SPACE, NONE, ""],
	["motion_crouch", "Crouch (motion lab)", "Observer", "motion", KEY_C, KEY_CTRL, ""],
	["motion_reload", "Reload (motion lab)", "Observer", "motion", KEY_R, NONE, ""],
	["motion_reset", "Reset (motion lab)", "Observer", "motion", KEY_HOME, NONE, ""],
	["cam_up", "Pan forward", "Camera", "cam", KEY_W, KEY_UP, "Hold to move the camera the way it faces."],
	["cam_down", "Pan back", "Camera", "cam", KEY_S, KEY_DOWN, ""],
	["cam_left", "Pan left", "Camera", "cam", KEY_A, KEY_LEFT, ""],
	["cam_right", "Pan right", "Camera", "cam", KEY_D, KEY_RIGHT, ""],
	["cam_fast", "Pan faster (hold)", "Camera", "cam", KEY_SHIFT, NONE, "Held with a pan key, the camera moves two and a half times as fast."],
	["cam_turn_left", "Turn left", "Camera", "cam", KEY_Q, NONE, ""],
	["cam_turn_right", "Turn right", "Camera", "cam", KEY_E, NONE, ""],
	["cam_tilt_up", "Tilt up", "Camera", "cam", KEY_PAGEUP, NONE, "Toward the horizon."],
	["cam_tilt_down", "Tilt down", "Camera", "cam", KEY_PAGEDOWN, NONE, "Toward a plan view."],
	["cam_zoom_in", "Zoom in", "Camera", "cam", KEY_EQUAL, KEY_KP_ADD, ""],
	["cam_zoom_out", "Zoom out", "Camera", "cam", KEY_MINUS, KEY_KP_SUBTRACT, ""],
	["cam_reset", "Square the view up", "Camera", "cam", KEY_BACKSPACE, NONE, "Turn back to the heading the battle started on, and the zoom's own tilt."],
	["cam_mount", "Cycle object cameras", "Camera", "cam", KEY_F10, NONE, "Select one object to cycle its camera positions. Pan or press Escape to return."],
	["cam_follow", "Follow the selection", "Camera", "cam", KEY_F | KEY_MASK_CTRL, NONE, "The camera keeps the selected units in view until you pan away."],
	["jump_alert", "Jump to the latest alert or ping", "Camera", "cam", KEY_SPACE, NONE, ""],
	["cycle_fob", "Cycle your bases", "Camera", "cam", KEY_HOME, NONE, ""],
	["view_go_1", "Go to saved view 1", "Saved views", "cam", KEY_F5, NONE, ""],
	["view_go_2", "Go to saved view 2", "Saved views", "cam", KEY_F6, NONE, ""],
	["view_go_3", "Go to saved view 3", "Saved views", "cam", KEY_F7, NONE, ""],
	["view_go_4", "Go to saved view 4", "Saved views", "cam", KEY_F8, NONE, ""],
	["view_save_1", "Save view 1", "Saved views", "cam", KEY_F5 | KEY_MASK_CTRL, NONE, ""],
	["view_save_2", "Save view 2", "Saved views", "cam", KEY_F6 | KEY_MASK_CTRL, NONE, ""],
	["view_save_3", "Save view 3", "Saved views", "cam", KEY_F7 | KEY_MASK_CTRL, NONE, ""],
	["view_save_4", "Save view 4", "Saved views", "cam", KEY_F8 | KEY_MASK_CTRL, NONE, ""],
	["attack_move", "Attack-move", "Orders", "cmd", KEY_X, NONE, "Then click where to push: they bound forward cover to cover and fight what they meet."],
	["defend", "Defend an area", "Orders", "cmd", KEY_B, NONE, "Then click (and drag to face): they spread into the best cover there and hold."],
	["retreat", "Retreat", "Orders", "cmd", KEY_R, NONE, "Back to the nearest FOB, keeping clear of known enemy fire."],
	["hold", "Hold position", "Orders", "cmd", KEY_H, NONE, ""],
	["delegate", "Delegate (command by intent)", "Orders", "cmd", KEY_I, NONE, "Opens the intents: hand the selection to your XO to hold a sector, take an objective, screen, wait in reserve or ambush."],
	["take_back", "Take back from the XO", "Orders", "cmd", KEY_I | KEY_MASK_SHIFT, NONE, "Delegated units come back under your command (any order of yours does too)."],
	["intent_hold", "Delegate: hold sector", "Orders", "cmd", NONE, NONE, "Then click the sector and drag toward the enemy."],
	["intent_take", "Delegate: take objective", "Orders", "cmd", NONE, NONE, "Then click the objective."],
	["intent_screen", "Delegate: screen", "Orders", "cmd", NONE, NONE, "Then click the line and drag toward the enemy."],
	["intent_reserve", "Delegate: reserve", "Orders", "cmd", NONE, NONE, "Then click where they wait."],
	["intent_ambush", "Delegate: ambush", "Orders", "cmd", NONE, NONE, "Then click the road and drag toward it from your side."],
	["stance", "Stance: auto, prone, crouch, stand", "Orders", "cmd", KEY_K, NONE, "Each press moves the selected men on to the next: their own judgement, lie down, keep low, stay up."],
	["fire_discipline", "Fire discipline: free, return, hold", "Orders", "cmd", KEY_J, NONE, "Each press moves the selection on to the next: fire at will, return fire only, hold fire (unless overrun)."],
	["target_priority", "Target priority: auto, armour, infantry", "Orders", "cmd", KEY_N, NONE, "Vehicles: what the crew shoots at first."],
	["dismount", "Dismount", "Orders", "cmd", KEY_U, NONE, "Everyone out of the selected vehicles (the command card can drop only some)."],
	["fast_rope", "Fast-rope from a helicopter", "Orders", "cmd", KEY_U | KEY_MASK_SHIFT, NONE, "Transport helicopters with men aboard: then click the spot. She hovers over it and they slide down ropes - no landing ground needed."],
	["pilot_enter", "Take a vehicle's controls", "Orders", "cmd", KEY_M, NONE, "Select one vehicle of yours: you drive, fly or steer it and lay its guns yourself until you hand it back."],
	["commander_drop", "Kit out your soldier and drop in", "Orders", "cmd", KEY_M | KEY_MASK_SHIFT, NONE, "Opens the barracks: pick what hangs on his rifle, his armour and his pouches, then walk him out of your Barracks or drop him by parachute where the cursor was. With him on the field already, the key puts you back in him."],
	["grenade", "Throw a grenade", "Abilities & fire support", "cmd", KEY_G, NONE, ""],
	["smoke", "Throw smoke", "Abilities & fire support", "cmd", KEY_T, NONE, "Vehicles on their own: fire the smoke dischargers."],
	["fire_mission", "Fire mission", "Abilities & fire support", "cmd", KEY_F, NONE, "Mortar teams and artillery: then click the target."],
	["demolish", "Blow a bridge", "Abilities & fire support", "cmd", KEY_V, NONE, "Engineers: then click a bridge. They lay charges under its middle and pull back before it goes."],
	["rig_bridge", "Rig a bridge to blow", "Abilities & fire support", "cmd", KEY_V | KEY_MASK_SHIFT, NONE, "Engineers: then click a bridge. They lay the charges and leave them ready: Blow bridge on it fires them in a moment."],
	["support", "Call fire support", "Abilities & fire support", "cmd", KEY_Z, NONE, "Arms the first air or artillery support that's ready."],
	["rotate_build", "Turn the building 90°", "Building", "place", KEY_R, NONE, "While placing. (Shift + wheel turns it 45°.)"],
	["group_1", "Select group 1", "Control groups", "cmd", KEY_1, NONE, "Press twice quickly to jump there."],
	["group_2", "Select group 2", "Control groups", "cmd", KEY_2, NONE, ""],
	["group_3", "Select group 3", "Control groups", "cmd", KEY_3, NONE, ""],
	["group_4", "Select group 4", "Control groups", "cmd", KEY_4, NONE, ""],
	["group_5", "Select group 5", "Control groups", "cmd", KEY_5, NONE, ""],
	["group_6", "Select group 6", "Control groups", "cmd", KEY_6, NONE, ""],
	["group_7", "Select group 7", "Control groups", "cmd", KEY_7, NONE, ""],
	["group_8", "Select group 8", "Control groups", "cmd", KEY_8, NONE, ""],
	["group_9", "Select group 9", "Control groups", "cmd", KEY_9, NONE, ""],
	["group_0", "Select group 0", "Control groups", "cmd", KEY_0, NONE, ""],
	["group_set_1", "Set group 1", "Control groups", "cmd", KEY_1 | KEY_MASK_CTRL, NONE, "Makes the selection group 1."],
	["group_set_2", "Set group 2", "Control groups", "cmd", KEY_2 | KEY_MASK_CTRL, NONE, ""],
	["group_set_3", "Set group 3", "Control groups", "cmd", KEY_3 | KEY_MASK_CTRL, NONE, ""],
	["group_set_4", "Set group 4", "Control groups", "cmd", KEY_4 | KEY_MASK_CTRL, NONE, ""],
	["group_set_5", "Set group 5", "Control groups", "cmd", KEY_5 | KEY_MASK_CTRL, NONE, ""],
	["group_set_6", "Set group 6", "Control groups", "cmd", KEY_6 | KEY_MASK_CTRL, NONE, ""],
	["group_set_7", "Set group 7", "Control groups", "cmd", KEY_7 | KEY_MASK_CTRL, NONE, ""],
	["group_set_8", "Set group 8", "Control groups", "cmd", KEY_8 | KEY_MASK_CTRL, NONE, ""],
	["group_set_9", "Set group 9", "Control groups", "cmd", KEY_9 | KEY_MASK_CTRL, NONE, ""],
	["group_set_0", "Set group 0", "Control groups", "cmd", KEY_0 | KEY_MASK_CTRL, NONE, ""],
	["ping", "Ping at the cursor (hold: wheel)", "Co-commanders", "cmd", NONE, NONE, "Tap: ping what's under the cursor. Hold: the ping wheel. (Alt + click does the same.)"],
	["coop_next", "Look at the next co-commander's view", "Co-commanders", "cmd", NONE, NONE, "Each press glides to the next commander on your side."],
	["drive_fwd", "Accelerate / engines ahead", "Driving", "drive", KEY_W, KEY_UP, "Cars, trucks, tanks and boats."],
	["drive_back", "Brake, then reverse / astern", "Driving", "drive", KEY_S, KEY_DOWN, ""],
	["drive_left", "Steer left / helm to port", "Driving", "drive", KEY_A, KEY_LEFT, "Tanks turn on the spot."],
	["drive_right", "Steer right / helm to starboard", "Driving", "drive", KEY_D, KEY_RIGHT, ""],
	["drive_brake", "Handbrake", "Driving", "drive", KEY_SPACE, NONE, ""],
	["fly_fwd", "Fly forward (nose down)", "Flying", "fly", KEY_W, KEY_UP, "Helicopters and drones. The nose follows where you look; these keys fly her relative to it."],
	["fly_back", "Slow down / fly back (nose up)", "Flying", "fly", KEY_S, KEY_DOWN, ""],
	["fly_left", "Slide left", "Flying", "fly", KEY_A, KEY_LEFT, ""],
	["fly_right", "Slide right", "Flying", "fly", KEY_D, KEY_RIGHT, ""],
	["fly_up", "Climb", "Flying", "fly", KEY_SPACE, KEY_SHIFT, "Let go and she holds her height."],
	["fly_down", "Descend", "Flying", "fly", KEY_CTRL, KEY_C, ""],
	["fly_turn_left", "Turn left", "Flying", "fly", KEY_Q, NONE, "Swings the view, and the nose with it, without the mouse."],
	["fly_turn_right", "Turn right", "Flying", "fly", KEY_E, NONE, ""],
	["fly_free_look", "Free look (hold)", "Flying", "fly", KEY_ALT, NONE, "Look round without the nose following; let go and it turns to where you look."],
	["fly_hover", "Hover hold on / off", "Flying", "fly", KEY_H, NONE, "On: let go of the keys and she comes to a stop and stays there."],
	["sea_first", "First shell", "Sea Battles", "sea", KEY_1, NONE, "Select main guns and the first available shell."],
	["sea_second", "Second shell", "Sea Battles", "sea", KEY_2, NONE, "Select the second shell, if carried."],
	["sea_tubes", "Torpedo tubes", "Sea Battles", "sea", KEY_3, NONE, "Toggle tubes and main guns."],
	["sea_spread", "Torpedo spread", "Sea Battles", "sea", KEY_4, NONE, "Select the tubes and switch between a narrow and wide spread."],
	["sea_fire", "Fire at current aim", "Sea Battles", "sea", KEY_Q, NONE, "Fire without moving the reticle. Hold to repeat. Shift fires one mount at a time."],
	["sea_center", "Center on target", "Sea Battles", "sea", KEY_X, NONE, "Restore the default lead and sight framing on this contact."],
	["sea_repair", "Repair party", "Sea Battles", "sea", KEY_H, NONE, "Restore recoverable hull damage."],
	["sea_auto", "Fire at will", "Sea Battles", "sea", KEY_B, NONE, "Let ready mounts of the selected battery fire automatically."],
	["sea_cycle", "Next ship", "Sea Battles", "sea", KEY_C, NONE, "Follow the next friendly ship. An observer can follow either fleet."],
	["pilot_fire", "Fire the main armament", "Vehicle weapons and view", "pilot", -MOUSE_BUTTON_LEFT, NONE, "The gun where there is one; otherwise the machine gun. Self-propelled guns fire where the sight is laid."],
	["pilot_fire2", "Fire the second weapon", "Vehicle weapons and view", "pilot", -MOUSE_BUTTON_RIGHT, NONE, "The coaxial machine gun; a gunship's rockets."],
	["pilot_missile", "Launch a missile", "Vehicle weapons and view", "pilot", KEY_R, -MOUSE_BUTTON_MIDDLE, "At the vehicle, aircraft or bunker nearest the sight."],
	["pilot_smoke", "Smoke dischargers", "Vehicle weapons and view", "pilot", KEY_G, NONE, ""],
	["pilot_mark", "Mark what the sight is on", "Vehicle weapons and view", "pilot", KEY_T, NONE, "As on foot: an enemy in the sight is enemy spotted, for your whole side; anything else, look here."],
	["pilot_view", "Next view", "Vehicle weapons and view", "pilot", KEY_V, NONE, "Outside, the driver's or pilot's seat, the gunner's sight, the commander's hatch."],
	["pilot_zoom", "Sight magnification", "Vehicle weapons and view", "pilot", KEY_Z, NONE, "The mouse wheel does the same."],
	["pilot_exit", "Get out / hand the vehicle back", "Vehicle weapons and view", "pilot", KEY_F, KEY_M, "Its crew take over again. (Escape does the same.) Your commander climbs out beside her."],
	["foot_fwd", "Move forward", "On foot", "foot", KEY_W, KEY_UP, "Your commander, once he's on the ground."],
	["foot_back", "Move back", "On foot", "foot", KEY_S, KEY_DOWN, ""],
	["foot_left", "Move left", "On foot", "foot", KEY_A, KEY_LEFT, ""],
	["foot_right", "Move right", "On foot", "foot", KEY_D, KEY_RIGHT, ""],
	["foot_sprint", "Sprint (hold)", "On foot", "foot", KEY_SHIFT, NONE, "Not while aiming. Under a canopy, nothing."],
	["foot_crouch", "Crouch (toggle)", "On foot", "foot", KEY_C, NONE, "In a sprint: down onto his hip into a slide."],
	["foot_crouch_hold", "Crouch (hold)", "On foot", "foot", KEY_CTRL, NONE, ""],
	["foot_prone", "Go prone (toggle)", "On foot", "foot", KEY_Z, NONE, "Flat on the ground: hardest to hit, slowest to move."],
	["foot_jump", "Jump / vault", "On foot", "foot", KEY_SPACE, NONE, "Over a low wall, a fence or a ditch in front of you."],
	["foot_fire", "Fire", "On foot", "foot", -MOUSE_BUTTON_LEFT, NONE, ""],
	["foot_aim", "Aim down the sights (hold)", "On foot", "foot", -MOUSE_BUTTON_RIGHT, NONE, "Steadier and more accurate, slower on your feet."],
	["foot_reload", "Reload", "On foot", "foot", KEY_R, NONE, ""],
	["foot_melee", "Melee (rifle butt)", "On foot", "foot", KEY_Q, NONE, "At an enemy within arm's reach in front of you."],
	["foot_grenade", "Throw a grenade", "On foot", "foot", KEY_G, NONE, "Where you're looking, as far as an arm can put it."],
	["foot_mark", "Mark what you're looking at", "On foot", "foot", -MOUSE_BUTTON_MIDDLE, KEY_T, "An enemy in your sights: enemy spotted, for your whole side (and the mark follows him while he's seen). Anything else: look here."],
	["foot_light", "Torch on or off", "On foot", "foot", KEY_L, NONE, "With a torch on the rifle (the barracks)."],
	["foot_use", "Get in a vehicle", "On foot", "foot", KEY_F, KEY_M, "Any vehicle of your side beside you: you take its controls."],
	["foot_view", "First / third person", "On foot", "foot", KEY_V, NONE, ""],
	["foot_supply", "Call up supply", "On foot", "foot", KEY_X, NONE, "In Trench Assault: what your side's supply buys. The number keys buy it; the key again puts it away."],
	["foot_map", "Back to the map", "On foot", "foot", KEY_B, NONE, "He holds where he stands, his own man, until you come back to him. (Escape does the same.)"],
	["tactical", "Tactical map", "Interface", "ui", KEY_TAB, NONE, ""],
	["orbat", "Order of battle", "Interface", "ui", KEY_O, NONE, ""],
	["doctrine", "Doctrine tree", "Interface", "ui", KEY_Y, NONE, "Research: what each step of the land, air, sea and infantry branches costs, needs and unlocks."],
	["log", "Message history", "Interface", "ui", KEY_L, NONE, ""],
	["chat", "Chat to everyone", "Interface", "ui", KEY_ENTER, KEY_KP_ENTER, ""],
	["chat_team", "Chat to your side", "Interface", "ui", KEY_ENTER | KEY_MASK_SHIFT, NONE, ""],
	["help", "Controls (help)", "Interface", "ui", KEY_F1, NONE, ""],
	["hide_hud", "Hide the interface", "Interface", "ui", KEY_F2, NONE, ""],
	["perf", "Performance overlay", "Interface", "ui", KEY_F3, NONE, "Off, FPS, compact, full breakdown."],
	["manual", "Field Manual", "Interface", "ui", KEY_F4, NONE, ""],
	["console", "Console", "Interface", "ui", KEY_QUOTELEFT, NONE, "Type commands: why the game is slow (why), what each setting costs (bench), frame graphs. help lists them."],
	["photo_mode", "Photo mode", "Interface", "ui", KEY_F9, NONE, "A solo battle or a replay holds still (in multiplayer the fighting goes on), the interface goes and the camera flies free to compose a picture."],
	["photo_capture", "Take the picture", "Photo mode", "photo", KEY_SPACE, NONE, "Saved as a PNG in the screenshots folder."],
	["photo_rise", "Fly up", "Photo mode", "photo", KEY_E, NONE, "The camera's pan keys fly the way the lens looks; hold a mouse button and drag to look round."],
	["photo_sink", "Fly down", "Photo mode", "photo", KEY_Q, NONE, ""],
	["photo_roll_left", "Roll left", "Photo mode", "photo", KEY_Z, NONE, ""],
	["photo_roll_right", "Roll right", "Photo mode", "photo", KEY_C, NONE, ""],
	["photo_level", "Level the horizon", "Photo mode", "photo", KEY_BACKSPACE, NONE, ""],
	["photo_slow", "Fly slower (hold)", "Photo mode", "photo", KEY_CTRL, NONE, "Held with a move key, for small steps. (The pan-faster key flies faster.)"],
	["god_turn", "Turn what's placed", "God mode", "god", KEY_R, NONE, "While god mode is on (the console's god command). Shift turns it the other way; Shift + wheel turns it too."],
	["god_side", "Switch side", "God mode", "god", KEY_T, NONE, "Lists the Coalition's units or the Rebels'."],
	["god_remove", "Remove the unit under the cursor", "God mode", "god", KEY_DELETE, NONE, "So does a right click."],
	["director", "Director camera", "Observer", "obs", KEY_C, NONE, "The camera follows the fighting by itself."],
	["pause", "Pause", "Observer", "obs", KEY_P, NONE, ""],
	["slower", "Slower", "Observer", "obs", KEY_BRACKETLEFT, NONE, ""],
	["faster", "Faster", "Observer", "obs", KEY_BRACKETRIGHT, NONE, ""],
	["view_side", "Whose eyes to watch through", "Observer", "obs", KEY_V, NONE, "Both sides, or one side's fog of war."],
]

## The mouse, for reference on the Controls page (not rebindable here).
const MOUSE := [
	["Select a squad / drag a box", "Left click / drag"],
	["Add to the selection", "Shift + click"],
	["Every unit of that type on screen", "Double-click"],
	["Command one soldier on his own", "Alt + click him"],
	["Move, attack, build, enter, board", "Right click"],
	["Run there / set their facing", "Shift + right click / right-drag"],
	["Attack-move there", "Ctrl + right click"],
	["Ping / ping wheel", "Alt + click / hold Alt + left button"],
	["Draw on the map for your side", "Alt + right-drag"],
	["Turn and tilt the camera", "Middle-drag"],
	["Grab the map", "Alt + middle-drag"],
	["Zoom toward the cursor", "Mouse wheel"],
	["Turn a building 45°", "Shift + mouse wheel"],
	["A straight trench line", "Hold Alt while dragging it"],
	["Menu / cancel", "Esc"],
]

const MODS := KEY_MASK_SHIFT | KEY_MASK_CTRL | KEY_MASK_ALT | KEY_MASK_META

var binds := {}  # id -> [code, code]
var capturing := false  # the Controls page is waiting for a key: the game leaves the keys alone
var console_open := false  # the keys are going into the console: the game leaves them alone too
var _info := {}  # id -> its row in ACTIONS


func _ready() -> void:
	for a: Variant in ACTIONS:
		_info[a[0]] = a
	reset_all(false)
	_load()
	# --bind=id:Key[,id:Key...] (tests): rebind for this run only
	for arg in OS.get_cmdline_user_args():
		var s := String(arg)
		if s.begins_with("--bind="):
			for kv in s.substr(7).split(","):
				var p := kv.split(":", true, 1)
				if p.size() == 2 and _info.has(p[0]):
					binds[p[0]] = [parse(p[1]), NONE]


# --- what's bound ----------------------------------------------------------------------------

func has(id: String) -> bool:
	return _info.has(id)


func defaults(id: String) -> Array:
	var a: Array = _info.get(id, [])
	return [int(a[4]), int(a[5])] if not a.is_empty() else [NONE, NONE]


func get_bind(id: String, slot: int) -> int:
	var b: Array = binds.get(id, [NONE, NONE])
	return int(b[slot]) if slot < b.size() else NONE


func is_default(id: String) -> bool:
	var b: Array = binds.get(id, [NONE, NONE])
	var d := defaults(id)
	return int(b[0]) == d[0] and int(b[1]) == d[1]


func set_bind(id: String, slot: int, code: int) -> void:
	if not _info.has(id):
		return
	var b: Array = (binds.get(id, [NONE, NONE]) as Array).duplicate()
	b[slot] = code
	# a single binding always sits in the first slot
	if int(b[0]) == NONE and int(b[1]) != NONE:
		b = [b[1], NONE]
	binds[id] = b
	save()
	changed.emit()


func reset(id: String) -> void:
	binds[id] = defaults(id)
	save()
	changed.emit()


func reset_all(persist := true) -> void:
	for a: Variant in ACTIONS:
		binds[a[0]] = [int(a[4]), int(a[5])]
	if persist:
		save()
		changed.emit()


## The other actions a binding would clash with if `id` had it: [[id, slot], ...].
func clashes(id: String, code: int) -> Array:
	var out := []
	if code == NONE or not _info.has(id):
		return out
	var ctx := String(_info[id][3])
	for a: Variant in ACTIONS:
		var other: String = a[0]
		if other == id or not _clash_ctx(ctx, String(a[3])):
			continue
		for slot in 2:
			if get_bind(other, slot) == code:
				out.append([other, slot])
	return out


static func _clash_ctx(a: String, b: String) -> bool:
	if HANDS.has(a) or HANDS.has(b):
		return a == "ui" or b == "ui" or (HANDS.has(a) and b in HANDS[a])
	return a == b or a in GLOBAL_CTX or b in GLOBAL_CTX


# --- matching --------------------------------------------------------------------------------

## How well a key press or mouse click matches a binding: 2 the very key and
## modifiers, 1 the key with extra modifiers held, 0 not at all.
static func quality(ev: InputEvent, code: int) -> int:
	if code == NONE:
		return 0
	var want_mods := 0
	var held_mods := 0
	if code > 0:
		if not ev is InputEventKey:
			return 0
		var k := ev as InputEventKey
		var key := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
		if key != (code & KEY_CODE_MASK):
			return 0
		want_mods = code & MODS
		held_mods = int(k.get_modifiers_mask()) & ~_own_mask(key)
	else:
		if not ev is InputEventMouseButton:
			return 0
		var mb := ev as InputEventMouseButton
		var c := -code
		if mb.button_index != (c & KEY_CODE_MASK):
			return 0
		want_mods = c & MODS
		held_mods = int(mb.get_modifiers_mask())
	if held_mods == want_mods:
		return 2
	return 1 if (held_mods & want_mods) == want_mods else 0


## A modifier key's own mask (pressing Shift reports Shift held).
static func _own_mask(key: int) -> int:
	match key:
		KEY_SHIFT:
			return KEY_MASK_SHIFT
		KEY_CTRL:
			return KEY_MASK_CTRL
		KEY_ALT:
			return KEY_MASK_ALT
		KEY_META:
			return KEY_MASK_META
	return 0


## Which of these actions a key press (or mouse click) means: the closest
## match, the earlier in the list on a tie. "" for none.
func action_for(ev: InputEvent, ids: Array) -> String:
	var best := ""
	var bq := 0
	for id: Variant in ids:
		var b: Array = binds.get(id, [])
		for code: Variant in b:
			var q := quality(ev, int(code))
			if q > bq:
				bq = q
				best = id
	return best


## Whether this press is this action (its best reading, among just itself).
func is_event(ev: InputEvent, id: String) -> bool:
	return action_for(ev, [id]) == id


## Whether an action's key (or button) is held down now, with its modifiers.
func held(id: String) -> bool:
	for code: Variant in binds.get(id, []):
		var c := int(code)
		if c == NONE:
			continue
		var mods := (c if c > 0 else -c) & MODS
		if mods & KEY_MASK_SHIFT and not Input.is_key_pressed(KEY_SHIFT):
			continue
		if mods & KEY_MASK_CTRL and not Input.is_key_pressed(KEY_CTRL):
			continue
		if mods & KEY_MASK_ALT and not Input.is_key_pressed(KEY_ALT):
			continue
		if mods & KEY_MASK_META and not Input.is_key_pressed(KEY_META):
			continue
		if c > 0 and Input.is_key_pressed(c & KEY_CODE_MASK):
			return true
		if c < 0 and Input.is_mouse_button_pressed((-c) & KEY_CODE_MASK):
			return true
	return false


## The binding a key press or mouse click would make ("" pieces left out).
static func code_of(ev: InputEvent) -> int:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var key := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
		return key | (int(k.get_modifiers_mask()) & ~_own_mask(key))
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		return -(mb.button_index | int(mb.get_modifiers_mask()))
	return NONE


# --- names -----------------------------------------------------------------------------------

const KEY_NAMES := {KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_EQUAL: "=", KEY_MINUS: "-", KEY_KP_ADD: "Num +",
	KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_ENTER: "Num Enter",
	KEY_KP_PERIOD: "Num .", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down", KEY_QUOTELEFT: "`", KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_BACKSLASH: "\\", KEY_ESCAPE: "Esc",
	KEY_BACKSPACE: "Backspace", KEY_CTRL: "Ctrl", KEY_CAPSLOCK: "Caps Lock", KEY_INSERT: "Insert", KEY_DELETE: "Delete",
	KEY_SPACE: "Space", KEY_TAB: "Tab", KEY_ENTER: "Enter", KEY_HOME: "Home", KEY_END: "End"}


## A binding as players read it: "Ctrl + F", "Num +", "Mouse 4".
static func name_of(code: int) -> String:
	if code == NONE:
		return ""
	var c := code if code > 0 else -code
	var parts := []
	if c & KEY_MASK_CTRL:
		parts.append("Ctrl")
	if c & KEY_MASK_SHIFT:
		parts.append("Shift")
	if c & KEY_MASK_ALT:
		parts.append("Alt")
	if c & KEY_MASK_META:
		parts.append(meta_name())
	var base := c & KEY_CODE_MASK
	if code < 0:
		parts.append({MOUSE_BUTTON_MIDDLE: "Middle mouse", MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5",
			MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse"}.get(base, "Mouse %d" % base))
	elif KEY_NAMES.has(base):
		parts.append(KEY_NAMES[base])
	elif base == KEY_META:
		parts.append(meta_name())
	elif base >= KEY_KP_0 and base <= KEY_KP_9:
		parts.append("Num %d" % (base - KEY_KP_0))
	else:
		parts.append(OS.get_keycode_string(base))
	return " + ".join(parts)


## What the key beside Alt is called here: the Windows key, a Mac's Command key.
static func meta_name() -> String:
	return {"Windows": "Win", "macOS": "Cmd"}.get(OS.get_name(), "Meta")


## An action's keys for a hint ("X", "Ctrl + F", "W / Up"); "" if unbound.
func label(id: String, both := false) -> String:
	var a := name_of(get_bind(id, 0))
	var b := name_of(get_bind(id, 1))
	if both and a != "" and b != "":
		return "%s / %s" % [a, b]
	return a if a != "" else b


## An action's key for a sentence, one name to a key: ["X"]; ["unbound"] when
## nothing is bound to it; [] when it isn't an action at all. "pan" is the
## four keys that move the view.
func key_names(id: String) -> Array:
	if id == "pan":
		var four := []
		for a: String in ["cam_up", "cam_left", "cam_down", "cam_right"]:
			four.append_array(key_names(a))
		return four
	if not has(id):
		return []
	var s := label(id)
	return [s if s != "" else "unbound"]


## A sentence with its keys filled in as they're bound now: "{attack_move}
## then click" -> "X then click". What isn't an action is left as written.
func fill(text: String) -> String:
	var re := RegEx.create_from_string("\\{([a-z0-9_]+)\\}")
	var out := ""
	var at := 0
	for m in re.search_all(text):
		out += text.substr(at, m.get_start() - at)
		var names := key_names(m.get_string(1))
		out += " ".join(PackedStringArray(names)) if not names.is_empty() else m.get_string()
		at = m.get_end()
	return out + text.substr(at)


func title(id: String) -> String:
	return String(_info.get(id, ["", id])[1])


## A key name typed in a test switch ("Ctrl+F", "K", "Mouse4") back to a binding.
static func parse(s: String) -> int:
	var t := s.strip_edges()
	var low := t.to_lower().replace(" ", "")
	for m: String in ["mouse4", "mouse5", "middlemouse"]:
		if low.ends_with(m):
			var btn: int = {"mouse4": MOUSE_BUTTON_XBUTTON1, "mouse5": MOUSE_BUTTON_XBUTTON2, "middlemouse": MOUSE_BUTTON_MIDDLE}[m]
			var mods := (KEY_MASK_CTRL if "ctrl" in low else 0) | (KEY_MASK_SHIFT if "shift" in low else 0) | (KEY_MASK_ALT if "alt" in low else 0)
			return -(btn | mods)
	return int(OS.find_keycode_from_string(t.replace(" ", "")))


# --- saving ----------------------------------------------------------------------------------

func save() -> void:
	if Settings.no_save:
		return
	var cf := ConfigFile.new()
	for a: Variant in ACTIONS:
		if not is_default(a[0]):
			cf.set_value("keys", a[0], binds[a[0]])
	cf.save(PATH)


func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for id in (cf.get_section_keys("keys") if cf.has_section("keys") else PackedStringArray()):
		var v: Variant = cf.get_value("keys", id)
		if _info.has(id) and v is Array and (v as Array).size() == 2:
			binds[id] = [int(v[0]), int(v[1])]
