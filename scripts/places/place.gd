class_name Place
extends RefCounted
## One thing to do along the road. Places owns them all, calls them and saves them under their key.

var key := ""
var hub: Places


## Reads what was saved. data may be null or damaged.
func restore(_data: Variant) -> void:
	pass


func save() -> Variant:
	return null


## Once, before the first trip.
func setup() -> void:
	pass


## A new road is standing. fresh is false when the same trip turned onto a back road.
func begin(_fresh: bool) -> void:
	pass


func step(_dt: float) -> void:
	pass


## What to ask the player now: {text, buttons, act}, or nothing. act gets the number of the button.
func offer() -> Dictionary:
	return {}


## The trip is over. Lines added to r.extra, as [label, money], go on the bill.
func finish(_r: Dictionary) -> void:
	pass


## Back in the menu.
func menu() -> void:
	pass


## A whole number from a save, where JSON has turned everything into floats.
static func number(v: Variant, other := 0) -> int:
	return int(v) if v is float or v is int else other


## True when the car stands at the roadside next to s.
func stopped_at(s: float, reach := 9.0) -> bool:
	var p: Player = hub.main.player
	return absf(p.s - s) < reach and p.kmh() < 1.5 and p.d < (-1.0 if Route.on_back(s) else -4.5)
