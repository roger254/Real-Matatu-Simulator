class_name Quality
extends Node
## How rich the picture is. Left on automatic, the game guesses from the phone, watches how smoothly it drives,
## and goes down a step at once when it stutters. After a smooth trip it tries one step up.
## Kept in a file of its own, because it belongs to the phone and not to the career.

const LEVELS := ["low", "medium", "high", "ultra"]
const NAMES := {"auto": "Automatic", "low": "Low", "medium": "Medium", "high": "High", "ultra": "Ultra"}
# lines: most lines of the 3D picture; words and buttons are always drawn sharp. blur: smooth edges. shadow: [size, metres, splits, softness, bias: more where each dot of shadow is larger, or the road gets a pattern].
# lod: larger draws distant models simpler. far: how far people, trees and parked cars are drawn, times the usual. plain: the simple street surface.
const LOOK := {
	"low": {"lines": 540, "msaa": 0, "shadow": [], "lod": 6.0, "far": 0.6, "sharp": 0, "plain": true, "rain": 1, "lamps": 2, "close": 25.0, "map": 4},
	"medium": {"lines": 720, "msaa": 1, "shadow": [1024, 50.0, 1, 1, 0.3], "lod": 3.5, "far": 0.85, "sharp": 1, "plain": false, "rain": 2, "lamps": 4, "close": 40.0, "map": 3},
	"high": {"lines": 1080, "msaa": 1, "shadow": [2048, 95.0, 2, 2, 0.3], "lod": 2.5, "far": 1.0, "sharp": 2, "plain": false, "rain": 2, "lamps": 4, "close": 45.0, "map": 2},
	"ultra": {"lines": 1440, "msaa": 2, "shadow": [4096, 120.0, 2, 3, 0.2], "lod": 1.5, "far": 1.4, "sharp": 4, "plain": false, "rain": 2, "lamps": 4, "close": 60.0, "map": 2},
}
# What automatic chooses from, weakest first: [level, share of the lines, most pictures a second].
# The game moves 60 times a second, so more pictures than that would only cost battery and heat.
const STEPS := [["low", 0.8, 30], ["low", 0.8, 60], ["low", 1.0, 60], ["medium", 0.8, 60], ["medium", 1.0, 60], ["high", 0.8, 60], ["high", 1.0, 60], ["ultra", 0.8, 60], ["ultra", 1.0, 60]]
const SLOW := 1.0 / 38.0      # a longer wait than this between pictures is not smooth
const HITCH := 0.25           # a single wait this long is the game loading, not a slow phone
const WINDOW := 3.0           # seconds of driving that are judged together
const SETTLE := 4.0           # seconds after a start or a change that do not count
const PROOF := 60.0           # smooth seconds before a higher step is tried
const PATIENCE := 10          # smooth trips at the limit before the step above it gets another chance

static var mode := "auto"
static var step := -1         # place in STEPS, -1 before the first start
static var limit := 8         # the highest step this phone has not failed at
static var show_rate := false

var main: Node
var watch := true             # off for the test driver
var look: Dictionary = LOOK.medium
var _good := 0.0
var _time := 0.0
var _frames := 0
var _settle := SETTLE
var _calm := 0
var _stuck := 0               # long waits in a row
var _failed := false          # it stuttered since the last trip began
var _label: Label
var _rate := [0.0, 0]
var _driving := false


static func _path() -> String:
	return "user://picture.cfg" if Career.test_path == "" else Career.test_path.replace(".json", "_picture.cfg")


