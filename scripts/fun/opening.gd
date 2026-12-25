class_name Opening
extends RefCounted
## The first minute of a new career: a dream of driving Dhahabu, the nganya everybody knows, on the evening highway.
## Then the alarm rings on Otis's couch. It teaches the pedals and shows what all the saving is for.

const CAR := "dhahabu"
const LENGTH := 60.0
const START_SPEED := 14.0
# [second, words]
const WORDS := [
	[0.6, "Hold the big triangle. She flies!"],
	[7.0, "The arrows steer. Overtake them all"],
	[15.0, "This is Dhahabu, the nganya everybody knows"],
	[24.0, "Tap the horn. Let Thika Road hear you"],
	[33.0, "The note button changes the music"],
	[42.0, "They are filming you from the bridge!"],
	[52.0, "What is that ringing?"],
]

static var in_tests := false  # tests open on the menu unless they ask for this

var time := 0.0
var _next := 0


## Once, for somebody who has never played.
static func due(c: Career) -> bool:
	return not c.opened and c.trips + c.shifts == 0 and not c.licensed and (Career.test_path == "" or in_tests)


## The road, before the car stands on it.
static func road() -> Route:
	return Route.new(true, Route.FIRST)


func start(trip: Trip, p: Player) -> void:
	trip.last_stage = 99
	p.turn_into(p.route, Route.HIGHWAY[0] + 30.0)
	p.speed = START_SPEED


## True when it is time to wake up.
func step(dt: float, hud: Hud, p: Player) -> bool:
	time += dt
	if _next < WORDS.size() and time >= WORDS[_next][0]:
		hud.say(WORDS[_next][1], true)
		hud._msg_time = 5.0
		_next += 1
	return time >= LENGTH or p.s > Route.LENGTH - 130.0


func refresh(hud: Hud) -> void:
	hud._money.text = "Dhahabu"
	hud._target.text = "Black, gold and famous"
	hud._seats.text = "Fourteen seats, zero shame"
	hud._smooth.visible = false
	hud._comfort_row.visible = false
	hud._next.text = "Thika Road, tonight"
