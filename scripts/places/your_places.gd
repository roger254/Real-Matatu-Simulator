class_name YourPlaces
extends Place
## Your home, garages and property on the road, and the used-vehicle yard. In free roam you can stop and use them.

func begin(_fresh: bool) -> void:
	if hub.main.roam == null:
		return
	var n := 0
	for i in Route.STAGE_S.size():
		for x in _at(i):
			hub.board(Route.STAGE_S[i] + 34.0 + n * 3.2, -13.0, x.name.replace(" ", "\n") if x.name.count(" ") == 1 else x.name.replace(" with a ", "\nwith a "), Color("7a4a12") if x.kind == "yard" else Color("234a78"), Color.WHITE, Vector2(2.9, 1.3))
			n += 1
		n = 0


func _at(i: int) -> Array[Dictionary]:
	var name: String = hub.main.route.stage_name(i)
	return Guide.spots(hub.career).filter(func(x: Dictionary) -> bool: return x.stage == name and x.kind in ["home", "garage", "property", "yard"])


func offer() -> Dictionary:
	if hub.main.trip.at_stage < 0:
		return {}
	for x in _at(hub.main.trip.at_stage):
		var q := ask(x)
		if not q.is_empty() and not q.buttons.is_empty():
			return q
	return {}


## What can be done at one of them.
func ask(x: Dictionary) -> Dictionary:
	var m := hub.main
	var c := hub.career
	if m.roam == null or m.trip.at_stage < 0 or m.player.kmh() > 1.5:
		return {}
	match x.kind:
		"property":
			if c.waiting_money <= 0:
				return {}
			return {"text": "%s. Your rent and crews have money for you." % x.name, "buttons": ["Collect KSh %s" % Career.cash(c.waiting_money)], "act": func(_i: int) -> void:
				var got := c.collect()
				m.sfx.play("coin")
				hub.say("+ KSh %s collected" % Career.cash(got))}
		"yard": return _leave(x, "Look at the cars", "buy")
		_: return _leave(x, "Park here", "garage")


## Ends the drive, and opens a page of the menu after its bill.
func _leave(x: Dictionary, button: String, page: String) -> Dictionary:
	return {"text": "%s." % x.name, "buttons": [button], "act": func(_i: int) -> void:
		hub.main.next_page = page
		hub.main._go_home()}
