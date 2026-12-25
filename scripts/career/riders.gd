class_name Riders
extends Node3D
## People at the stages whose stop is not on today's route. They pay well for a seat, stay in it to the end,
## and get off angry. Trip owns one on passenger trips and calls it from a few places.

const ELSEWHERE := {
	"nairobi": ["Westlands", "Embakasi", "Karen", "Kikuyu", "Ngong", "Ruiru"],
	"mombasa": ["Tudor", "Kisauni", "Magongo", "Nyali", "Kilifi", "Diani"],
	"kisumu": ["Nyalenda", "Mamboleo", "Ahero", "Bondo", "Siaya", "Luanda"],
}
const EXTRA := 30            # what they pay on top of the fare to the last stage
const NAME_COLOUR := Color("ffb066")

var hud: Hud
var anyone := false          # chosen for the day: they may get in without asking
var waiting: Array = []      # one list of {node, place} per stage
var wrong := 0               # how many got in
var passed := 0              # passengers driven past their stop
var _trip: Trip
var _player: Player
var _here := -1
var _panel: Control
var _words: Label
var _button: Button


func setup(t: Trip) -> void:
	_trip = t
	var places := off_route(t.route.id)
	for i in Route.STAGE_S.size():
		var list: Array[Dictionary] = []
		if i < t.last_stage:
			for j in t.rng.randi_range(1, 3):
				var p := Vehicles.person(t.rng)
				var place: String = places[t.rng.randi() % places.size()]
				var tag := Label3D.new()
				tag.text = place
				tag.font_size = 64
				tag.outline_size = 16
				tag.pixel_size = 0.0045
				tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				tag.modulate = NAME_COLOUR
				tag.visibility_range_end = 45.0
				tag.position.y = 2.05
				p.add_child(tag)
				add_child(p)
				list.append({"node": p, "place": place})
		waiting.append(list)
	stand()
	_build_panel()


## Places a passenger may ask for that this route never reaches.
static func off_route(id: String) -> Array:
	var names: Array = Route.ALL[id].names
	var out: Array = ELSEWHERE[Route.city].duplicate()
	for other: String in Route.ALL:
		out.append(Route.ALL[other].name)
	return out.filter(func(n: String) -> bool: return not n in names)


## They queue behind the people for this route. Called again when a back road moves the stages.
func stand() -> void:
	for i in waiting.size():
		for j in waiting[i].size():
			_trip._stand(waiting[i][j].node, i, _trip.waiting[i].size() + j)


func fare(from: int) -> int:
	return Trip.fare(_trip.last_stage - from) + EXTRA


func can_board(p: Player) -> bool:
	var i := _trip.at_stage
	return not _trip.done and i >= 0 and i < _trip.last_stage and p.kmh() < 1.5 and _trip.waiting[i].is_empty() \
		and not waiting[i].is_empty() and _trip.aboard.size() < _trip.seats


func board(p: Player) -> bool:
	if not can_board(p):
		return false
	var w: Dictionary = waiting[_trip.at_stage].pop_front()
	for c in w.node.get_children():
		if c is Label3D:
			c.visible = false
	_trip._board({"node": w.node, "dest": _trip.last_stage}, fare(_trip.at_stage), p)
	_trip.aboard[-1].late = true          # never a tip
	_trip.aboard[-1]["wrong"] = w.place
	wrong += 1
	return true


## Called by the trip once everyone for this route is in.
func board_next(p: Player) -> bool:
	return anyone and board(p)


func let_down(a: Dictionary) -> void:
	_trip.message.emit("This isn't %s! You cheated me!" % a.wrong, false)


func step(p: Player) -> void:
	_player = p
	if _panel == null:
		return
	_here = _trip.at_stage if not anyone and can_board(p) else -1
	_panel.visible = _here >= 0
	if _here >= 0:
		_panel.position.y = hud.left_bottom() + 10.0
		var n: int = waiting[_here].size()
		_words.text = "%d more here, but not for your route. The next one wants %s and pays KSh %d. It costs you %d reputation." % [n, waiting[_here][0].place, _trip.price(fare(_here)), Standing.WRONG]


func result() -> Dictionary:
	return {"wrong": wrong, "passed": passed}


func _build_panel() -> void:
	if hud == null:
		return
	var box := hud._card(Vector2(0, 0), Vector2(24, 190), Vector2(300, 0))
	_panel = box.get_parent()
	_panel.add_to_group("cards")
	_words = hud._label(box, 19, Color.WHITE)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(272, 0)
	_button = CareerUi.button(box, "Carry anyway", func() -> void: pass, false, 22)
	_button.mouse_filter = Control.MOUSE_FILTER_IGNORE      # read in _input, so it works while a thumb holds the brake
	_panel.visible = false


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and _panel and _panel.is_visible_in_tree() and _button.get_global_rect().grow(8.0).has_point(e.position):
		board(_player)


func _exit_tree() -> void:
	if is_instance_valid(_panel):
		_panel.queue_free()
