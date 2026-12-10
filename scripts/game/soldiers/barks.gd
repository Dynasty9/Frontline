class_name Barks
## The everyday things men shout in a fight, many ways each, so the same
## moment doesn't always come out the same. A man with a personality adds his
## own temper's and background's lines on top (Personality.line); these are
## what anyone might say. One pick from the battle's numbers each, as before:
## more lines here change what's said, not how the battle goes.

# --- a man on his own ---------------------------------------------------------------

## Shellshock: knocked silly by a blast, coming round.
const DAZED := ["...my ears...", "What... what happened?", "Ugh...", "Can't hear... can't hear anything...",
	"Where's my rifle? Where's my...", "Everything's ringing...", "Am I hit? Am I hit?", "Which way... which way's up?",
	"Somebody say something!", "Oh God, my head...", "Was that us? Was that ours?", "I'm okay... I think I'm okay...",
	"Wh- who's that? Who's there?", "Huh? HUH?", "Give me a second... just a second...", "My ears are bleeding, are my ears bleeding?"]
## Covering a mate who's moving.
## Up a tower (Vantage): at the foot of the stairs or the ladder, and up top. [Coalition, Rebels]
const GOING_UP := [["Going up!", "Getting up top!", "Up the tower!", "Heading up!", "Climbing!", "I'll get eyes up there!",
	"Taking the high ground!", "Moving up the ladder!", "On my way up!"],
	["Up! Get up there!", "I'm going up!", "I'll see them from up there!", "Climbing!", "Up I go!", "Going to the top!",
	"Watch me climb!", "I take the high place!", "Up, up!"]]
const UP_TOP := [["In position up top.", "Eyes up here.", "I can see for miles.", "Up. Good view from here.", "Overwatch set!",
	"Set up top, scanning.", "On the roof, watching.", "Up and covering.", "Glassing the ground now."],
	["I'm up!", "I see everything from here!", "Up! I can see them all!", "I'm on top!", "Good place to shoot from!",
	"Nobody hides from me now!", "I'm high, I see them!", "From up here they're mine!", "I'm watching!"]]
const COVERING := ["Covering!", "Got you covered!", "I'm up!", "Go, I've got you!", "Move, I'm on it!", "Covering, go!",
	"I've got eyes, move!", "Go! Go! I've got you!", "Watching your back!", "Got the window, move!", "Moving fire, go!", "I'm on them, go!"]
const KICK := ["Breaching!", "Door!", "Kicking it in!", "Door's coming in!", "Breach, breach, breach!", "Opening it up!",
	"On three... three!", "Taking the door!", "Stand back!", "Door's going!", "Ready... breach!", "Here we go!"]
const RELOAD := ["Reloading!", "Changing mag!", "Cover me, reloading!", "Mag change!", "I'm empty!", "Last mag in!",
	"Out! Reloading!", "Dry! Reloading!", "Changing!", "Give me a second, reloading!", "Swapping mags!", "Click! Reloading!"]
const FRAG := ["Frag out!", "Grenade out!", "Fire in the hole!", "Frag, frag!", "Throwing!", "Grenade!",
	"Heads down, frag out!", "Here's one for you!", "Catch!", "Grenade over!", "Lobbing one!", "Frag going over!"]
const COOK := ["Cooking one!", "Two... three...", "Hold it, hold it...", "Cooking it off...", "One thousand... two thousand...",
	"Wait for it...", "Pin's out... wait...", "Not yet... not yet...", "Let it cook...", "Easy... easy... now!"]
const MANPADS := [["Tone! Missile away!", "Got tone - firing!", "Aircraft! Launching!", "Locked! Missile away!", "Stinger out!",
		"Bird in the air!", "Tone's good - away!", "Launching on the aircraft!", "Got him! Firing!", "Missile away, watch it go!"],
	["Igla! Firing!", "Helicopter! Missile out!", "I have it - launching!", "Strela away!", "It sings - firing!",
		"Missile! Missile away!", "Got the aircraft, firing!", "The bird! Shoot it down!", "Launching!", "Away! It's away!"]]
