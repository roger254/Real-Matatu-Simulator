class_name Words
extends Translation
## The language of the game: English, or Swahili with matatu slang where people talk.
##
## All code keeps writing English. Labels, buttons and Label3D show their words in the chosen language by themselves,
## and `text` still gives back the English. Only words that are drawn by hand (draw_string), copied or sent to the phone
## need tr("...") or TranslationServer.translate("...").
##
## A new text needs one line in one of the sw_*.gd files here: the English exactly as it stands in the code, then the Swahili.
##   "Seats: %d / %d%s": "Viti: {1} / {2}{3}",
## {1} is whatever the first %s or %d stands for, {2} the second. They may change places or be left out, such as the "s" of a
## plural. What goes in there is translated too when it has a line of its own. Words that stay the same go in sw_same.gd.
## One English word with two meanings: tr("Go", "indicator") in the code, and "indicator|Go": "Nenda" here.
## Texts glued together from whole sentences or lines are taken apart, so each sentence needs only its own line.
## `tools/test.sh words` lists every text that has no Swahili yet. Until then it is shown in English.
##
## Tone: menus, rules and money in plain Swahili. Slang (dere, konda, karao, mathree, doo, beste) only where somebody speaks:
## Otis, passengers, the crew, the radio. Nothing rude, and nothing about drugs or alcohol: the game is rated for everyone.

const NAMES := {"en": "English", "sw": "Kiswahili"}
const FILES := ["career", "drive", "empire", "fun", "journey", "menus", "parts", "road", "shop", "story"]
const STRONG := 7            # a pattern with this many letters of its own is believed before the text is taken apart
const KEPT := 1200           # answers remembered

static var language := "en"
static var asked := true     # false until somebody has chosen, or the phone itself is in Swahili
static var in_tests := false # tests are not asked for a language unless they want to be
static var missed := {}      # what had no Swahili, for the checks
static var listening := false
static var _swahili: Words

var _whole := {}
var _small := {}             # the same in small letters
var _heads := {}             # patterns by the three letters they begin with
var _open: Array[Array] = [] # patterns that begin with something to fill in
var _known := {}
var _left: Array[String] = []      # what stays English in the answer being made
var _line := RegEx.create_from_string("\\n")
var _comma := RegEx.create_from_string("[,:] ")
var _sentence := RegEx.create_from_string("(?<=[.!?])\\s+")
var _letters := RegEx.create_from_string("[A-Za-z]{2}|\\b[a-zA-Z]\\b")


## The language to begin with, when the player has not chosen: that of the phone.
static func usual() -> String:
	return "sw" if OS.get_locale_language() == "sw" and Career.test_path == "" else "en"


static func use(id: String) -> void:
	language = id if NAMES.has(id) else "en"
	if language == "sw" and _swahili == null:
		_swahili = Words.new()
		_swahili.learn()
		TranslationServer.add_translation(_swahili)
	if TranslationServer.get_locale() != language:
		TranslationServer.set_locale(language)


## Two large buttons, before anything else is read. Waits for the answer.
static func ask(screen: Node) -> void:
	var dark := ColorRect.new()
	dark.color = Color(Board.INK, 0.94)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	var over := CanvasLayer.new()
	over.layer = 70
	over.process_mode = Node.PROCESS_MODE_ALWAYS
	screen.add_child(over)
	over.add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.add_child(middle)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	middle.add_child(v)
	var head := CareerUi.text(v, "Chagua lugha  /  Choose your language", 34, Color.WHITE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	v.add_child(row)
	for id: String in ["sw", "en"]:
		var b := CareerUi.button(row, NAMES[id], func() -> void: pick(id), true, 40)
		b.name = id
		b.custom_minimum_size = Vector2(330, 120)
	while not asked:
		await screen.get_tree().process_frame
	over.queue_free()


static func pick(id: String) -> void:
	asked = true
	use(id)
	Help.store()


# ---- Finding the Swahili

func learn() -> void:
	locale = "sw"
	var fills := RegEx.create_from_string("%%|%\\+?0?[0-9]*(?:\\.[0-9])?[sdf]|\\{[a-z_]+\\}")
	for file: String in FILES:
		var words: Dictionary = load("res://scripts/words/sw_%s.gd" % file).WORDS
		for english: String in words:
			_add(english, words[english], fills)
	for same: String in load("res://scripts/words/sw_same.gd").WORDS:
		_add(same, _numbered(same, fills), fills)
	for list: Array in _heads.values() + [_open]:
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])


