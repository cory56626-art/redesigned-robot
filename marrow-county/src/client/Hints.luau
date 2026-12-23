--!strict
-- Things worth knowing, each said once, when it's about to matter. Main decides when that is.
type Tip = { touch: string, keys: string, pad: string }

local function same(line: string): Tip
	return { touch = line, keys = line, pad = line }
end

local HINTS: { [string]: Tip } = {
	dowser = same("It's blind. It feels you walk. While it taps you can creep; when the tapping stops, stand still."),
	soft = same("Carpet, moss and mud hardly pass a footstep on. Bare boards pass it right through the house."),
	drip = same("You're dripping on the floor, and it can feel that. Bandage yourself."),
	plated = same("That one's skull and shoulders have closed over. Something heavy will crack them. And it's all top: shove it."),
	skated = same("That's plate, and it's only blunting your edge. Swing something heavy, or go for its legs and belly."),
	charge = same("It can't turn once it's running. Step aside, and let it meet a wall."),
	cold = same("You're chilled through. Your teeth give you away, and it only gets worse. Get out of the wet, and in under a roof."),
	rain = same("Rain covers the noise you make. It covers theirs just as well, so look behind you."),
	soaked = same("It's got through your clothes, and it's taking the warmth out of you. A roof stops it. Any roof."),
	numbed = same("It can't tell your feet from the rain. Every drop's a footstep to it, as long as you're both out in it."),
	thunder = same("They stop for thunder. For as long as it's rolling you could drive a nail and nothing would know."),
	count = same("You see it before you hear it. Get the nail ready on the flash, and hit it on the bang."),
	thirsty = {
		touch = "You're thirsty. With nothing in front of you, hold the small button to DRINK.",
		keys = "You're thirsty. Press R to drink from what you're carrying.",
		pad = "You're thirsty. Click the right stick to drink from what you're carrying.",
	},
	dry = same("You're thirsty, with nothing to drink. The creek's clean, and there's a barrel under the eaves of any house worth keeping."),
	hungry = {
		touch = "You're hungry. With nothing in front of you, hold the small button to EAT.",
		keys = "You're hungry. Press R to eat something out of your bag.",
		pad = "You're hungry. Click the right stick to eat something out of your bag.",
	},
	unfed = same("You're hungry, and there's nothing in your bag. Try kitchens, shop shelves, and the cannery. Tins keep for ever."),
	empty = same("Nothing mends on an empty stomach, or a dry one. Eat, drink, and then keep still a while."),
	barrel = same("That's rain off the roof. Drink from it, and fill your jugs. Every time it rains, it fills up again."),
	parched = same("Your throat's so dry you're coughing, and a cough carries. Find some water."),
	rest = same("Keep still and you'll mend. Quicker with a roof over you, and all the way in a house you've kept."),
	unaware = same("It doesn't know you're there. One good blow to the head before it does counts for two."),
	bed = same("There's somewhere to lie down. Do it after dark, and the night goes by while you sleep."),
	sleep = {
		touch = "Keep still and your eyes will shut. Touch the glass, and you're awake.",
		keys = "Keep still and your eyes will shut. Press or move anything, and you're awake.",
		pad = "Keep still and your eyes will shut. Press or move anything, and you're awake.",
	},
	doze = same("It's too light to sleep. But nothing mends you faster than lying here."),
	everyone = same("The night won't go by until you're all lying down."),
	brink = same("There's an edge behind it. Shove it over. They can't swim, and at low water it's a long way down."),
	wade = same("They won't come in past their chests. You can: but you'll feel the cold of it before long."),
	surf = same("When a big one goes over, nothing on this shore can hear you. Count them, and move on the waves."),
	whistle = same("That's the shift. Everything on the Slip goes in to the cannery, and it won't look up from the line unless you make it."),
	heap = same("Weed doesn't breathe. Watch a heap before you walk by it, or put something long in it first."),
	perched = same("Gulls won't stand on anything that moves. That one's only weed."),
	stander = same("That tree wasn't there before. It won't move while you're looking at it."),
	behind = same("Something's standing over you. Turn round."),
	timber = same("It's mostly wood by now, and you've an axe."),
	unmarked = same("It's mostly wood by now. An axe is what it's afraid of. Without one, run: it can't keep up."),
	flare = {
		touch = "Hold LIGHT to strike a flare. Press it again to throw it. Anything with eyes will go and stand round it.",
		keys = "Hold F to strike a flare. Press it again to throw it. Anything with eyes will go and stand round it.",
		pad = "Hold RB to strike a flare. Press it again to throw it. Anything with eyes will go and stand round it.",
	},
	caught = {
		touch = "Push your left thumb and keep pushing, any way you like, and it'll lose hold. Or hit it: swing, or STOMP.",
		keys = "Hold any direction, or E, and keep pulling till it loses hold. Or hit it: swing, or V to stomp.",
		pad = "Push the left stick and keep pushing till it loses hold. Or hit it: right trigger, or left to stomp.",
	},
	eyes = {
		touch = "It's behind you, with its hands over your eyes. SHOVE puts an elbow in it. Or push your left thumb and keep pushing.",
		keys = "It's behind you, with its hands over your eyes. V puts an elbow in it. Or hold any direction, or E, and keep pulling.",
		pad = "It's behind you, with its hands over your eyes. Left trigger puts an elbow in it. Or push the left stick and keep pushing.",
	},
	lodger = same("It's gone into the wall. It lives in them. Break one open, and that's one fewer it can hide in."),
	hush = same("It comes out when a house goes quiet. Walk about, shut a door, hammer something, and it keeps to its wall. Or sit with your back to one."),
	hollow = same("There's something breathing in there, and only when you do. That wall's hollow: any tool will go through it."),
	gulls = same("Gulls go up when anything comes near them. If it wasn't you, look at where they went up from."),
	ladder = {
		touch = "Push up with your left thumb to climb, and pull down to go down. LET GO, and you drop.",
		keys = "W climbs and S goes down. C to let go, and you drop.",
		pad = "Left stick climbs up and down. B to let go, and you drop.",
	},
	move = {
		touch = "Left thumb walks. Push further to go faster, and right to the edge to run. Right thumb looks.",
		keys = "WASD to walk, Shift to run, X to creep. The mouse looks.",
		pad = "Left stick walks; click it in to run. Right stick looks.",
	},
	watch = {
		touch = "WATCH, on the left, lifts your wrist. That's where you'll read your health, food, water, warmth and the time.",
		keys = "T lifts your wrist. That's where you'll read your health, food, water, warmth and the time. Hold it to keep it up.",
		pad = "Select lifts your wrist. That's where you'll read your health, food, water, warmth and the time.",
	},
	gun = {
		touch = "Hold FIRE to bring it up to your eye, and let go to shoot. LOWER puts it down again. A quick tap fires from the hip.",
		keys = "The right button brings it up to your eye, and the left one fires. R loads it, and clears it when it jams.",
		pad = "Left trigger brings it up to your eye, and right fires. Click the right stick to load it, and to clear it when it jams.",
	},
	heard = same("That was heard a very long way off, and more of them will come to see. Don't be here when they do."),
	reload = {
		touch = "Click. It's empty. LOAD puts them in, one at a time. Press again to stop: what's in is in.",
		keys = "Click. It's empty. R puts them in, one at a time. The left button stops: what's in is in.",
		pad = "Click. It's empty. Click the right stick to put them in, one at a time. Right trigger stops: what's in is in.",
	},
	stick = {
		touch = "The empty's stuck in it. Hold CLEAR, and keep hauling till it lets go.",
		keys = "The empty's stuck in it. Hold the left button, and keep hauling till it lets go.",
		pad = "The empty's stuck in it. Hold the right trigger, and keep hauling till it lets go.",
	},
	dud = {
		touch = "That round was dead, and it's in the way of the next. CLEAR throws it out.",
		keys = "That round was dead, and it's in the way of the next. The left button throws it out.",
		pad = "That round was dead, and it's in the way of the next. Right trigger throws it out.",
	},
	dudwheel = same("That round was dead. Pull again, and it brings the next one round."),
	bind = {
		touch = "It's bound up and won't come round. Hold CLEAR, and wrench it till it does.",
		keys = "It's bound up and won't come round. Hold the left button, and wrench it till it does.",
		pad = "It's bound up and won't come round. Hold the right trigger, and wrench it till it does.",
	},
	late = same("Old powder can be slow to catch. After a click, keep it on them a moment longer."),
	take = { touch = "The small button does whatever is in front of you. Some things want holding.", keys = "E does whatever is in front of you. Some things want holding.", pad = "X does whatever is in front of you. Some things want holding." },
	swing = {
		touch = "Hold the big button to wind back, let go to strike. Drag as you press to choose which way it swings.",
		keys = "Hold the left button to wind back, let go to strike; move the mouse to choose which way. Right button shoves.",
		pad = "Hold the right trigger to wind back, let go to strike; push the right stick to choose which way. Left trigger shoves.",
	},
	shove = {
		touch = "SHOVE makes room. It costs you breath, and sometimes they go over.",
		keys = "V or the right button shoves. It costs you breath, and sometimes they go over.",
		pad = "Left trigger shoves. It costs you breath, and sometimes they go over.",
	},
	down = {
		touch = "It's down. STOMP on it, or swing. Everything hurts it more until it gets up.",
		keys = "It's down. V to stomp on it, or swing. Everything hurts it more until it gets up.",
		pad = "It's down. Left trigger to stomp on it, or swing. Everything hurts it more until it gets up.",
	},
	close = {
		touch = "It hasn't heard you. CROUCH and keep to the moss; leaves and gravel are loud.",
		keys = "It hasn't heard you. C to crouch. Keep to the moss; leaves and gravel are loud.",
		pad = "It hasn't heard you. B to crouch. Keep to the moss; leaves and gravel are loud.",
	},
	breath = {
		touch = "They can hear you panting. BREATH holds it, and you make no sound at all until you have to gasp.",
		keys = "They can hear you panting. Hold Q to hold your breath, and make no sound at all until you have to gasp.",
		pad = "They can hear you panting. Hold LB to hold your breath, and make no sound at all until you have to gasp.",
	},
	listen = { touch = "Face a wall and hold LISTEN. You'll feel footsteps through it.", keys = "Face a wall and hold E to listen through it.", pad = "Face a wall and hold X. You'll feel footsteps through it." },
	door = {
		touch = "Tap to open it. Hold, and you put your weight against it instead. Crouched, you open it quietly.",
		keys = "Tap E to open it. Hold E, and you put your weight against it instead. Crouched, you open it quietly.",
		pad = "Tap X to open it. Hold X, and you put your weight against it instead. Crouched, you open it quietly.",
	},
	gear = same("Planks, nails and a hammer: enough of each and you can board up any window, or any door that's shut."),
	loose = same("Somebody started on this and never finished. That board only wants a hammer and one more nail."),
	boardup = same("You could board this up, with a plank, two nails and a hammer. A crowbar will do."),
	hand = {
		touch = "You've what you need to board this up. Take the hammer in hand: tap it at the bottom of the screen.",
		keys = "You've what you need to board this up. Take the hammer in hand: 1 to 4 choose what you're holding.",
		pad = "You've what you need to board this up. Take the hammer in hand: Y changes what you're holding.",
	},
	brace = {
		touch = "BRACE holds it shut with your weight until you step back. It takes your breath.",
		keys = "E holds it shut with your weight until you step back. It takes your breath.",
		pad = "X holds it shut with your weight until you step back. It takes your breath.",
	},
	round = same("They take the easiest way in. Board the windows, and they'll have to come to the door."),
	board = { touch = "BOARD lifts a plank into place. Then two nails, a few blows each. Every one is heard.", keys = "Left button lifts a plank into place. Then two nails, a few blows each. Every one is heard.", pad = "Right trigger lifts a plank into place. Then two nails, a few blows each. Every one is heard." },
	knot = same("A knot. It's what keeps bringing them back. Break it with something heavy and hold the house, and it's yours. Everything will hear."),
	light = same("They can see your light from much further off than you can see by it."),
	fallen = {
		touch = "Your left thumb drags you along, but they'll hear it. SHOUT draws them to you, and off your friend.",
		keys = "WASD drags you along, but they'll hear it. Click to shout: it draws them to you, and off your friend.",
		pad = "The left stick drags you along, but they'll hear it. RT shouts: it draws them to you, and off your friend.",
	},
	bell = same("Everything in Tallow is walking to the church. Be somewhere else."),
	dusk = same("It's getting dark. Get inside and board what you can, or get very quiet."),
	bleed = { touch = "You're bleeding. Get clear, stop, and hold the small button to BANDAGE it.", keys = "You're bleeding. Get clear, stop, and press R to bandage it.", pad = "You're bleeding. Get clear, stop, and click the right stick to bandage it." },
	press = {
		touch = "You've nothing to wrap it with. PRESS on it, and keep still: it stops sooner.",
		keys = "You've nothing to wrap it with. R to press on it, and keep still: it stops sooner.",
		pad = "You've nothing to wrap it with. Click the right stick to press on it, and keep still: it stops sooner.",
	},
}

return HINTS
