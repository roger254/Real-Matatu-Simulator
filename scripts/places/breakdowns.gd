class_name Breakdowns
extends Place
## A worn car can break down on the way. You crawl to the side and fix it yourself, pay a mechanic,
## or let a crew you once helped do it. A car under SAFE wear never breaks down.

const SAFE := 30.0
const MOST := 0.55           # the chance on a trip in a car that is worn out
const CRAWL := 3.0           # metres a second, just enough to reach the side
const MECHANIC := 400
const WAIT := 25.0           # seconds a mechanic takes
const FRIENDS := 8.0
const WORDS := {"tyre": "A tyre is flat", "engine": "The engine is too hot", "exhaust": "The exhaust has come loose"}

var broken := ""
var _at := -1.0
var _game: RepairGame


static func chance(wear: float) -> float:
	return clampf((wear - SAFE) / (100.0 - SAFE), 0.0, 1.0) * MOST


func begin(fresh: bool) -> void:
	if not fresh:
		return
	broken = ""
	_at = -1.0
	var car := hub.career.active_car()
	if not car.is_empty() and randf() < chance(car.wear):
		_at = lerpf(Route.STAGE_S[0] + 60.0, Route.STAGE_S[-1] - 120.0, randf())


func step(_dt: float) -> void:
	var p: Player = hub.main.player
	if _at > 0.0 and p.s > _at + 80.0:
		_at = -1.0               # a trip carried on from further along
	if _at > 0.0 and broken == "" and p.s > _at and not Route.near_stage(p.s, 20.0):
		fail(WORDS.keys().pick_random())
	if broken != "":
		p.speed = clampf(p.speed, -CRAWL, maxf(CRAWL, p.speed - 0.12))


func fail(what: String) -> void:
	_at = -1.0
	broken = what
	hub.main.sfx.play("crash")
	hub.say("%s! Pull over and stop" % WORDS[what], false)


func offer() -> Dictionary:
	if broken == "":
		return {}
	var p: Player = hub.main.player
	if p.kmh() > 1.5 or p.d > (-1.0 if Route.on_back(p.s) else -4.5):
		return {"text": "%s. Pull over to the left and stop." % WORDS[broken], "buttons": [], "act": Callable()}
	var friends: bool = hub.help.favours > 0
	return {"text": "%s. %s" % [WORDS[broken], "A crew you helped is near." if friends else "A mechanic asks KSh %d." % MECHANIC],
		"buttons": ["Fix it", "Call them" if friends else "Pay him"], "act": func(i: int) -> void:
			if i == 0:
				_fix()
			elif friends:
				hub.help.favours -= 1
				_mended(FRIENDS, "Your friends fixed it for nothing")
				hub.save()
			elif hub.pay(MECHANIC):
				_mended(WAIT, "The mechanic is done")
				hub.save()}


func _mended(seconds: float, words: String) -> void:
	broken = ""
	hub.main.trip.time += seconds
	hub.main.sfx.play("win")
	hub.say(words)


## The game stands still while you work, and the seconds you took are added to the trip.
func _fix() -> void:
	var m := hub.main
	m._paused_from = m.state
	m.state = m.PAUSED
	m.sfx.engine(false)
	m.hud.show_game(false)
	m.hud._panel.visible = false
	_game = RepairGame.new()
	hub.add_child(_game)
	_game.sound.connect(m.sfx.play)
	_game.done.connect(func(mistakes: int, seconds: float) -> void:
		_game.queue_free()
		m._panel_pressed()
		_mended(seconds, "Fixed! Twende" if mistakes == 0 else "Fixed, with a few scratches")
		if mistakes > 2 and not hub.career.active_car().is_empty():
			hub.career.active_car().wear = minf(100.0, hub.career.active_car().wear + 2.0))
	_game.start(broken)