static func _numbered(text: String, fills: RegEx) -> String:
	var out := ""
	var from := 0
	var n := 0
	for m in fills.search_all(text):
		out += text.substr(from, m.get_start() - from)
		from = m.get_end()
		if m.get_string() == "%%":
			out += "%"
		else:
			n += 1
			out += "{%d}" % n
	return out + text.substr(from)


func _add(english: String, swahili: String, fills: RegEx) -> void:
	if english != english.strip_edges():      # a piece that is glued to another one may also stand by itself
		_add(english.strip_edges(), swahili.strip_edges(), fills)
	_whole[english] = swahili
	var pattern := "(?s)^"
	var parts: Array[String] = [""]
	var from := 0
	for m in fills.search_all(english):
		parts[-1] += english.substr(from, m.get_start() - from)
		from = m.get_end()
		var f := m.get_string()
		if f == "%%":
			parts[-1] += "%"
			continue
		pattern += _plain(parts[-1]) + ("(.*?)" if f.ends_with("s") or f.begins_with("{") else "([-+]?[0-9]+(?:,[0-9]{3})*(?:\\.[0-9]+)?)")
		parts.append("")
	parts[-1] += english.substr(from)
	if parts.size() == 1:
		_whole[parts[0]] = swahili
		if not _small.has(parts[0].to_lower()):
			_small[parts[0].to_lower()] = swahili
		return
	pattern += _plain(parts[-1]) + "$"
	var own := 0
	var longest := ""
	for p in parts:
		for c in p:
			own += int(c.to_lower() != c.to_upper())
		if p.length() > longest.length():
			longest = p
	var rule := [RegEx.create_from_string(pattern), swahili, longest, own]
	if parts[0].length() >= 3:
		var head := parts[0].left(3)
		if not _heads.has(head):
			_heads[head] = []
		_heads[head].append(rule)
	else:
		_open.append(rule)


static func _plain(text: String) -> String:
	var out := ""
	for c in text:
		out += "\\" + c if c in "\\^$.|?*+()[]{}-" else c
	return out


func _get_message(source: StringName, context: StringName) -> StringName:
	if context != &"" and _whole.has("%s|%s" % [context, source]):
		return _whole["%s|%s" % [context, source]]
	var known: Variant = _known.get(source)
	if known != null:
		return known
	var text := String(source)
	_left.clear()
	var found := _find(text)
	if found == "":
		found = text
		_left = [text]
	if listening:
		for part in _left:
			missed[part] = true
	if _known.size() >= KEPT:
		_known.clear()
	_known[source] = StringName(found)
	return _known[source]


## The Swahili, or nothing when there is none.
func _find(text: String, deep := 0) -> String:
	if _letters.search(text) == null:
		return text
	var found := _direct(text, deep)
	if found != "" or deep > 5:
		return found
	var bare := text.strip_edges()
	if bare != text:
		found = _find(bare, deep)
		var at := text.find(bare)
		return "" if found == "" else text.left(at) + found + text.substr(at + bare.length())
	if text.length() > 2 and text.begins_with("\"") and text.ends_with("\""):
		found = _find(text.substr(1, text.length() - 2), deep + 1)
		return "" if found == "" else "\"" + found + "\""
	found = _split(text, deep, true)
	if found == "":
		found = _list(text, deep, true)
	if found == "":
		found = _fill(text, false, deep)
	if found == "":
		found = _split(text, deep, false)
	if found == "":
		found = _list(text, deep, false)
	return found


