class_name Hustle
extends RefCounted
## The side job a driver picks before a trip: a way to earn more that also changes how the trip has to be driven.
## Main makes one for the trip when career.hustle is set. Rules only; the choice screen is hustle_ui.gd.

# id -> [title, about, the rule in a few words, base pay]. Pay grows with the route and the size of the car.
const ALL := {
	"express": ["Express, no stops", "A full matatu from the first stage, and everybody goes to the end. Drive past every other stage.", "Next stop: the end", 250],
	"chickens": ["Mama with ten chickens", "She pays well if they arrive calm. Keep comfort at 85% or more until the end.", "Comfort 85% or more", 200],
	"exam": ["Students with an exam", "They must be at the last stage on time. How you get there is your business.", "Last stage on time", 200],
	"market": ["Market day", "Four more people wait at every stage, with sacks on the roof. The matatu is slow to pull away and slow to stop.", "Heavy load", 100],
	"boss": ["The boss's mother rides", "She sits behind you and tells him everything. No fines, no knocks.", "No fines, no knocks", 250],
	"fans": ["Football fans", "They sing, they jump and they tip three times as much. Comfort falls faster.", "Tips x3", 0],
	"cake": ["Wedding cake on the seat", "Three floors of icing. One hard brake, sharp bend or knock and it is on the floor.", "No hard braking or bends", 250],
	"early": ["The stage master's dare", "\"You will never be on time at every stage.\" Prove him wrong.", "On time at every stage", 300],
	"eco": ["Almost out of fuel", "Otis forgot to fill the tank. Stay under 60 km/h all the way.", "Never above 60 km/h", 180],
}
const CALM := 85.0
const SLOW := 60.0

var id := ""
var title := ""
var pay := 0
var lost := false             # a promise that cannot be kept any more
var _said := false


func _init(which: String, unit := 1.0) -> void:
	id = which
	title = ALL[id][0]
	pay = pay_for(id, unit)


static func pay_for(which: String, unit: float) -> int:
	return int(round(ALL[which][3] * unit / 10.0)) * 10


## How much more a trip is worth than the first one: longer routes and bigger cars pay more.
static func unit_for(career: Career) -> float:
	var car := career.active_car()
	var there: Array = Route.ALL[career.route_now()].fare
	var first: Array = Route.ALL[Route.FIRST].fare
	return float(there[0] + there[1] * 2) / (first[0] + first[1] * 2) * (1.0 if car.is_empty() else career.info(car).seats / 14.0)


## Only a working matatu gets offers, and the very first trip has none, so there is less to learn at once.
static func ready(career: Career) -> bool:
	var car := career.active_car()
	return career.trips > 0 and (car.is_empty() or career.is_psv(car))


## Three offers. They stay the same until a trip or shift is done, so going back and forth does not change them.
static func offers(career: Career) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.trips, career.shifts, career.route_now()])
	var left: Array = ALL.keys()
	var out: Array = []
	while out.size() < 3:
		out.append(left.pop_at(rng.randi() % left.size()))
	return out


## Before the trip fills its stages.
func prepare(t: Trip) -> void:
	match id:
		"market":
			t.more_waiting += 4
		"fans":
			t.more_waiting += 2
			t.comfort_factor *= 0.6
			t.tip_times = 3
		"express":
			t.riders = null


## Once the stages are filled.
func start(t: Trip, p: Player) -> void:
	if id == "market":
		p.accel *= 0.78
		p.brake *= 0.88
	elif id == "express":
		for i in range(1, t.waiting.size()):
			for w: Dictionary in t.waiting[i]:
				w.node.queue_free()
			t.waiting[i].clear()
		for h in t.hailers:
			h.node.queue_free()
		t.hailers.clear()
		while t.waiting[0].size() < t.seats:
			t.add_waiting(0)
		for w: Dictionary in t.waiting[0]:
			w.dest = t.last_stage


## Called every moment of the trip. Says so once when the promise is broken.
func step(t: Trip, p: Player) -> void:
	match id:
		"boss":
			lost = t.knocks > 0 or (t.rules != null and not t.rules.caught.is_empty())
		"cake":
			lost = lost or t.knocks > 0 or t.streak.rough
		"early":
			lost = lost or t.next_stage - 1 > t.stages_on_time or t.time_left() < 0.0
		"exam":
			lost = not t.due.is_empty() and t.time > t.due[t.last_stage]
		"eco":
			lost = lost or p.kmh() > SLOW + 1.0
	if lost and not _said:
		_said = true
		t.message.emit({"boss": "Mama saw that. No bonus!", "cake": "The cake! It's on the floor", "early": "Late. The stage master laughs",
			"exam": "The exam has started without them", "eco": "Too fast. The fuel is going!"}.get(id, "That job is lost"), false)
		t.sound.emit("lose")


## The short line on the driving screen.
func line(t: Trip) -> String:
	if lost:
		return "Job lost"
	match id:
		"chickens":
			return "Chickens: %s" % ("calm" if t.comfort >= CALM else "in a panic!")
	return ALL[id][2]


func good(t: Trip) -> bool:
	return not lost and (id != "chickens" or t.comfort >= CALM)


## What the job paid when the trip is over, as a line for the bill.
func bill(t: Trip) -> Array:
	return [title, pay if good(t) else 0]
