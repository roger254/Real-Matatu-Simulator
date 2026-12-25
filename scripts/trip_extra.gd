class_name TripExtra
extends Node3D
## A passenger feature that lives for one trip. main adds it to trip.extras before trip.setup(), and the trip calls it.
## Override only what the feature needs.

const LEFT := 24.0           # where the cards stand, under the money card
const WIDE := 300.0

var hud: Hud                 # null in tests without a screen
var trip: Trip
var player: Player
var _cards: Array[Control] = []


func setup(t: Trip) -> void:
	trip = t


## Every moment of the drive, after the trip knows which stage it is at.
func step(_dt: float, p: Player) -> void:
	player = p


## The fare one person pays. Each feature may change it.
func fare(paid: int) -> int:
	return paid


## True when the next person in the queue won't get in. The feature sends them away itself.
func turns_away(_w: Dictionary) -> bool:
	return false


func got_in(_a: Dictionary) -> void:
	pass


func got_off(_a: Dictionary) -> void:
	pass


## True while a card of this feature stands at the left edge.
func on_left() -> bool:
	return _cards.any(func(c: Control) -> bool: return c.visible and c is PanelContainer and c.position.x < WIDE)


## True while someone waits for the player's answer, so nothing else covers the question.
func asking() -> bool:
	return false


## What the feature adds to the trip's result.
func result() -> Dictionary:
	return {}


## The names of what must survive when a trip is stopped and carried on with later.
func kept() -> Array:
	return ["arrived", "lost", "helped", "ignored", "argued", "tired", "teas", "sick", "pleased"].filter(func(k: String) -> bool: return k in self)


func comfort(by: float) -> void:
	trip.comfort = clampf(trip.comfort + by, 0.0, 100.0)


## A card on the left of the driving screen. Returns the box to fill; the card starts hidden.
func card(y: float) -> VBoxContainer:
	var box := hud._card(Vector2(0, 0), Vector2(LEFT, y), Vector2(WIDE, 0))
	box.get_parent().add_to_group("cards")
	box.get_parent().visible = false
	_cards.append(box.get_parent())
	return box


func words(box: Node, size: int, colour := Color.WHITE) -> Label:
	var l := hud._label(box, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDE - 28.0, 0)
	return l


## A button on such a card. Read it with tapped(), so it works while a thumb holds a pedal.
func button(box: Node) -> Button:
	var b := CareerUi.button(box, "", func() -> void: pass, false, 21)
	b.custom_minimum_size = Vector2(0, 54)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func tapped(e: InputEvent, b: Button) -> bool:
	return e is InputEventScreenTouch and e.pressed and b.is_visible_in_tree() and b.get_global_rect().grow(3.0).has_point(e.position)


func _exit_tree() -> void:
	for c in _cards:
		if is_instance_valid(c):
			c.queue_free()