## Words with a line of their own, in any letters and with a full stop or not, and the sure patterns.
func _direct(text: String, deep: int) -> String:
	if _whole.has(text):
		return _whole[text]
	if _small.has(text.to_lower()):
		var s: String = _small[text.to_lower()]
		if text == text.to_upper():
			return s.to_upper()
		return s.left(1).to_lower() + s.substr(1) if text.left(1) == text.left(1).to_lower() else s
	var found := _fill(text, true, deep)
	if found == "" and text.length() > 3 and text.right(1) in [".", "!"] and not text.ends_with(".."):
		found = _direct(text.left(-1), deep)
		return "" if found == "" else found + text.right(1)
	return found


func _fill(text: String, strong: bool, deep: int) -> String:
	for list: Array in [_heads.get(text.left(3), []), _open]:
		for rule: Array in list:
			if (rule[3] >= STRONG) != strong or not text.contains(rule[2]):
				continue
			var m: RegExMatch = rule[0].search(text)
			if m == null:
				continue
			var before := _left.size()
			var pieces := {}
			var fits := true
			for i in range(1, m.get_group_count() + 1):
				var part := m.get_string(i)
				var were := _left.size()
				var inner := _find(part, deep + 1) if part != "" else ""
				pieces[str(i)] = part if inner == "" else inner
				if inner == "" and part != "":
					# "%s of %s" fits many a sentence, so what is left in English there must at least look like a name.
					fits = fits and (strong or part.length() < 3 or part.left(1) == part.left(1).to_upper())
					_left.append(part)
				# English sentences left in it mean that the pattern has run on into the next one.
				if _left.size() > were and _sentence.search(part) != null:
					fits = false
			if fits:
				return String(rule[1]).format(pieces)
			_left.resize(before)
	return ""


## Lines, then sentences, as many together as have one line in the files. `all` wants the Swahili of every one of them.
func _split(text: String, deep: int, all: bool) -> String:
	var bits: PackedStringArray = []      # sentence, gap, sentence, ...
	var lines := text.contains("\n")
	var from := 0
	for m in (_line if lines else _sentence).search_all(text):
		bits.append(text.substr(from, m.get_start() - from))
		bits.append(m.get_string())
		from = m.get_end()
	bits.append(text.substr(from))
	if bits.size() < 3:
		return ""
	var before := _left.size()
	var out := ""
	var any := false
	var i := 0
	while i < bits.size():
		var s := ""
		var end := bits.size() - 1
		while end > i and s == "":
			if i > 0 or end < bits.size() - 1:
				s = _direct("".join(bits.slice(i, end + 1)), deep + 1)
			if s == "":
				end -= 2
		if s == "" and bits[i] != "":
			s = _find(bits[i], deep + 1)
		if s != "":
			any = true
		elif bits[i] != "":
			if all:
				_left.resize(before)
				return ""
			_left.append(bits[i])
			s = bits[i]
		out += s
		if end + 1 < bits.size():
			out += bits[end + 1]
		i = end + 2
	return out if any else ""


## "Achieng, driver" and "Colour: brown". A name counts as known.
func _list(text: String, deep: int, all: bool) -> String:
	var m := _comma.search(text)
	if m == null:
		return ""
	var before := _left.size()
	var parts: Array[String] = [text.left(m.get_start()), text.substr(m.get_end())]
	var any := false
	for i in 2:
		var s := _find(parts[i], deep + 1)
		if s != "":
			any = true
			parts[i] = s
		if all and (_left.size() > before or s == "" and (i > 0 or parts[i].contains(" ") or m.get_string() != ", ")):
			_left.resize(before)
			return ""
		if s == "":
			_left.append(parts[i])
			before += 1
	return parts[0] + m.get_string() + parts[1] if any else ""
