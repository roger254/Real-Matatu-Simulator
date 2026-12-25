class_name TownRadio
extends Node
## A presenter who talks while you drive: the jam you are in, the weather, the day, and your matatu by name.
## Words on the screen with a short jingle. It keeps quiet at stages, where there is enough to read.

const NAME := "Radio Barabara"
const FIRST := 9.0           # seconds into the trip
const GAP := 32.0
const SHOWN := 7.5
const CHAT := [
	"A listener asks if hooting makes a jam move faster. We asked the jam. No comment.",
	"Lost at Pangani: one left shoe, brown. The owner is easy to recognise.",
	"Remember, a seat belt creases your shirt. A windscreen does worse.",
	"Someone sent us a recipe for chapati with no measurements. Just the word enough.",
	"Our reporter took a boda boda to get here early. Our reporter is not here.",
	"If your conductor owes you change, breathe, then ask nicely, then ask his mother.",
	"This hour is brought to you by tea. There is no sponsor. We just like tea.",
]
const RAIN := [
	"It is raining, so half the city has forgotten how to drive. You are the other half.",
	"Rain on the road. That puddle is not a puddle, that is a pothole with a secret.",
]
const EVENING := [
	"Good evening to everybody going home, and patience to everybody who thinks they are.",
	"The sun is going down over the city. Shades off, lights on.",
]
const NIGHT := [
	"Good night to those in bed, and good morning to nurses, watchmen and matatu crews.",
	"It is late. If your eyes are closing, stop at a stage and find some tea.",
]
const MORNING := [
	"Good morning! If you are late, you are in good company.",
	"The tea is hot, the road is long. Let's go to work.",
]
const JAM := [
	"Traffic is standing still near %s. If you are in it, wave. Everybody will think you are friendly.",
	"The jam near %s is so slow that a snail has overtaken it, and hooted.",
	"We hear nothing is moving near %s. Switch off, breathe, buy some njugu.",
]
const FINED := [
	"Police are writing tickets on %s today. Somebody has just helped them practise.",
	"A little bird on %s tells us a driver has met an officer. Drive well, people.",
]

var main: Node
var recent: Array[String] = []     # newest first, for the phone
var _box: Control
var _words: Label
var _show := 0.0
var _next := 0.0
var _said := {}                    # subjects already talked about on this trip
var _used: Array[String] = []      # lines not to repeat for a while


func setup(m: Node) -> void:
	main = m
	main.sfx._make("radio", 0.5, -17.0, func(t: float) -> float:
		var f: float = [659.0, 880.0, 1175.0][mini(2, int(t / 0.11))]
		return sin(TAU * f * t) * exp(-maxf(0.0, t - 0.22) * 11.0) * 0.5 + (randf() - 0.5) * 0.12 * exp(-t * 12.0))
	var card: VBoxContainer = main.hud._card(Vector2(0, 0), Vector2(24, 200), Vector2(300, 0))
	_box = card.get_parent()
	_box.add_to_group("cards")
	main.hud._label(card, 17, Hud.YELLOW).text = NAME
	_words = main.hud._label(card, 19, Color.WHITE)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(272, 0)
	_box.visible = false


## A new trip.
func begin() -> void:
	_said.clear()
	_next = FIRST
	_show = 0.0
	_box.visible = false


func on() -> bool:
	return main.career.story.radio_on and main.radio.station != "off"


func step(dt: float) -> void:
	if main.trip.extras.any(func(x: TripExtra) -> bool: return x.asking()):
		_box.visible = false     # the presenter waits while a passenger is talking
		return
	_show -= dt
	_next -= dt
	_box.visible = on() and _show > 0.0 and main.trip.at_stage < 0
	if not on() or _show > 0.0 or main.trip.at_stage >= 0:
		return
	var urgent := _breaking()
	if urgent != "":
		_say(urgent)
	elif _next <= 0.0:
		_say(_talk())


## News about what is happening to the player right now. Each kind once a trip.
func _breaking() -> String:
	var p: Player = main.player
	if not _said.has("jam") and p.kmh() < 15.0:
		for j: Dictionary in main.jams.jams:
			if p.s > j.at - 110.0 and p.s < j.at:
				_said["jam"] = true
				return _pick(JAM) % main.route.stage_name(mini(main.trip.next_stage, Route.STAGE_S.size() - 1))
	if not _said.has("fined") and not main.rules.caught.is_empty():
		_said["fined"] = true
		return _pick(FINED) % Route.ALL[main.route.id].road
	return ""


## The next thing to say. The day and your matatu come first, small talk after that.
func _talk() -> String:
	var c: Career = main.career
	var event := Story.today()
	if event != "" and not _said.has("day"):
		_said["day"] = true
		return "%s! %s" % [KenyaCalendar.DAYS[event][0], KenyaCalendar.DAYS[event][1]]
	if not _said.has("you"):
		_said["you"] = true
		return _about_you(c)
	if main.weather.raining and not _said.has("rain"):
		_said["rain"] = true
		return _pick(RAIN)
	if not _said.has("hour"):
		_said["hour"] = true
		return _pick(NIGHT if main.night_shift else EVENING if main.is_evening() else MORNING)
	return _pick(CHAT)


static func _about_you(c: Career) -> String:
	var car := c.active_car()
	var title := c.story.titles.shown()
	if car.is_empty():
		return "Greetings to the new driver on the red matatu. Otis says you are good. Otis also says he can sing."
	if title != "":
		return "Big greetings to %s, on the road with the %s!" % [c.title(car), title]
	if c.standing.rep < Standing.TIERS[1][0]:
		return "Some passengers have a word for %s. We can't say it on air. Drive gently, my friend." % c.title(car)
	if c.standing.rep >= Standing.TIERS[3][0]:
		return "If you see %s at your stage, get in. The whole town says so." % c.title(car)
	return "We have just seen %s go by, and it was looking good." % c.title(car)


## A line that has not been heard lately.
func _pick(lines: Array) -> String:
	var fresh := lines.filter(func(l: String) -> bool: return not l in _used)
	if fresh.is_empty():
		_used = _used.filter(func(l: String) -> bool: return not l in lines)
		fresh = lines
	var line: String = fresh[randi() % fresh.size()]
	_used.append(line)
	return line


func _say(text: String) -> void:
	_words.text = text
	_box.size = Vector2(300, 0)
	# Under the money card, whatever that shows today.
	_box.position.y = main.hud._money.get_parent().get_parent().get_rect().end.y + 10.0
	_show = SHOWN
	_next = GAP
	_box.visible = true
	main.sfx.play("radio")
	recent.push_front(text)
	recent.resize(mini(recent.size(), 4))
	main.career.story.heard = recent