func setup(m: Node) -> void:
	main = m
	var f := ConfigFile.new()
	f.load(_path())
	var s: Variant = f.get_value("picture", "mode", "auto")
	mode = s if s is String and NAMES.has(s) else "auto"
	step = _whole(f, "step", -1, -1)
	limit = _whole(f, "limit", STEPS.size() - 1, 0)
	show_rate = f.get_value("picture", "rate", false) is bool and f.get_value("picture", "rate", false)
	if step < 0:
		step = guess(RenderingServer.get_video_adapter_name(), int(OS.get_memory_info().get("physical", 0)), OS.get_processor_count()) if OS.has_feature("mobile") else 4 if OS.has_feature("web") else 8
		limit = maxi(limit, step)
	elif f.get_value("picture", "driving", false) is bool and f.get_value("picture", "driving", false) and mode == "auto":
		# The last drive never ended: the phone may have run out of memory. Ask less of it.
		step = maxi(1, step - 1)
		limit = maxi(1, step)
	step = mini(step, limit)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 17)
	_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_label.offset_left = 24.0
	_label.offset_top = -26.0
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_label)
	get_tree().root.size_changed.connect(_lines)
	apply()
	store()


static func _whole(f: ConfigFile, key: String, other: int, low: int) -> int:
	var v: Variant = f.get_value("picture", key, other)
	return clampi(v, low, STEPS.size() - 1) if v is int else other


func store() -> void:
	if not watch:
		return
	var f := ConfigFile.new()
	for k: String in ["mode", "step", "limit"]:
		f.set_value("picture", k, {"mode": mode, "step": step, "limit": limit}[k])
	f.set_value("picture", "rate", show_rate)
	f.set_value("picture", "driving", _driving)
	f.save(_path())


## A first step from what the phone says about itself. The drive soon shows whether it was right.
static func guess(chip: String, memory: int, cores: int) -> int:
	var c := chip.to_lower()
	var n := 0
	var found := RegEx.create_from_string("(?:adreno[^0-9]*|mali-[tg]|xclipse |immortalis-g)([0-9]+)").search(c)
	if found:
		n = int(found.get_string(1))
	var s := 3
	if c.contains("adreno"):
		s = 1 if n < 600 else 2 if n < 615 else 4 if n < 640 or n == 710 else 6 if n < 730 else 8
		if n == 702:
			s = 2
	elif c.contains("immortalis"):
		s = 8
	elif c.contains("xclipse"):
		s = 4 if n < 540 else 6
	elif c.contains("mali-t") or c.contains("mali-4"):
		s = 1
	elif c.contains("mali"):
		s = 1 if n < 52 else 2 if n in [52, 310] else 3 if n in [57, 68] else 4 if n in [71, 72, 76, 510, 610] else 6 if n in [77, 78, 615] else 7 if n >= 700 else 4
	elif c.contains("powervr"):
		s = 1 if c.contains(" ge") or c.contains(" sgx") else 3
	# Phones sold as 2, 3 and 4 GB report a little less.
	var gb := memory / 1073741824.0
	if memory > 0:
		s = mini(s, 1 if gb < 2.2 else 2 if gb < 3.2 else 4 if gb < 4.2 else 8)
	return mini(s, 2) if cores > 0 and cores < 8 else s


func level() -> String:
	return STEPS[step][0] if mode == "auto" else mode


func pick(what: String) -> void:
	mode = what
	_restart()
	apply()
	store()


func shadows() -> bool:
	return not look.shadow.is_empty()


## Puts the level to work. Runs again after every new world, which brings new things to draw.
func apply() -> void:
	look = LOOK[level()]
	var view := get_viewport()
	Engine.max_fps = STEPS[step][2] if mode == "auto" else 60
	view.msaa_3d = look.msaa
	view.mesh_lod_threshold = look.lod
	view.anisotropic_filtering_level = look.sharp
	_lines()
	main.sun.shadow_enabled = shadows() and not main.night.on
	if shadows():
		RenderingServer.directional_shadow_atlas_set_size(look.shadow[0], true)
		RenderingServer.directional_soft_shadow_filter_set_quality(look.shadow[3])
		main.sun.shadow_bias = look.shadow[4]
		main.sun.directional_shadow_max_distance = look.shadow[1]
		main.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if look.shadow[2] == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	dress()


