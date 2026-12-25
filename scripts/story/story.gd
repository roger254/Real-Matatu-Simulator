class_name Story
extends RefCounted
## Everything that gives the player a reason to come back: jobs from the crew, home, the savings group and more.
## Career owns one, saves it and tells it about every trip and shift. Each part keeps its data under its own key.
## Nothing here is ever lost by staying away: time only moves when the player works.

static var test_now := 0      # tests set this to stand still in time

var jobs := CrewJobs.new()
var family := Family.new()
var chama := Chama.new()
var weekly := Weekly.new()
var comeback := Comeback.new()
var titles := Titles.new()
var chapters := Chapters.new()
var boost := Boost.new()
var radio_on := true
var heard: Array[String] = []   # the radio's latest lines, not saved
var told: Array[String] = []  # what the latest trip or shift did, for the result screen


## What the latest work did, in one line of the result screen.
func summary() -> Array:
	return [] if told.is_empty() else [". ".join(told) + "."]


## Real time in seconds.
static func now() -> int:
	return test_now if test_now > 0 else int(Time.get_unix_time_from_system())


## Trips and shifts together.
static func work_done(c: Career) -> int:
	return c.trips + c.shifts


## Called by Career.finish_trip once the trip is counted. Returns extra lines for the bill: [label, amount].
func after_trip(c: Career, r: Dictionary) -> Array:
	told.clear()
	var here := c.route_now()
	var w := {"kind": "trip", "route": here, "evening": not c.way_back(here), "carried": int(r.get("carried", 0)), "comfort": float(r.comfort),
		"clean": r.get("offences", []).is_empty(), "stages_on_time": int(r.get("stages_on_time", 0)), "stages": int(r.get("stages", 0)),
		"tips": int(r.get("tips", 0)), "knocks": int(r.get("knocks", 0)), "right": 0, "accuracy": 0.0,
		"time": float(r.get("time", 999.0)), "fined": r.get("offences", []).size(), "seats": Trip.SEATS if c.active_car().is_empty() else int(c.info(c.active_car()).seats)}
	var bill: Array = []
	var event := today()
	if event != "" and w.carried > 0:
		var day: Array = KenyaCalendar.DAYS[event]
		bill.append(["%s, %d%% on fares" % [day[0], day[2]], int(r.fares * day[2] / 100.0)])
	var extra := comeback.after_work(w)
	if extra > 0:
		bill.append(["Otis's welcome back job", extra])
	var had := weekly.total
	var prize := weekly.after_work(w, told) if dated() else 0
	if weekly.total > had:
		told.append(boost.add(Boost.WEEK_STAR * (weekly.total - had)))
	if prize > 0:
		bill.append(["Weekly challenge stars", prize])
	_work(c, w)
	return bill


func after_shift(c: Career, accuracy: float, right: int) -> void:
	told.clear()
	var w := {"kind": "shift", "route": Route.FIRST, "evening": false, "carried": 0, "comfort": 0.0, "clean": true, "stages_on_time": 0, "stages": 0,
		"tips": 0, "knocks": 0, "right": right, "accuracy": accuracy}
	var extra := comeback.after_work(w)
	if extra > 0:
		c.money += extra
		told.append("Otis's welcome back job: + KSh %d" % extra)
	_work(c, w)


func _work(c: Career, w: Dictionary) -> void:
	jobs.after_work(c, w, told)
	chama.after_work(c, told)
	chapters.after_work(c, w, told)
	titles.after_work(w)
	told.append_array(titles.check(c))


## False in tests that did not pick a date, so that they pass on every day of the year.
static func dated() -> bool:
	return Career.test_path == "" or test_now > 0


static func today() -> String:
	return KenyaCalendar.today(now()) if dated() else ""


## Called when the game opens, after the crews have been paid for the time away.
func arrive(c: Career, earned: int) -> void:
	comeback.arrive(c, earned)


## More people wait on special days.
func fill(trip: Trip) -> void:
	if today() != "":
		trip.more_waiting += int(KenyaCalendar.DAYS[today()][3])


## How much one trip or shift adds to a goal. Jobs and story chapters share these.
static func measure(goal: String, w: Dictionary) -> int:
	if w.kind == "shift":
		match goal:
			"shifts": return 1
			"right": return w.right
			"accurate": return int(w.accuracy >= 0.9)
		return 0
	if w.carried == 0:
		return 0              # a drive in an empty car proves nothing
	match goal:
		"trips": return 1
		"carried": return w.carried
		"gentle": return int(w.comfort >= 90.0)
		"clean": return int(w.clean)
		"on_time": return w.stages_on_time
		"punctual": return int(w.stages > 0 and w.stages_on_time >= w.stages)
		"tips": return w.tips
		"evening": return int(w.evening)
		"gentle_evening": return int(w.evening and w.comfort >= 90.0)
		"spotless": return int(w.knocks == 0)
		"far": return int(w.route != Route.FIRST)
	return 0


## Added to the player's share of tips.
func tip_bonus() -> float:
	return family.bonus()


## Things waiting on the phone, for the number beside its name.
func unread(c: Career) -> int:
	return jobs.ready() + int(family.calling(c)) + int(chama.due()) + int(chapters.waiting(c))


func save() -> Dictionary:
	return {"crew_jobs": jobs.save(), "family": family.save(), "chama": chama.save(), "weekly": weekly.save(), "comeback": comeback.save(), "titles": titles.save(), "chapters": chapters.save(), "boost": boost.save(), "radio": {"on": radio_on}}


func restore(data: Dictionary) -> void:
	jobs.restore(data.get("crew_jobs"))
	family.restore(data.get("family"))
	chama.restore(data.get("chama"))
	weekly.restore(data.get("weekly"))
	comeback.restore(data.get("comeback"))
	titles.restore(data.get("titles"))
	chapters.restore(data.get("chapters"))
	boost.restore(data.get("boost"))
	radio_on = Story.flag(data.radio, "on") if data.get("radio") is Dictionary else true


## A whole number from a save file, which may be damaged.
static func number(data: Variant, key: String, other: int, low := 0, high := 1000000000) -> int:
	var v: Variant = data.get(key) if data is Dictionary else null
	return clampi(int(v), low, high) if v is float or v is int else other


static func flag(data: Variant, key: String) -> bool:
	return data is Dictionary and data.get(key) is bool and data[key]