const GRENADE := ["GRENADE!", "Grenade! Get down!", "Frag!", "GRENADE! MOVE!", "Down! Down! Grenade!", "Grenade, take cover!",
	"Incoming frag!", "Frag in! Get down!", "Grenade! Grenade!", "Look out! Grenade!", "Grenade at your feet!", "Hit the dirt!"]
const FIRE := ["Fire! Get back!", "It's burning! Move!", "Back, back - it's going up!", "Get out of the fire!", "It's on fire, move!",
	"The fire's spreading!", "Get clear of the flames!", "It's going up, get away!", "Smoke! Can't breathe!", "Watch the fire!",
	"Move! It's catching!", "Too hot! Back off!"]
const DRONE := ["Drone! Drone!", "I hear a drone!", "FPV inbound!", "Drone overhead!", "Buzzing! It's a drone!", "Drone, drone, drone!",
	"Shoot the drone!", "Kamikaze drone!", "Something's up there!", "Drone diving!", "Get it! Get the drone!", "Eyes up! Drone!"]
const SCAVENGE := ["Grabbing ammo.", "Taking his mags.", "He won't need these.", "Mags here.", "Borrowing these.", "Ammo, got it.",
	"Sorry, buddy.", "Taking what I can.", "Got some rounds.", "I'll put these to use."]
const ORDER_ACK := ["On it.", "Moving.", "Copy that.", "Roger.", "Got it.", "Going.", "Wilco.", "Copy.", "Understood.",
	"Yes, sir.", "On my way.", "Roger that.", "Moving now.", "Going, going."]
const PINNED := ["I'm pinned!", "Can't move!", "Heads down!", "They've got us pinned!", "Can't get up!", "Too much fire!",
	"I can't lift my head!", "They've got me zeroed!", "Stuck here!", "Rounds everywhere!", "Can't see them, can't move!",
	"Pinned, I'm pinned!"]
const HIT := ["I'm hit!", "Argh!", "Took one!", "Hit! I'm hit!", "Agh! Son of a...", "I'm hit, I'm hit!", "They got me!",
	"Ow! Damn it!", "Something hit me!", "Hit! Still up!", "Shit, I'm hit!", "Took a round!"]
const HEALED := ["Thanks, doc.", "I'm good, I'm good!", "Back in the fight.", "Ugh... let's go.", "Owe you one, doc.",
	"That'll hold.", "Good as new. Nearly.", "Patch'll do.", "Okay. Okay. I can move.", "Let me at them.",
	"Stings like hell. Thanks.", "Right. Where was I?"]
const SURRENDER := ["Don't shoot! I surrender!", "I give up! I give up!", "Okay! Okay! Don't shoot!", "Hands up! Don't shoot!",
	"I'm done! I'm done!", "Please! Don't!", "No more! I surrender!", "Take me! Don't shoot!", "I'm unarmed! Unarmed!",
	"Enough! Enough!"]
const DOWNED := ["MEDIC!", "I'm hit! Medic!", "Help me!", "Medic! Over here!", "Argh! I'm hit!", "Somebody help!",
	"I can't move my legs!", "Doc! DOC!", "I'm bleeding bad!", "Get me out of here!", "Over here! I'm down!",
	"Don't leave me!", "Somebody... please...", "I'm hit bad!"]
const RESCUE := ["I've got you!", "Hang on, I've got you!", "Grab on!", "Moving him!", "Hold on, buddy!", "I've got him!",
	"Stay with me!", "Coming for you!", "Pulling him back!", "You're gonna be fine!", "Hold onto me!", "Got him, cover us!"]
const ESCORT := ["Move! Hands where I can see them!", "On your feet! Walk!", "Easy... keep those hands up.", "Walk. Slowly.",
	"Hands on your head!", "Keep moving!", "Don't try anything.", "That way. Go.", "No sudden moves.", "Eyes front, walk."]
const MORTAR := ["Rounds out!", "Firing for effect!", "Hang it!", "Fire!", "Round away!", "Shot, out!", "Splash on the way!",
	"Another one!", "Rounds downrange!", "Fire the mission!"]
const INCOMING := ["Incoming!", "INCOMING!", "Mortars! Get down!", "Shells! Take cover!", "Arty! Down!", "Incoming fire!",
	"Get in your holes!", "They're shelling us!", "Here it comes!", "Down! Incoming!", "Rounds incoming!", "Shell! Shell!"]