## The window decides how many lines there are to begin with.
func _lines() -> void:
	var tall := float(mini(get_window().size.x, get_window().size.y))
	var most: float = look.lines * (STEPS[step][1] if mode == "auto" else 1.0)
	get_viewport().scaling_3d_scale = clampf(most / maxf(tall, 1.0), 0.25, 1.0)


## Everything in the world that depends on the level: how far things are drawn, and how rich surfaces are.
func dress() -> void:
	if main.world:
		for n: GeometryInstance3D in main.world.find_children("*", "GeometryInstance3D", true, false):
			if n.visibility_range_end > 0.0 or n.has_meta("far"):
				if not n.has_meta("far"):
					n.set_meta("far", n.visibility_range_end)
				n.visibility_range_end = n.get_meta("far") * look.far
		for n in main.world.get_children():
			if n is StreetSet:
				n.simple(look.plain)
			elif n is Walkers:
				n.close = look.close
	if main.mini:
		main.mini.every = look.map
	for m: Material in Mats._cache.values() + Vehicles._mats.values():
		if m is StandardMaterial3D:
			_surface(m, look.plain)


## The simple version leaves out relief and varnish, which cost the most for each dot on the screen.
static func _surface(m: StandardMaterial3D, plain: bool) -> void:
	if plain == m.has_meta("rich"):
		return
	if plain:
		m.set_meta("rich", [m.normal_enabled, m.clearcoat_enabled])
		m.normal_enabled = false
		m.clearcoat_enabled = false
	else:
		m.normal_enabled = m.get_meta("rich")[0]
		m.clearcoat_enabled = m.get_meta("rich")[1]
		m.remove_meta("rich")


## A new trip: the moment to try something better, while the screen is dark or on the menu.
func begin() -> void:
	if mode == "auto" and watch:
		if _good >= PROOF and not _failed:
			if step < limit:
				step += 1
				apply()
				store()
			else:
				_calm += 1
				if _calm >= PATIENCE and limit < STEPS.size() - 1:
					_calm = 0
					limit += 1
		if _good >= PROOF or _failed:
			_good = 0.0
			_failed = false
	_restart()


func _restart() -> void:
	_time = 0.0
	_frames = 0
	_settle = SETTLE


## Notes whether a drive is going on, so that the next start knows when one ended badly.
func driving(on: bool) -> void:
	if on != _driving:
		_driving = on
		store()


func _process(dt: float) -> void:
	var on: bool = main.state in [main.DRIVING, main.CONDUCTING]
	driving(on)
	if show_rate:
		_rate[0] += dt
		_rate[1] += 1
		if _rate[0] >= 0.5:
			_label.text = "%d pictures a second, %s %d" % [roundi(_rate[1] / _rate[0]), NAMES[level()], roundi(get_viewport().scaling_3d_scale * mini(get_window().size.x, get_window().size.y))]
			_rate = [0.0, 0]
	_label.visible = show_rate
	if on and watch and mode == "auto":
		judge(dt)


## Counts the time between pictures, and goes down a step when a few seconds of it were not smooth.
func judge(dt: float) -> void:
	if dt > HITCH:
		_restart()
		# One is a pause, but a row of them is a phone that cannot keep up at all.
		_stuck += 1
		if _stuck >= 6:
			_stuck = 0
			_down()
		return
	_stuck = 0
	if _settle > 0.0:
		_settle -= dt
		return
	_time += dt
	_frames += 1
	if _time < WINDOW:
		return
	var each := _time / _frames
	_time = 0.0
	_frames = 0
	if each <= (SLOW if Engine.max_fps > 30 else 1.0 / 27.0):
		_good += WINDOW
	else:
		_down()


func _down() -> void:
	if step == 0:
		return
	step -= 1
	limit = step
	_failed = true
	_good = 0.0
	_calm = 0
	_settle = SETTLE
	apply()
	store()
