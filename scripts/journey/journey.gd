class_name Journey
extends RefCounted
## The way into the game: the first days as a list of steps, and what Otis has explained so far.
## The steps are read from the career itself, so nobody can get stuck between two of them. Lessons are in lessons.gd, the
## box that shows them is coach.gd.

const HELPS_AFTER := 2        # shifts after which Otis puts in the rest for the licence

# id -> [head, about, button]
const STEPS := {
	"shift1": ["Your first shift", "Otis drives, you collect the fares. He shows you how.", "Start the shift"],
	"shift2": ["One more shift", "Work with Otis once more. Then he puts in the rest for your licence.", "Start the shift"],
	"licence": ["Get your licence", "Five questions about the road. You need four right, and you can try again for free.", "Take the test"],
	"trip1": ["Your first trip as a driver", "Take the owner's matatu to Kasarani and bring home the target.", "Drive"],
	"trip2": ["Bring them back to town", "Pick a side job for the way back, for a little more money.", "Drive"],
	"dream": ["Choose what you save for", "A vehicle or a home. You see it come closer after every trip.", "Choose"],
}

static var in_tests := false  # tests play without Otis unless they ask for him

var known := {}               # id of a lesson -> true
var off := false              # the player wants no explanations


func save() -> Dictionary:
	return {"known": known.keys(), "off": off}


## A career from before the journey knows its work already.
func restore(data: Variant, c: Career) -> void:
	known.clear()
	off = false
	if data is Dictionary:
		off = data.get("off") is bool and data.off
		for id: Variant in data.known if data.get("known") is Array else []:
			if id is String and Lessons.ALL.has(id):
				known[id] = true
	elif c.trips > 2:
		learn_all()
	elif c.shifts + c.trips > 0:
		for id: String in Lessons.ALL:
			if Lessons.ALL[id].at in ["dream", "shift"]:
				known[id] = true


func learn_all() -> void:
	for id: String in Lessons.ALL:
		known[id] = true


## Everything is explained once more.
func again() -> void:
	known.clear()
	off = false


static func done(c: Career, id: String) -> bool:
	match id:
		"shift1": return c.shifts > 0 or c.licensed
		"shift2": return c.shifts > 1 or c.licensed
		"licence": return c.licensed
		"trip1": return c.trips > 0
		"trip2": return c.trips > 1
	return c.dream != "" or c.is_owner()


## The step the player is at, or nothing once the first days are over.
static func step(c: Career) -> String:
	if c.suspended > 0 or c.is_owner() or c.trips > 6:
		return ""
	for id: String in STEPS:
		if not done(c, id):
			return id
	return ""


## What to do next, for the lobby and the Work page: {id, head, line, button, kind, part, count}, or nothing.
## kind is what the button does: "conduct", "drive", "licence" or "dream".
static func objective(c: Career) -> Dictionary:
	var id := step(c)
	if id == "":
		return {}
	var ids := STEPS.keys()
	var finished := ids.filter(func(x: String) -> bool: return done(c, x)).size()
	return {"id": id, "head": STEPS[id][0], "line": STEPS[id][1], "button": STEPS[id][2], "part": finished / float(ids.size()),
		"count": "%d of %d" % [finished, ids.size()], "kind": {"shift1": "conduct", "shift2": "conduct", "licence": "licence", "dream": "dream"}.get(id, "drive")}


## What the licence costs you. After two shifts Otis pays whatever is missing.
static func licence_price(c: Career) -> int:
	return mini(c.money, Career.LICENCE_COST) if c.shifts >= HELPS_AFTER else Career.LICENCE_COST