# --- a house, a door ----------------------------------------------------------------

const STACK_SEEN := ["They're in the house! Stacking on the door!", "Enemy inside! I'll frag the room!", "Cover me, grenade through the door!",
	"Got one in the building! Moving to the door!", "He's in there! On the door!", "Building's occupied - stack up!",
	"Saw him go in! Stack!", "Contact in the house, I'm on the door!", "They're holed up inside! Line up!",
	"Movement in the windows! Stacking!"]
const STACK := ["Clearing that house!", "I'll take the door - on me!", "Stack up, we clear it!", "Checking the building!",
	"Stack on the door!", "Let's clear it!", "On me, we go in!", "Line up on the door!", "House next - stack!",
	"I'm on point!", "Form up on the door!", "Room by room, let's go!"]
const FRAG_IN := ["Frag out!", "Fire in the hole!", "Grenade in!", "Frag in the room!", "Bang going in!", "Grenade through the door!",
	"Frag in! Wait for it!", "One in the room!", "Room's getting a frag!", "Heads down, frag in!"]
const ENTER := ["Go! Go! Go!", "Moving in!", "In! In!", "Clear the room!", "Going in!", "Through the door!", "Entering!",
	"Move, move!", "Taking the room!", "Inside!", "Corner left!", "Corner right!"]
const FOLLOW := ["Right behind you!", "With you!", "Going in!", "On your back!", "Following!", "Two's in!", "Behind you!",
	"I've got your six!", "Moving with you!", "Coming through!"]
const CLEAR := [["Clear!", "Room clear!", "Clear! Next room!", "Building clear!", "Clear here!", "Nobody home!", "All clear!",
		"Clear! Moving!", "This one's empty!", "Clear, clear!", "Room's done!", "Next door!"],
	["Empty!", "Nobody here!", "Clear!", "No one!", "It's empty!", "They left!", "Nothing here!", "Clean!", "Gone! All gone!", "Next!"]]

# --- a squad -------------------------------------------------------------------------

const AMBUSH := [["We hit them on the road. Move quiet.", "Ambush on the road - nobody fires till I do.", "Into the ambush position. Silence from here.",
		"Down and quiet. Wait for my shot.", "Let them come. Not a sound.", "Nobody fires till I fire.", "Get in position. Wait for it.",
		"We wait here. Let them walk in.", "Hide and hold. My shot starts it.", "Quiet now. They come to us."],
	["We wait for them by the road. Quiet now.", "We'll hit them on the road. Follow me.", "Lie still. They will come.",
		"Not one shot before mine.", "By the road, brothers. Wait.", "Quiet. Let them get close.", "We take them on the road.",
		"Hide well. Fire when I fire."]]
const SMOKE := ["Smoke out!", "Popping smoke!", "Smoke! Wait for it...", "Smoke going down!", "Screening, smoke out!",
	"Smoke! Move when it builds!", "Smoke away!", "Throwing smoke!", "Wait for the smoke!", "Smoke! Get ready!"]
const BOUND_UP := ["I'm up!", "Moving!", "Covering!", "Up! He sees me! Down!", "Go!", "Rushing!", "Up, move!", "Next cover!",
	"Running!", "Bounding!"]
const NEW_LEADER := [["Sarge is down, I've got command!", "On me! I'm taking the squad!", "I've got it, form on me!",
		"I'm in charge now! On me!", "Listen up, I've got the squad!", "Sarge is hit! Follow me!", "I've got command, stay with me!",
		"Squad on me! I'm leading!", "Nobody panic, I've got it!", "Form on me, we keep going!"],
	["I lead now! Follow me!", "Brothers, on me!", "I'm in command!", "Follow me, brothers!", "I take command!",
		"With me! Don't scatter!", "I lead! Stay together!", "On me! We go on!", "Brothers, listen to me now!", "To me! To me!"]]
const MOVE := ["Moving!", "Move up!", "On me!", "Let's go!", "Copy, moving.", "Let's move!", "Up and moving!", "Go, go!",
	"Pick it up!", "Move out!", "Follow me!", "On the move!"]
