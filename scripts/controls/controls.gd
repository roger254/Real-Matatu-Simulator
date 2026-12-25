class_name Controls
## How the player steers, where the buttons on the screen are, and which keys and controller buttons do what.
## Kept in a file of its own, because it belongs to the phone and not to the career.

const WAYS := {"arrows": "Arrows", "wheel": "Wheel", "tilt": "Tilt the phone"}
# The buttons that can be moved, and what they are called. "more" and "round" are never there at once and share a place.
const PADS := {"left": "Left", "right": "Right", "wheel": "Wheel", "gas": "Go", "brake": "Brake", "hand": "Hand brake", "horn": "Horn", "camera": "View",
	"radio": "Music", "engine": "Engine", "pause": "Menu", "more": "Extra", "signal_l": "Left indicator", "signal_r": "Right indicator"}
const LOW := ["left", "right", "wheel", "gas", "brake", "hand", "horn", "more"]     # what changes sides
const SMALLEST := 0.7         # times the normal size
const LARGEST := 1.5
const LEAST := 64.0           # no button gets smaller than this, on a screen 720 high
const FAINTEST := 0.35
const MENU_FAINTEST := 0.8    # the Menu button is always easy to see
const EDGE := 6.0

# What can be put on a key or a controller button: [name, key, controller button]
const ACTIONS := {
	"left": ["Steer left", KEY_A, JOY_BUTTON_DPAD_LEFT],
	"right": ["Steer right", KEY_D, JOY_BUTTON_DPAD_RIGHT],
	"gas": ["Go", KEY_W, AXIS + JOY_AXIS_TRIGGER_RIGHT * 2],
	"brake": ["Brake", KEY_S, AXIS + JOY_AXIS_TRIGGER_LEFT * 2],
	"hand": ["Hand brake", KEY_SPACE, JOY_BUTTON_B],
	"engine": ["Engine on and off", KEY_I, JOY_BUTTON_LEFT_STICK],
	"horn": ["Horn", KEY_H, JOY_BUTTON_A],
	"camera": ["Change the view", KEY_C, JOY_BUTTON_Y],
	"radio": ["Change the music", KEY_R, JOY_BUTTON_X],
	"more": ["Let one stand, turn round", KEY_E, JOY_BUTTON_DPAD_UP],
	"map": ["Map", KEY_M, JOY_BUTTON_BACK],
	"pause": ["Menu", KEY_P, JOY_BUTTON_START],
	"signal_l": ["Left indicator", KEY_Z, JOY_BUTTON_LEFT_SHOULDER],
	"signal_r": ["Right indicator", KEY_X, JOY_BUTTON_RIGHT_SHOULDER],
}
# Files from before the indicators don't have these. When their usual button is taken there, they get the first free one.
const LATER := ["signal_l", "signal_r"]
const FREE := {1: [KEY_Z, KEY_X, KEY_N, KEY_B, KEY_COMMA, KEY_PERIOD, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7],
	2: [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_B, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]}
const AXIS := 100             # a stick or trigger is this, plus twice its number, plus one when it is pushed the negative way
# These always work as well, unless the player gives them another job.
const SPARE := {"left": KEY_LEFT, "right": KEY_RIGHT, "gas": KEY_UP, "brake": KEY_DOWN, "pause": KEY_ESCAPE}
const BUTTON_NAMES := {JOY_BUTTON_A: "A (cross)", JOY_BUTTON_B: "B (circle)", JOY_BUTTON_X: "X (square)", JOY_BUTTON_Y: "Y (triangle)",
	JOY_BUTTON_BACK: "Select", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "Left stick press",
	JOY_BUTTON_RIGHT_STICK: "Right stick press", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_DPAD_UP: "Pad up",
	JOY_BUTTON_DPAD_DOWN: "Pad down", JOY_BUTTON_DPAD_LEFT: "Pad left", JOY_BUTTON_DPAD_RIGHT: "Pad right"}
