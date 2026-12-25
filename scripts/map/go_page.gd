class_name GoPage
extends RefCounted
## What the area map's side panel shows under "Go to": the destination, the nearest fuel and repair, and your own places.

const SMALL := 19


static func fill(area: AreaMap, list: VBoxContainer) -> void:
	var hub := area.places
	var guide := hub.guide
	if guide.to.is_empty():
		CareerUi.text(list, "Tap a stage or a sign on the map, or pick one here. You get a blue line to follow.", SMALL, CareerUi.SOFT, true)
	else:
		_chosen(area, list)
	for k: Array in [["fuel", "Nearest fuel"], ["repair", "Nearest repair"]]:
		var near := guide.nearest(k[0])
		var b := CareerUi.button(list, k[1], func() -> void: area.go_to(near), false, 23)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = near.is_empty()
		if near.is_empty():
			CareerUi.text(list, "None ahead on this trip." if _working(hub) else "None on these roads.", SMALL, CareerUi.SOFT, true)
		else:
			var near_by: float = guide.plan(near).metres
			CareerUi.text(list, "%s, %s" % [near.name, "right here" if near_by < 15.0 else Guide.far(near_by)], SMALL, CareerUi.SOFT, true)
	var mine := Guide.spots(hub.career).filter(func(x: Dictionary) -> bool: return x.kind in ["home", "garage", "property", "yard"])
	if not mine.is_empty():
		CareerUi.text(list, "Your places", 22, Color.WHITE)
	for x: Dictionary in mine:
		var b := CareerUi.button(list, x.name, func() -> void: area.go_to(x), x.id == guide.to.get("id", ""), 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT


static func _working(hub: Places) -> bool:
	return hub.main.state != hub.main.MENU and hub.main.roam == null


static func _chosen(area: AreaMap, list: VBoxContainer) -> void:
	var hub := area.places
	var guide := hub.guide
	CareerUi.text(list, guide.to.name, 25, CareerUi.YELLOW, true)
	if guide.to.name != guide.to.stage:
		CareerUi.text(list, "%s at %s" % [Guide.KINDS[guide.to.kind], guide.to.stage], SMALL, CareerUi.SOFT, true)
	if guide.way.has("no"):
		CareerUi.text(list, guide.way.no, 20, CareerUi.BAD, true)
	else:
		area._line("Distance", Guide.far(guide.way.metres))
		for i in guide.way.legs.size():
			area._line("Take" if i == 0 else "Then", Route.ALL[guide.way.legs[i].road].road)
		var words := guide.advice()
		if guide.way.turn:
			CareerUi.text(list, words + ".", 20, Color.WHITE, true)
		if _working(hub):
			CareerUi.text(list, "Your passengers wait while you stop. The clock keeps running.", SMALL, CareerUi.SOFT, true)
	var c := hub.career
	if hub.main.state == hub.main.MENU and not c.active_car().is_empty() and not guide.way.has("no") and not c.broken(c.active_car()):
		CareerUi.button(list, "Drive there now", func() -> void:
			area.close()
			area._menu.work_pressed.emit("roam"), true, 23)
	CareerUi.button(list, "Clear destination", func() -> void:
		guide.clear()
		area._canvas.queue_redraw()
		area._fill(), false, 20)