## (where to: %s is the grid reference)
const MOVE_TO := ["Copy, moving to %s.", "Roger, %s. On me!", "Moving to %s.", "Heading for %s.", "%s, copy. Moving.",
	"Going to %s, on me.", "Wilco, %s.", "Understood, %s. Let's go.", "Move to %s, out.", "On our way to %s."]
const ENGAGE := ["Engaging!", "Target spotted, moving in!", "Light 'em up!", "Contact! Engaging!", "Open fire!", "Get some!",
	"Hit them!", "Take them out!", "Weapons on target!", "Fire on my target!", "There they are! Fire!", "Engage, engage!"]
const BUILD := ["On it.", "Get building!", "Let's get this up.", "Shovels out!", "Dig, dig!", "Put it together!",
	"Let's build!", "Get to work!", "Sandbags, now!", "Grab a shovel!"]
const RIG := ["Rigging it to blow.", "Charges on the bridge, go!", "Let's drop this bridge.", "Wiring the bridge!",
	"Set the charges!", "We're taking this bridge down.", "Explosives on the pillars!", "Get the charges on!"]
const RIGGED := ["Bridge is wired.", "Charges in, ready to fire.", "She's rigged.", "All set to blow.", "Charges are live.",
	"Wired and ready.", "Bridge is ready to go.", "Say the word and she drops."]
const BLOW := ["Fire in the hole!", "Charges set, get back!", "Clear the bridge!", "Blowing it!", "Get clear! Blowing!",
	"Here she goes!", "Back! Back! Firing!", "Bridge going!"]
const MOUNT := ["Mount up!", "Everybody in!", "Load up, let's go!", "In the vehicle!", "Get in, get in!", "Saddle up!",
	"All aboard!", "In! Move it!", "Load up!", "Let's roll!"]
## Sending men up a tower (Vantage).
const TOWER := ["Get up that tower!", "Up top, eyes out!", "Get some men up there!", "Get up high!", "Overwatch on that tower!",
	"Gunner, get up there!", "Take the high ground!", "I want eyes up top!"]
const BUNKER := ["Into the bunker!", "Get inside!", "Man the slits!", "In! Take the firing ports!", "Into cover, inside!",
	"Occupy the bunker!", "Get in there!", "Take your posts!"]
const HOLD := ["Dig in here!", "Hold this line!", "Find cover, watch your front!", "We hold here.", "Nobody gets past us.",
	"This is our ground!", "Set up here!", "Get down and watch!", "We stay right here.", "Hold! Hold!", "Take positions!",
	"Make ready here!"]
const ADVANCE := ["Advance! Bounding, by teams!", "Move up, cover to cover!", "Let's push! Watch your sectors!", "Go, go! I'll cover!",
	"Bound forward!", "One team moves, one covers!", "Push up!", "Forward, by teams!", "Leapfrog, move!", "Advance! Keep spacing!"]
const BOUND := ["Moving!", "Covering!", "Set! Move up!", "Go!", "Set!", "Move!", "Up!", "Covering, go!", "In position!", "Moving up!"]
const SQUAD_PINNED := ["We're pinned!", "Can't move, too much fire!", "Hold here, return fire!", "We're stuck!",
	"Pinned down! Return fire!", "Get your heads down and shoot back!", "We need suppression!", "Can't move up!",
	"They've got us! Fire back!", "Pinned! Stay down!"]
const BUILT := ["Done here.", "Construction complete.", "That should hold.", "Finished.", "All done.", "Built.",
	"That'll do.", "Job done.", "Good enough.", "Solid. Done."]
## A tripod gun down and ready (the gunner), the belt fed.
const GUN_UP := ["Gun up!", "Gun's up! Ready!", "Gun set!", "Gun's down, belt's on!", "Up and ready!", "Gun's in! Give me a target!",
	"Set! Gun's hot!", "Tripod's down, ready!", "Gun ready!", "Belt's on, gun's up!"]
## The machine-gun section laid on an area: the gunner (or his number two) answering.
const SUPPRESS := ["Gun on! Suppressing!", "Rounds on that position!", "Beaten zone, traversing!", "Keep their heads down!",
	"Hosing it down!", "Sweeping it!", "Talking guns, suppressing!", "Pouring it on!", "Traverse left, traverse right!",
	"Nobody moves in there!", "Gun on target, rapid!"]
