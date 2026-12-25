class_name Help
## How the player likes the game: steering, braking help, bigger text, colours that everyone can tell apart, vibration.
## These belong to the phone and not to the career, so they are kept in a file of their own.

const STEERING := {"gentle": ["Gentle", 0.7], "normal": ["Normal", 1.0], "quick": ["Quick", 1.35]}
const BIGGER := 1.2
# How long questions wait for an answer, as a multiple of the shortest time, and how long messages stay.
const WAITS := {"short": ["Short", 1.0, 1.0], "normal": ["Normal", 1.8, 1.25], "long": ["Long", 3.6, 2.0], "none": ["No limit", INF, 2.0]}
# How change is given: [name, what it means, share of passengers who pay the exact fare].
const FARES := {"easy": ["Easy", "One tap takes the fare and gives the right change.", 0.4], "normal": ["Normal", "You see what to give back and make it up from notes and coins. It is always exact.", 0.3],
	"hard": ["Hard", "You work out the change yourself, and mistakes count. Pays up to KSh 50 more a shift.", 0.1]}
const CALM := 5.8             # braking that nobody on board complains about, m/s2
const EARLY := 3.0            # the help starts to brake when this much is needed
const NOW := 5.5              # and stops being gentle when this much is
const BUMP_KMH := 28.0
# What each colour turns into: greens become blue, reds become orange, and the two worst jams differ in brightness too.
const SAFE := {"9df5b5": "8fd0ff", "8fe0ae": "8fd0ff", "62bd84": "4aa8f0", "4fdc83": "4ab4ff", "ffb3a8": "ffc27a", "ff9a8f": "ffb35c", "ff8a7e": "ffa54a",
	"ff8f84": "ffa54a", "ff6a5e": "ff9a2e", "ef4b3f": "e8730a", "ff5a4d": "ff7a1a", "ffb03a": "ffe26a", "f08a32": "ffe26a", "e8483c": "d4490c",
	"1f7a45": "0b5fa5", "b3261d": "a34700"}
const SAFE_LIGHTS := {"red": Color(1.0, 0.24, 0.0), "amber": Color(1.0, 0.85, 0.2), "green": Color(0.1, 0.62, 1.0)}

static var steering := "normal"
static var brakes := false
static var big := false
static var safe := false
static var shake := true
static var wait := "normal"
static var fares := "normal"  # how much of the change you work out yourself, from FARES
static var calls := true      # passengers call out while you drive
static var music := true      # behind the menus
static var notice := false    # the phone tells when the crews' earnings are full


static func _path() -> String:
	return "user://help.cfg" if Career.test_path == "" else Career.test_path.replace(".json", "_help.cfg")


static func load_all() -> void:
	var f := ConfigFile.new()
	f.load(_path())           # without a file, everything keeps its first value
	var s: Variant = f.get_value("help", "steering", "normal")
	steering = s if STEERING.has(s) else "normal"
	brakes = _flag(f, "brakes", false)
	big = _flag(f, "big", false)
	safe = _flag(f, "safe", false)
	shake = _flag(f, "shake", true)
	s = f.get_value("help", "wait", "normal")
	wait = s if WAITS.has(s) else "normal"
	# Earlier versions only knew change given for you, or not.
	s = f.get_value("help", "fares", "easy" if _flag(f, "change", false) else "normal")
	fares = s if FARES.has(s) else "normal"
	calls = _flag(f, "calls", true)
	notice = _flag(f, "notice", false)
	music = _flag(f, "music", true)
	s = f.get_value("help", "language", "")
	Words.asked = Words.NAMES.has(s) or Words.usual() == "sw" or (Career.test_path != "" and not Words.in_tests)
	Words.use(s if Words.NAMES.has(s) else Words.usual())


static func _flag(f: ConfigFile, key: String, other: bool) -> bool:
	var v: Variant = f.get_value("help", key, other)
	return v if v is bool else other


static func store() -> void:
	var f := ConfigFile.new()
	for k: String in ["steering", "brakes", "big", "safe", "shake", "wait", "fares", "calls", "notice", "music"]:
		f.set_value("help", k, {"steering": steering, "brakes": brakes, "big": big, "safe": safe, "shake": shake, "wait": wait, "fares": fares, "calls": calls, "notice": notice, "music": music}[k])
	if Words.asked:
		f.set_value("help", "language", Words.language)
	f.save(_path())


static func turn() -> float:
	return STEERING[steering][1]


## Seconds that a question waits. Without a limit this is endless.
static func patience(shortest: float) -> float:
	return shortest * WAITS[wait][1]


## Seconds that a message stays on the screen.
static func reading(usual: float) -> float:
	return usual * WAITS[wait][2]


## The size for words that are drawn straight on a map.
static func size(usual: int) -> int:
	return roundi(usual * BIGGER) if big else usual


## A colour of the game, or its stand-in when the safe colours are on.
static func c(hex: String) -> Color:
	return Color(SAFE.get(hex, hex) if safe else hex)


static func light(colour: String) -> Color:
	return SAFE_LIGHTS[colour] if safe else RoadSigns.COLOURS[colour]


## Makes every text under a node bigger, or puts it back. Where there is a tallest height, it grows only as far as it fits.
## Numbers that are large already, like the speed, stay as they are.
static func grow(node: Control, tallest := 0.0) -> void:
	for k: float in [BIGGER, 1.1, 1.0] if big else [1.0]:
		for t: Control in node.find_children("*", "Control", true, false):
			if not (t is Label or t is Button):
				continue
			if not t.has_meta("text_size"):
				t.set_meta("text_size", t.get_theme_font_size("font_size"))
			if t.get_meta("text_size") >= 50:
				continue
			t.add_theme_font_size_override("font_size", roundi(t.get_meta("text_size") * k))
		if tallest <= 0.0 or not big:
			return
		# Wrapped lines only know their height once they have been laid out.
		await node.get_tree().process_frame
		if not is_instance_valid(node) or node.get_combined_minimum_size().y <= tallest:
			return


## Changes what the driver's thumbs asked for: gentle braking, and braking in time for what lies ahead.
static func assist(p: Player, traffic: Traffic, signs: RoadSigns) -> void:
	p.brake_cap = INF
	if not brakes:
		return
	var need := 0.0
	var nose := p.s + p.length * 0.5
	for c: Dictionary in traffic.cars:
		if c.dir == 1 and c.s > p.s and absf(c.d + c.push - p.d) < (p.width + c.width) * 0.5 + 0.2:
			need = maxf(need, _need(p.speed, maxf(c.v, 0.0), c.s - c.length * 0.5 - nose - 2.0))
	var stop: float = signs.stop_in(nose, 1, p.speed)
	if stop < INF and stop > 0.0:
		need = maxf(need, _need(p.speed, 0.0, stop - 1.0))
	for b in Route.BUMPS:
		if b > p.s and b - p.s < 60.0:
			need = maxf(need, _need(p.speed, BUMP_KMH / 3.6, b - p.s - 1.0))
	if need < NOW:
		p.brake_cap = CALM
	if need > EARLY and p.speed > 0.3:
		p.in_brake = true
	if need > 0.8:
		p.in_gas = false


## The braking that brings the speed down to `to` within `gap` metres.
static func _need(speed: float, to: float, gap: float) -> float:
	if gap < 0.5 and to < 0.5:
		return maxf(1.0, speed * speed / 0.6)      # there: do not creep into it
	return maxf(speed * speed - to * to, 0.0) / (2.0 * maxf(gap, 0.3))
