class_name Loading
extends CanvasLayer
## Covers the screen while a road is built: where you are going, a tip, and a yellow stripe that shows how far it is.
## The first time it shows the name of the game instead, over the same picture that the phone shows before the game runs.

## One is shown each time. All of them are rules of the game, so change them together.
const TIPS: Array[String] = [
	"Brake early before a stage. Passengers tip a driver they don't feel.",
	"Reach a stage on time and you are paid extra for it.",
	"Several smooth stops in a row raise your pay for smooth driving.",
	"People for another road pay more, but each one costs you reputation.",
	"A good reputation brings cheaper vehicles and passengers who board faster.",
	"The speed limit is 50 in town and 80 on the highway. The police know it too.",
	"Rain hides the potholes, and wet ones damage your matatu.",
	"Look at the mini map: orange and red mean a jam ahead.",
	"A back road is rough, but it can be quicker than standing in a jam.",
	"Ten clean trips in a row wipe your demerit points.",
	"A worn matatu pulls worse. Repair it before it breaks down.",
	"Some cars are never for sale. Keep your eyes on the roadside.",
	"Steer by tilting the phone or with a wheel: see Controls in the settings.",
	"Stop at a stage to get its sticker for the back of your car.",
	"Pay your crew fairly, or they leave for another boss.",
	"Your radio station matters: play what this hour's passengers like.",
]
const HIGH := 28.0

static var _next := -1

var part := 0.0
var _root: Control
var _stripe: ColorRect
var _words: Label
var _percent: Label
var _first := false


func _init(first := false) -> void:
	_first = first
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)                 # it also takes every touch meanwhile
	visible = false
	if _first:
		_name_of_the_game()


func _clear() -> void:
	for n in _root.get_children():
		_root.remove_child(n)
		n.queue_free()
	_root.modulate.a = 1.0
	part = 0.0


func _fill(col: Color, from: float, to: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.anchor_top = from
	r.anchor_right = 1.0
	r.anchor_bottom = to
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)
	return r


func _picture(file: String, mode: TextureRect.StretchMode) -> void:
	var t := TextureRect.new()
	t.texture = load(file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = mode
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(t)


## The yellow stripe of every matatu fills behind the name while the game gets ready.
func _name_of_the_game() -> void:
	_clear()
	visible = true
	_fill(Board.INK, 0.0, 1.0)
	for i in 2:
		var s := _fill(Color(Board.YELLOW, 0.16) if i == 0 else Board.YELLOW, 0.0, 0.0)
		s.anchor_top = 0.5
		s.anchor_bottom = 0.5
		s.offset_top = 34.0
		s.offset_bottom = 74.0
		_stripe = s
	_stripe.anchor_right = 0.0
	_picture("res://assets/ui/boot.png", TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	_words = Board.words(_root, "", 22, Board.SOFT)
	_percent = null
	_words.anchor_right = 1.0
	_words.anchor_top = 1.0
	_words.anchor_bottom = 1.0
	_words.offset_top = -150.0
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var by := Board.words(_root, "theAngryBot254", 20, Board.DIM)
	by.anchor_right = 1.0
	by.anchor_top = 1.0
	by.anchor_bottom = 1.0
	by.offset_top = -62.0
	by.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Before a drive. kind is the work that was picked, see start_work in main.
func open(c: Career, kind: String) -> void:
	_clear()
	visible = true
	var road: String = Route.FIRST if kind == "conduct" else c.route_now()
	var back := kind != "conduct" and c.way_back(road)
	_picture("res://assets/ui/loading_%s.jpg" % ("night" if kind == "night" else "day"), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	var low := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(Board.INK, 0.0), Color(Board.INK, 0.94)])
	g.fill_to = Vector2(0, 1)
	g.width = 4
	g.height = 64
	low.texture = g
	low.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	low.anchor_top = 0.5
	low.anchor_right = 1.0
	low.anchor_bottom = 1.0
	_root.add_child(low)
	var strip := _fill(Board.INK, 1.0, 1.0)
	strip.offset_top = -HIGH
	_stripe = _fill(Board.YELLOW, 1.0, 1.0)
	_stripe.offset_top = -HIGH
	_stripe.anchor_right = 0.0
	var room := Board.notch(_root)
	var side := maxf(44.0, room.x + 14.0)
	var stages: Array = Array(Route.ALL[road].names).duplicate()
	if back:
		stages.reverse()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Board.plate(12.0, 8))
	pc.offset_left = side
	pc.offset_top = 36.0
	_root.add_child(pc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	pc.add_child(row)
	var n := Board.Number.new(92.0)
	n.show_road(road)
	row.add_child(n)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	# Free roam and the convoy choose their own road, so the board only says what it is.
	var plain := kind == "roam" or kind.begins_with("convoy")
	Board.words(v, "Free roam" if kind == "roam" else ("Convoy" if plain else stages[-1]), 66, Board.INK, true)
	Board.words(v, {"night": "Night shift", "conduct": "Conductor's shift with Otis", "roam": "Go where you like"}.get(kind, "Keep the line together" if plain else ", ".join(stages.slice(0, -1)) + "  "), 21, Board.FADED)
	_next = (_next + 1) % TIPS.size() if _next >= 0 else randi() % TIPS.size()
	var tip := VBoxContainer.new()
	tip.add_theme_constant_override("separation", 0)
	tip.anchor_top = 1.0
	tip.anchor_bottom = 1.0
	tip.anchor_right = 0.78
	tip.offset_left = side
	tip.offset_top = -HIGH - 30.0
	tip.offset_bottom = -HIGH - 24.0
	tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(tip)
	Board.words(tip, "Good to know", 22, Board.YELLOW)
	Board.words(tip, TIPS[_next], Help.size(27), Color.WHITE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_percent = Board.words(_root, "0%", 60, Board.YELLOW, true)
	_percent.anchor_left = 1.0
	_percent.anchor_right = 1.0
	_percent.anchor_top = 1.0
	_percent.anchor_bottom = 1.0
	_percent.offset_left = -220.0
	_percent.offset_right = -maxf(44.0, room.y + 14.0)
	_percent.offset_top = -HIGH - 88.0
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_words = null


func show_part(done: float, words := "") -> void:
	part = maxf(part, done)
	_stripe.anchor_right = part
	_stripe.offset_right = 0.0
	if _words and words != "":
		_words.text = words
	if _percent:
		_percent.text = "%d%%" % roundi(part * 100.0)


func close() -> void:
	Warm.done()
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.22)
	await tw.finished
	visible = false
	_clear()