## The assistant gunner, feeding the gun.
const BELT := ["Belt!", "New belt on!", "Belt, belt!", "Feeding!", "Here, take it! Belt!", "Hundred more!", "Linked up!",
	"Belt's on, go!", "Ammo up!", "Loading the gun!"]
## A spotter calling the shot for his sniper.
const SPOTTER_CALL := ["Target, gunner by the wall. Send it.", "Wind left, half a mil. Send it.", "Range one-twenty. On him?",
	"I see him. Your call.", "Gunner, left of the tree. Take him.", "Dial one-forty. Hold center.", "He's moving... he's stopped. Send it.",
	"Leader, the one pointing. Take him.", "Hold... hold... send it.", "Good wind. Fire when ready.", "Same range, next man left."]
## A sniper's mark goes down (the spotter, or the sniper himself).
const SNIPE := ["Hit. He's down.", "Target down.", "Good hit.", "Down. Next.", "Splash one.", "Center mass. He's done.",
	"He's not getting up.", "Confirmed.", "Good kill. Scanning.", "Dropped him."]
const COVER_FIRE := ["Covering fire!", "Suppress them!", "Lay it down, get him out!", "Keep their heads down!",
	"Fire! Cover the medic!", "Pour it on!", "Suppressing!", "Give him cover!", "Keep firing, get him out!", "Rapid fire!"]
const MAN_DOWN := ["Man down!", "{n} is hit!", "We've got wounded!", "Medic! {n} is down!", "{n}'s down!", "Casualty!",
	"Man hit!", "{n}! Somebody get to {n}!", "Wounded here!", "We've got a man down!", "{n}'s hit bad!", "Medic up!"]

## A grenade lands by him and he grabs it to throw back.
const THROW_BACK := ["GRENADE! Get back!", "Get down! I've got it!", "Get away from it!", "Grenade - I've got it!",
	"Back! Throwing it back!", "Get clear! I'll toss it!", "Down! Sending it back!", "Grenade! Leave it to me!"]
const LOW_AMMO := ["Low on ammo!", "I'm running dry!", "Last mag!", "Need ammo!", "Getting low here!", "Almost out!",
	"Who's got mags?", "Ammo! I need ammo!"]
const LAUGHS := ["Ha! Fair enough.", "Hah!", "Heh. Got me.", "Ha ha!", "Okay, okay.", "Ha! Good one.", "Heh.",
	"Ha, shut up.", "Hah, you wish.", "Heh, true."]

# --- bounding and fire (tactics) -------------------------------------------------------

const BOUND_GO := ["Moving!", "Going!", "On the move!", "Bounding!", "Up, moving!", "Running!", "Next cover, go!",
	"I'm moving!", "Rushing!", "Up! Go!"]
const BOUND_SET := ["Set!", "Set! Move up!", "In position, go!", "Covering!", "Set, your move!", "Got you, go!",
	"In cover! Move!", "Set! Go, go!", "Covering, move up!", "Ready! Move!"]
const RECON_FIRE := [["Recon by fire!", "Putting rounds in that treeline!", "Spraying it - see if they bite!", "Rounds into that house!",
		"Shake it up, see who moves!", "Probing fire!", "Hose that cover down!", "Put a burst in there!"],
	["Shoot it up, see who's there!", "Fire into it!", "Shoot the trees!", "Make them answer!", "Fire there, fire!",
		"Shoot, see who runs!"]]
## A man whose squad's dead, joining another.
const STRAY := [["I'm all that's left! I'm with you!", "They got my whole squad... I'm with you guys.", "Mind if I tag along?",
		"My squad's gone. Where do you want me?", "It's just me now. I'm with you.", "Room for one more?",
		"Everyone's dead... I'm with you.", "Got space for a rifleman?"],
	["My brothers are dead! I fight with you!", "I'm with you now!", "All my brothers are gone. I go with you.",
		"Take me with you!", "I am alone. I fight with you.", "Let me fight beside you!"]]
const STRAY_WELCOME := ["Get in here! Take the left.", "On me. Watch our flank.", "Good to have you.", "Welcome aboard. Stay low.",
	"Take the right side.", "Glad you made it. Watch our back.", "Fall in behind me.", "You're with us now. Eyes up.",
	"Stick with us.", "Find a spot and watch your sector."]