const AXIS_NAMES := {JOY_AXIS_LEFT_X: ["Left stick right", "Left stick left"], JOY_AXIS_LEFT_Y: ["Left stick down", "Left stick up"],
	JOY_AXIS_RIGHT_X: ["Right stick right", "Right stick left"], JOY_AXIS_RIGHT_Y: ["Right stick down", "Right stick up"],
	JOY_AXIS_TRIGGER_LEFT: ["L2", "L2"], JOY_AXIS_TRIGGER_RIGHT: ["R2", "R2"]}

static var way := "arrows"
static var strength := 1.0    # how clearly the buttons show
static var pads := {}         # id -> [middle across 0..1, middle down 0..1, size]; only what the player moved
static var keys := {}         # action -> key
static var joy := {}          # action -> controller button
static var _over := {}        # sticks and triggers that are pushed, so each push counts once


static func _path() -> String:
	return "user://controls.cfg" if Career.test_path == "" else Career.test_path.replace(".json", "_controls.cfg")


static func load_all() -> void:
	var f := ConfigFile.new()
	f.load(_path())           # without a file, or with a broken one, everything keeps its first value
	var v: Variant = f.get_value("steer", "way", "arrows")
	way = v if v is String and WAYS.has(v) else "arrows"
	Tilt.middle = _number(f, "steer", "middle", 0.0, -60.0, 60.0)
	Tilt.full = _number(f, "steer", "full", Tilt.FULL, Tilt.FULL_RANGE.x, Tilt.FULL_RANGE.y)
	Tilt.dead = _number(f, "steer", "dead", Tilt.DEAD, Tilt.DEAD_RANGE.x, Tilt.DEAD_RANGE.y)
	Tilt.reverse = f.get_value("steer", "reverse", false) is bool and f.get_value("steer", "reverse", false)
	strength = _number(f, "buttons", "strength", 1.0, FAINTEST, 1.0)
	pads = {}
	for id: String in PADS:
		v = f.get_value("buttons", id, [])
		if v is Array and v.size() == 3 and v.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n)):
			pads[id] = [clampf(v[0], 0.0, 1.0), clampf(v[1], 0.0, 1.0), clampf(v[2], SMALLEST, LARGEST)]
	keys = _bindings(f, "keys", 1)
	joy = _bindings(f, "controller", 2)


static func _number(f: ConfigFile, part: String, key: String, other: float, least: float, most: float) -> float:
	var v: Variant = f.get_value(part, key, other)
	return clampf(v, least, most) if (v is float or v is int) and is_finite(v) else other


## A file that leaves an action without a button, or gives one button two jobs, is not used.
static func _bindings(f: ConfigFile, part: String, column: int) -> Dictionary:
	var out := {}
	for a: String in ACTIONS:
		var v: Variant = f.get_value(part, a, ACTIONS[a][column])
		if a in LATER and not f.has_section_key(part, a) and out.values().has(v):
			v = FREE[column].filter(func(n: int) -> bool: return not out.values().has(n)).front()
		if not v is int or v < 0 or out.values().has(v):
			return first(column)
		out[a] = v
	return out


static func first(column: int) -> Dictionary:
	var out := {}
	for a: String in ACTIONS:
		out[a] = ACTIONS[a][column]
	return out


static func store() -> void:
	var f := ConfigFile.new()
	f.set_value("steer", "way", way)
	f.set_value("steer", "middle", Tilt.middle)
	f.set_value("steer", "full", Tilt.full)
	f.set_value("steer", "dead", Tilt.dead)
	f.set_value("steer", "reverse", Tilt.reverse)
	f.set_value("buttons", "strength", strength)
	for id: String in pads:
		f.set_value("buttons", id, pads[id])
	for a: String in ACTIONS:
		f.set_value("keys", a, keys[a])
		f.set_value("controller", a, joy[a])
	f.save(_path())


## The way that works right now. Without a reading from the phone the arrows come back, so nobody is left without a wheel.
static func working() -> String:
	return "arrows" if way == "tilt" and not Tilt.works() else way


static func shows(pad: String) -> bool:
	return working() == ("wheel" if pad == "wheel" else "arrows") if pad in ["left", "right", "wheel"] else true


static func seen(pad: String) -> float:
	return maxf(strength, MENU_FAINTEST) if pad == "pause" else strength


# ---- Keys and controllers

