class_name Ladder
extends RefCounted
## Crew who rise: they learn by working, a conductor can train as a driver and a driver as the fleet's manager.
## Someone treated well says thank you. Someone who is unhappy takes the lessons and starts their own line.
## A person in `career.staff` has two numbers for this: "done", trips worked, and "lessons", trips of training left.

const PER_SKILL := 20        # trips worked for one more point of skill
const HAPPY := 55.0          # below this they leave with what they learned
# role -> [the role after it, trips worked, skill needed, cost, trips of training, more pay a trip]
const STEPS := {
	"conductor": ["driver", 12, 2, 1500, 4, 90],
	"driver": ["manager", 25, 4, 4000, 6, 160],
}
const MANAGER := 0.06        # added to what the crews bring in, and as much again for each skill point over 3
const PATCH := 1.0           # wear a manager gets fixed on every crew's vehicle, each trip

var promoted := 0
var rivals: Array[String] = []   # former crew who now run their own line


static func manager(c: Career) -> Dictionary:
	for p in c.staff:
		if p.role == "manager":
			return p
	return {}


## Empty when they can begin, otherwise what is still missing.
static func why_not(c: Career, p: Dictionary) -> String:
	if p.is_empty() or not STEPS.has(p.role):
		return "Nothing more to learn"
	var s: Array = STEPS[p.role]
	if p.lessons > 0:
		return "In training"
	if s[0] == "manager" and (not manager(c).is_empty() or c.staff.any(func(o: Dictionary) -> bool: return o.role == "driver" and o.lessons > 0)):
		return "One manager is enough"
	if p.done < s[1]:
		return "%d more trip%s first" % [s[1] - p.done, "" if s[1] - p.done == 1 else "s"]
	if p.skill < s[2]:
		return "Needs skill %d" % s[2]
	return "" if c.money >= s[3] else "Costs KSh " + Career.cash(s[3])


func train(c: Career, uid: int) -> bool:
	var p := c.person(uid)
	if why_not(c, p) != "":
		return false
	c.money -= int(STEPS[p.role][3])
	p.lessons = STEPS[p.role][4]
	p.car = -1
	c._done()
	return true


func after_crews(c: Career, total: int, friend: Newcomer) -> int:
	for p: Dictionary in c.staff.duplicate():
		if p.lessons > 0:
			p.lessons -= 1
			if p.lessons == 0:
				_finish(c, p, friend)
		elif p.car != -1 and c.crew(p.car, "driver").size() > 0 and p.car != c.active:
			p.done += 1
			if p.done % (PER_SKILL / 2 if p.uid == friend.uid else PER_SKILL) == 0 and p.skill < 5:
				p.skill += 1
				p.ask += 15
				c.news.append("%s is getting better: skill %d of 5. The going rate is now KSh %d a trip." % [p.name, p.skill, p.ask])
	return total + _manage(c, total)


func _finish(c: Career, p: Dictionary, friend: Newcomer) -> void:
	var s: Array = STEPS[p.role]
	if p.mood < HAPPY and p.uid != friend.uid:
		c.staff.erase(p)
		if not p.name in rivals:
			rivals.append(p.name)
			rivals = rivals.slice(-4)
		c.news.append("%s took the lessons and left to start their own line. Unhappy people do." % p.name)
		return
	promoted += 1
	p.role = s[0]
	p.done = 0
	p.ask += int(s[5])
	p.wage = p.ask
	p.mood = 100.0
	if p.role == "manager":
		c.news.append("%s: \"You saw something in me when I was hanging on the door. Leave the fleet to me, boss.\"" % p.name)
	else:
		c.news.append("%s: \"My mother cried when she saw the licence. Asante, boss.\" They need a vehicle to drive." % p.name)


## A manager gets more out of every crew and keeps their vehicles going, for a wage.
func _manage(c: Career, total: int) -> int:
	var m := manager(c)
	if m.is_empty():
		return 0
	m.mood = clampf(m.mood + (float(m.wage) / m.ask - 0.98) * 12.0, 0.0, 100.0)
	if m.mood < 20.0:
		c.staff.erase(m)
		if not m.name in rivals:
			rivals.append(m.name)
		c.news.append("%s left to run their own line. The pay was too low." % m.name)
		return 0
	for car in c.cars:
		if car.uid != c.active and not c.crew(car.uid, "driver").is_empty():
			car.wear = maxf(0.0, car.wear - PATCH)
	return int(maxi(total, 0) * bonus(m)) - int(m.wage)


static func bonus(m: Dictionary) -> float:
	return MANAGER * (1 + maxi(0, m.skill - 3))


func save() -> Dictionary:
	return {"promoted": promoted, "rivals": rivals}


func restore(data: Variant) -> void:
	promoted = Story.number(data, "promoted", 0)
	rivals.clear()
	var list: Variant = data.get("rivals") if data is Dictionary else null
	if list is Array:
		for n: Variant in list.slice(-4):
			if n is String:
				rivals.append(n.left(20))
