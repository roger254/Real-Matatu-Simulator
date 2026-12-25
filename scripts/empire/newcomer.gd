class_name Newcomer
extends RefCounted
## Someone fresh off the bus asks the player for work, just as the player once asked Otis.
## Whoever is hired this way never leaves, learns twice as fast and writes now and then.

const CARS := 2              # matatus the player runs before word gets around
const NAMES := ["Baraka", "Neema", "Zuri", "Juma"]
# advice for the first day: [what the player says, the habit it gives, the answer]
const ADVICE := [
	["Smile. People remember who was kind.", "friendly", "Smile. Even in the jam? Sawa, even in the jam."],
	["Be at the stage before the sun.", "early", "I came on the night bus. Early is all I know."],
	["Listen to the engine. It talks before it breaks.", "careful", "I will listen to it like my grandmother."],
]
# [trips worked, message]
const WORDS := [
	[3, "Boss, I gave wrong change twice today. Nobody shouted at me like I shouted at myself."],
	[8, "I sent money home for the first time. I told them about you."],
	[16, "I can call all the stages with my eyes closed now."],
	[30, "A boy asked me for work at the stage today. I bought him tea and told him to come early."],
]

var uid := -1                # the person's number once hired
var who := ""
var state := "none"          # none, asking, hired, done
var advice := -1
var worked := 0
var told := 0


func asking() -> bool:
	return state == "asking"


func look(c: Career) -> void:
	if state == "none" and c.cars.filter(c.can_work).size() >= CARS:
		state = "asking"
		var used := c.staff.map(func(p: Dictionary) -> String: return p.name)
		who = NAMES.filter(func(n: String) -> bool: return not n in used)[0]
	elif state == "hired":
		_follow(c)


func _follow(c: Career) -> void:
	var p := c.person(uid)
	if p.is_empty():
		state = "done"
		return
	p.mood = maxf(p.mood, 60.0)
	if p.car == -1 or p.lessons > 0:
		return
	worked += 1
	if told < WORDS.size() and worked >= WORDS[told][0]:
		c.news.append("%s: \"%s\"" % [p.name, WORDS[told][1]])
		told += 1


## The player's advice settles what kind of worker they become. They always get a place, even with a full crew.
func hire(c: Career, which: int) -> void:
	if state != "asking" or which < 0 or which >= ADVICE.size():
		return
	state = "hired"
	advice = which
	uid = c.next_uid
	c.next_uid += 1
	c.staff.append({"uid": uid, "name": who, "role": "conductor", "skill": 1, "habit": ADVICE[which][1], "ask": 140, "wage": 140, "mood": 90.0, "car": -1, "done": 0, "lessons": 0})
	c.next_post(uid)


func save() -> Dictionary:
	return {"uid": uid, "who": who, "state": state, "advice": advice, "worked": worked, "told": told}


func restore(data: Variant) -> void:
	uid = Story.number(data, "uid", -1)
	who = data.who if data is Dictionary and data.get("who") in NAMES else NAMES[0]
	state = data.state if data is Dictionary and data.get("state") in ["asking", "hired", "done"] else "none"
	advice = Story.number(data, "advice", -1, -1, ADVICE.size() - 1)
	worked = Story.number(data, "worked", 0)
	told = Story.number(data, "told", 0, 0, WORDS.size())