## Gives a key or a button to an action. When another action had it, that one gets the old one, so nothing is left without.
## Returns the action that changed too, or nothing.
static func bind(action: String, code: int, controller: bool) -> String:
	var all := joy if controller else keys
	var other := ""
	for a: String in all:
		if a != action and all[a] == code:
			other = a
			all[a] = all[action]
	all[action] = code
	return other


static func key_held(action: String) -> bool:
	return Input.is_physical_key_pressed(keys[action]) or (SPARE.has(action) and not keys.values().has(SPARE[action]) and Input.is_physical_key_pressed(SPARE[action]))


## How far a controller button, stick or trigger is pushed, 0 to 1. Any connected controller counts.
static func pushed(action: String) -> float:
	var code: int = joy[action]
	var most := 0.0
	for pad in Input.get_connected_joypads():
		if code < AXIS:
			most = maxf(most, 1.0 if Input.is_joy_button_pressed(pad, code) else 0.0)
		else:
			most = maxf(most, Input.get_joy_axis(pad, (code - AXIS) / 2) * (-1.0 if code % 2 == 1 else 1.0))
	return most if most > 0.12 else 0.0


## The left stick steers unless one of its directions has another job.
static func stick() -> float:
	var x := 0.0
	for code: int in [AXIS + JOY_AXIS_LEFT_X * 2, AXIS + JOY_AXIS_LEFT_X * 2 + 1]:
		if joy.values().has(code):
			return 0.0
	for pad in Input.get_connected_joypads():
		var v := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		if absf(v) > absf(x):
			x = v
	return signf(x) * smoothstep(0.12, 1.0, absf(x))


## Which action a press belongs to, or nothing.
static func action_of(e: InputEvent) -> String:
	if e is InputEventKey:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		for a: String in keys:
			if keys[a] == code:
				return a
		var spare: Variant = SPARE.find_key(code)
		return spare if spare != null else ""
	if e is InputEventJoypadMotion:
		var stick := Vector2i(e.device, e.axis)
		if absf(e.axis_value) < 0.35:
			_over.erase(stick)
		if absf(e.axis_value) < 0.5 or _over.has(stick):
			return ""
		_over[stick] = true
	var pressed := code_of(e, 0.5)
	for a: String in joy:
		if pressed >= 0 and joy[a] == pressed:
			return a
	return ""


## The number of a controller button or a stick that is pushed far enough, or -1.
static func code_of(e: InputEvent, far := 0.65) -> int:
	if e is InputEventJoypadButton and e.pressed:
		return e.button_index
	if e is InputEventJoypadMotion and absf(e.axis_value) >= far:
		return AXIS + e.axis * 2 + (1 if e.axis_value < 0.0 else 0)
	return -1


static func key_name(code: int) -> String:
	var shown := DisplayServer.keyboard_get_keycode_from_physical(code) if DisplayServer.get_name() != "headless" and not OS.has_feature("mobile") else code
	return OS.get_keycode_string(shown if shown != 0 else code)


static func joy_name(code: int) -> String:
	if code < AXIS:
		return BUTTON_NAMES.get(code, "Button %d" % code)
	return AXIS_NAMES[(code - AXIS) / 2][(code - AXIS) % 2] if AXIS_NAMES.has((code - AXIS) / 2) else "Stick %d" % ((code - AXIS) / 2)


# ---- The buttons on the screen

## Where a button goes on a screen of this size, always whole and inside it.
static func rect(id: String, usual: Rect2, area: Vector2) -> Rect2:
	var p: Variant = pads.get("more" if id == "round" else id)
	var side: float = usual.size.x if p == null else clampf(usual.size.x * p[2], minf(LEAST, usual.size.x), usual.size.x * LARGEST)
	var middle := usual.get_center() if p == null else Vector2(p[0], p[1]) * area
	var half := Vector2(side, side) * 0.5
	var room := half + Vector2(EDGE, EDGE)
	if p != null:
		middle = middle.clamp(room, (area - room).max(room))
	return Rect2(middle - half, half * 2.0)


## Two buttons are too close when a thumb on one could press the other.
static func too_close(a: Rect2, b: Rect2) -> bool:
	return a.get_center().distance_to(b.get_center()) < (a.size.x + b.size.x) * 0.5 - 2.0
