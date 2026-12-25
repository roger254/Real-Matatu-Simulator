class_name Journey
extends RefCounted
## The way into the game: the first days as a list of steps, and what Otis has explained so far.
## The steps are read from the career itself, so nobody can get stuck between two of them. Lessons are in lessons.gd, the
## box that shows them is coach.gd.

const HELPS_AFTER := 2        # shifts after which Otis puts in the rest for the licence

# id -> [title on the route board, about, button]. The board has room for 110 letters.
const STEPS := {
	"shift1": ["First shift", "It was only a dream. You are new in town, and Otis has work for you: he drives, you collect the fares.", "Start shift"],
	"shift2": ["Second shift", "Work with Otis once more. Then he puts in the rest for your driving licence.", "Start shift"],
	"licence": ["The licence", "Five questions about the road. Four right and you pass. You can try again for free.", "Take the test"],
	"trip1": ["First trip", "Take the owner's matatu to Kasarani and bring him KSh 1,200. What is left is yours.", "Drive"],
	"trip2": ["Back to town", "Bring them home again, and pick a side job for a little more money.", "Drive"],
	"dream": ["Your goal", "Choose what you save for, a vehicle or a home. You see it come closer after every trip.", "Choose"],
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
	if c.suspended > 0 or c.is_owner() or c.trips > 3:
		return ""
	for id: String in STEPS:
		if not done(c, id):
			return id
	return ""


## What to do next, for the lobby: {id, head, title, about, go, kind, part, count}, or nothing.
## kind is what the button does, see CareerUi.start_step().
static func objective(c: Career) -> Dictionary:
	var id := step(c)
	if id == "":
		return {}
	var ids := STEPS.keys()
	var finished := ids.filter(func(x: String) -> bool: return done(c, x)).size()
	return {"id": id, "head": "Your first days", "title": STEPS[id][0], "about": STEPS[id][1], "go": STEPS[id][2], "part": finished / float(ids.size()),
		"count": "%d of %d done" % [finished, ids.size()], "kind": {"shift1": "conduct", "shift2": "conduct", "licence": "licence", "dream": "dream"}.get(id, "drive")}


## What the licence costs you. After two shifts Otis pays whatever is missing.
static func licence_price(c: Career) -> int:
	return mini(c.money, Career.LICENCE_COST) if c.shifts >= HELPS_AFTER else Career.LICENCE_COST
