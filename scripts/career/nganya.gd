class_name NganyaBuild
extends RefCounted
## Turning a plain matatu into a nganya with four artisans. Each does one part of the work, in order, over some trips,
## and gets better with every job. When all four are done the matatu can be launched. Rules only: NganyaUi shows it.

## trade -> [name, what they do, price of a simple job, what they say when it is done]
const TRADES := {
	"body": ["Fundi Baraka", "Fabricator. Visor, flares and fins, welded by eye.", 9000, "\"Straight? Boss, it is straighter than the road.\""],
	"paint": ["Msanii Wanja", "Painter. Gives it art nobody else can buy.", 7000, "\"Don't lean on it. Don't even look at it until tomorrow.\""],
	"sound": ["Toni Bass", "Sound installer. The next street will know the song.", 10000, "\"I tested it. My neighbour has moved.\""],
	"lights": ["Stima Achieng", "Light installer. Runs lights round every window.", 8000, "\"Now you can see it from the moon. Mind the fuse.\""],
}
const ORDER := ["body", "paint", "sound", "lights"]
## [name, times the price, trips it takes, quality on top of the artisan's own]
const BUDGETS := [["Simple", 1.0, 2, 0], ["Proper", 1.8, 3, 2], ["The best", 3.0, 4, 4]]
const SKILL := [0, 1, 3, 6, 10]          # jobs done before each level
const SKILL_NAMES := ["New to you", "Knows your taste", "Good friend", "Master", "Legend"]
const BEST := 10
const ART := {"skyline": 1, "rays": 4, "tiger": 7}      # designs the painter unlocks, and the quality each needs
const LAUNCH_COST := 6000
const LAUNCH_TRIPS := 2      # out and back: the whole day
const LAUNCH_FARE := 1.4

var _jobs := {"body": 0, "paint": 0, "sound": 0, "lights": 0}
var _of := {}                # car uid -> {done: {trade: quality}, job: {} or {trade, left, quality}, spent, party: trips left, launched}


func of(uid: int) -> Dictionary:
	if not _of.has(uid):
		_of[uid] = {"done": {}, "job": {}, "spent": 0, "party": 0, "launched": false}
	return _of[uid]


## What has been built on a car, {trade: quality}. For drawing it.
func levels(uid: int) -> Dictionary:
	return _of[uid].done if _of.has(uid) else {}


func skill(trade: String) -> int:
	var l := 0
	for i in SKILL.size():
		if _jobs[trade] >= SKILL[i]:
			l = i
	return l + 1


func quality(trade: String, budget: int) -> int:
	return mini(skill(trade) + BUDGETS[budget][3], BEST)


static func cost(trade: String, budget: int) -> int:
	return int(TRADES[trade][2] * BUDGETS[budget][1] / 100.0) * 100


func whole(uid: int) -> bool:
	return levels(uid).size() == ORDER.size()


## One to five stars for a finished nganya, none before that.
func stars(uid: int) -> int:
	if not whole(uid):
		return 0
	var sum := 0
	for t: String in ORDER:
		sum += levels(uid)[t]
	return clampi(ceili(sum / 8.0), 1, 5)


## Why this trade cannot start now, or "".
func why_not(uid: int, trade: String, budget: int) -> String:
	var b := of(uid)
	if not b.job.is_empty():
		return "%s is still busy with it." % TRADES[b.job.trade][0]
	var i := ORDER.find(trade)
	if i > 0 and not b.done.has(ORDER[i - 1]):
		return "First the work of %s." % TRADES[ORDER[i - 1]][0]
	if b.done.get(trade, 0) >= quality(trade, budget):
		return "It would not get better than it is."
	return ""


func begin(car: Dictionary, trade: String, budget: int) -> void:
	var b := of(car.uid)
	b.job = {"trade": trade, "left": BUDGETS[budget][2], "quality": quality(trade, budget)}
	b.spent += cost(trade, budget)


## The artisans work while you drive, whichever car that is. Returns what there is to tell.
func after_trip(c: Career) -> Array[String]:
	var out: Array[String] = []
	for car in c.cars:
		if not _of.has(car.uid):
			continue
		var b: Dictionary = _of[car.uid]
		b.party = maxi(0, b.party - 1) if car.uid == c.active else b.party
		if b.job.is_empty():
			continue
		b.job.left -= 1
		if b.job.left > 0:
			continue
		var t: String = b.job.trade
		b.done[t] = b.job.quality
		b.job = {}
		var before := skill(t)
		_jobs[t] += 1
		out.append("%s has finished with %s. %s" % [TRADES[t][0], c.title(car), TRADES[t][3]])
		if t == "paint":
			c.workshop.put_on(car, {"graphic": "skyline"})
			out.append("The new art is under Graphics in the workshop.")
		if skill(t) > before:
			out.append("%s knows you better now, and the next job will be finer." % TRADES[t][0])
		if whole(car.uid) and not b.launched:
			out.append("%s is a nganya! Time to launch it. Look in the garage." % c.title(car))
	return out


## Whether a painted design may be used on this car.
func art(uid: int, id: String) -> bool:
	return not ART.has(id) or levels(uid).get("paint", 0) >= ART[id]


func can_launch(uid: int) -> bool:
	return whole(uid) and not of(uid).launched


func launch(uid: int) -> void:
	of(uid).launched = true
	of(uid).party = LAUNCH_TRIPS


func party(uid: int) -> bool:
	return _of.has(uid) and _of[uid].party > 0


## How many more wait for a finished nganya at each stage.
func crowd(uid: int) -> int:
	return (stars(uid) + 1) / 2 + (3 if party(uid) else 0)


func worth(uid: int) -> float:
	return _of[uid].spent * 0.5 if _of.has(uid) else 0.0


func forget(uid: int) -> void:
	_of.erase(uid)


func save() -> Dictionary:
	var out := {}
	for uid: int in _of:
		out[str(uid)] = _of[uid]
	return {"jobs": _jobs, "cars": out}


static func _whole(v: Variant, most: int) -> int:
	return clampi(int(v), 0, most) if v is float or v is int else 0


func restore(data: Variant, cars: Array[Dictionary]) -> void:
	_of.clear()
	for t: String in ORDER:
		_jobs[t] = _whole(data.jobs.get(t), 9999) if data is Dictionary and data.get("jobs") is Dictionary else 0
	if not data is Dictionary or not data.get("cars") is Dictionary:
		return
	for car in cars:
		var d: Variant = data.cars.get(str(car.uid))
		if not d is Dictionary:
			continue
		var b := of(car.uid)
		for t: String in ORDER:
			var q := _whole(d.done.get(t), BEST) if d.get("done") is Dictionary else 0
			if q == 0:
				break
			b.done[t] = q
		if d.get("job") is Dictionary and d.job.get("trade") in ORDER:
			b.job = {"trade": d.job.trade, "left": maxi(1, _whole(d.job.get("left"), 9)), "quality": maxi(1, _whole(d.job.get("quality"), BEST))}
		b.spent = _whole(d.get("spent"), 9999999)
		b.party = _whole(d.get("party"), LAUNCH_TRIPS)
		b.launched = d.get("launched") == true
