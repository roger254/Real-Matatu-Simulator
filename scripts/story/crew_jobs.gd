class_name CrewJobs
extends RefCounted
## Three small jobs from the crew's group chat. A finished one is replaced the next morning; the others wait as long as it takes.

const SLOTS := 3
# id -> [who asks, message, goal (see Story.measure), how many, pay, for "shift", "drive" or "owner"]
const JOBS := {
	"change": ["Otis", "Boss says passengers love your change. Get it right for 15 more of them.", "right", 15, 120, "shift"],
	"sharp": ["Kevo", "Bet you can't get nine out of ten right on one shift.", "accurate", 1, 120, "shift"],
	"extra": ["Otis", "Two shifts need a conductor. You in?", "shifts", 2, 100, "shift"],
	"carry": ["Kevo", "Month is long, my friend. Let's carry 60 people.", "carried", 60, 250, "drive"],
	"eggs": ["Mama Njeri", "I travel with trays of eggs. Give me two trips with comfort at 90% or more.", "gentle", 2, 250, "drive"],
	"clean": ["Otis", "Three trips with no fines and I tell everyone I taught you.", "clean", 3, 300, "drive"],
	"clock": ["Mama Njeri", "My customers check their watches. Reach 6 stages on time.", "on_time", 6, 200, "drive"],
	"tips": ["Kevo", "Smile and drive soft. Bring in KSh 150 of tips.", "tips", 150, 200, "drive"],
	"home": ["Shiro", "Bring the evening crowd home twice. They are tired.", "evening", 2, 200, "drive"],
	"spanner": ["Shiro", "My spanners need a rest. One trip without a single knock, please.", "spotless", 1, 250, "drive"],
	"explore": ["Otis", "Thika Road is not the whole country. Take a trip on another route.", "far", 1, 350, "owner"],
}

var slots: Array[Dictionary] = []   # {id, done, pay}
var swaps := 1                      # jobs you may turn down before the next morning
var _day := -1
var _rng := RandomNumberGenerator.new()


## The morning moves on with every full day of driving and every shift.
static func day(c: Career) -> int:
	return c.standing.days + c.shifts


## Fills the empty places once each morning.
func morning(c: Career) -> void:
	if day(c) == _day:
		return
	_day = day(c)
	swaps = 1
	while slots.size() < SLOTS and _add(c):
		pass


static func fits(c: Career, id: String) -> bool:
	match JOBS[id][5]:
		"shift": return not c.licensed
		"owner": return c.is_owner() and Route.ALL.keys().any(func(r: String) -> bool: return r != Route.FIRST and c.route_open(r))
	return c.licensed


func _add(c: Career, not_this := "") -> bool:
	var pool: Array = JOBS.keys().filter(func(id: String) -> bool:
		return id != not_this and fits(c, id) and not slots.any(func(s: Dictionary) -> bool: return s.id == id))
	if pool.is_empty():
		return false
	var id: String = pool[_rng.randi() % pool.size()]
	slots.append({"id": id, "done": 0, "pay": pay(id, c.standing.level())})
	return true


## Jobs pay more as you rise, up to two and a half times.
static func pay(id: String, level: int) -> int:
	return int(JOBS[id][4] * minf(1.0 + 0.15 * (level - 1), 2.5) / 10.0) * 10


static func need(s: Dictionary) -> int:
	return JOBS[s.id][3]


func finished(s: Dictionary) -> bool:
	return s.done >= need(s)


func ready() -> int:
	return slots.filter(finished).size()


func after_work(c: Career, w: Dictionary, told: Array[String]) -> void:
	var ended := 0
	var earned := 0
	for s in slots:
		var was := finished(s)
		s.done = mini(s.done + Story.measure(JOBS[s.id][2], w), need(s))
		if finished(s) and not was:
			ended += 1
			earned += int(s.pay)
	if ended > 0:
		told.append("%s done: collect KSh %s on your phone" % ["Job" if ended == 1 else "%d jobs" % ended, Career.cash(earned)])
	morning(c)


func collect(c: Career, id: String) -> void:
	for s in slots:
		if s.id == id and finished(s):
			slots.erase(s)
			c.money += int(s.pay)
			c._done()
			return


func swap(c: Career, id: String) -> void:
	for s in slots:
		if s.id == id and swaps > 0 and not finished(s):
			slots.erase(s)
			if _add(c, id):
				swaps -= 1
			else:
				slots.append(s)
			c._done()
			return


func save() -> Dictionary:
	return {"slots": slots, "day": _day, "swaps": swaps}


func restore(data: Variant) -> void:
	_day = Story.number(data, "day", -1)
	swaps = Story.number(data, "swaps", 1, 0, 1)
	slots.clear()
	var list: Variant = data.get("slots") if data is Dictionary else null
	if list is Array:
		for s: Variant in list:
			if s is Dictionary and JOBS.has(s.get("id")) and slots.size() < SLOTS and not slots.any(func(o: Dictionary) -> bool: return o.id == s.id):
				slots.append({"id": s.id, "done": Story.number(s, "done", 0, 0, need(s)), "pay": Story.number(s, "pay", pay(s.id, 1), 0, 5000)})
