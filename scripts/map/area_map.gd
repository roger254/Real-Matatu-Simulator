class_name AreaMap
extends CanvasLayer
## The whole area with every route on it. Opens from the mini map while driving, and from the menu between trips.

signal closed

const SIDE := 360.0           # width of the panel on the right
const SIDE_BIG := 440.0       # with larger text

var career: Career
var chosen := ""
var places: Places
var tab := "routes"
var stage := 0               # chosen in the Places tab, counted from the start of the route
var in_trip := false
var _canvas: MapCanvas
var _panel: PanelContainer
var _list: VBoxContainer
var _open: Button
var _menu: CareerUi
var _traffic: VBoxContainer
var _tabs: HBoxContainer
var _scroll: ScrollContainer
var _root: Control


func setup(c: Career, menu: CareerUi) -> void:
	career = c
	_menu = menu
	layer = 3
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)
	_canvas = MapCanvas.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.offset_right = -SIDE
	_canvas.owner_map = self
	_root.add_child(_canvas)
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -SIDE
	var st := CareerUi.box(Color("16181d"), 0)
	st.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", st)
	_root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_panel.add_child(v)
	CareerUi.text(v, "Area map", 30, Color.WHITE)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	v.add_child(scroll)
	_scroll = scroll
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_traffic = VBoxContainer.new()
	v.add_child(_traffic)
	var zoom := HBoxContainer.new()
	zoom.add_theme_constant_override("separation", 8)
	v.add_child(zoom)
	for b: Array in [["-", func() -> void: _canvas.zoom(1.0 / 1.5)], ["+", func() -> void: _canvas.zoom(1.5)], ["Show all", func() -> void: _canvas.fit()]]:
		CareerUi.button(zoom, b[0], b[1]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CareerUi.button(v, "Close", close, true, 28)
	# The way in from the menu, beside its panel.
	_open = CareerUi.button(self, "Area map", func() -> void: open(), false, 24)
	_open.anchor_left = 1.0
	_open.anchor_right = 1.0
	_open.offset_left = -174.0
	_open.offset_right = -24.0
	_open.offset_top = 20.0
	_open.offset_bottom = 84.0
	_open.visible = false
	menu.visibility_changed.connect(_show_button)
	career.changed.connect(func() -> void:
		if is_open():
			_canvas.queue_redraw()
			_fill.call_deferred())


func _show_button() -> void:
	_open.visible = _menu.visible and not is_open()


func is_open() -> bool:
	return _root.visible


## With a trip, shows where you are and the traffic on the way.
func open(route: Route = null, player: Player = null, jams: Jams = null) -> void:
	in_trip = route != null
	stage = 0
	_fit_notch()
	chosen = route.id if in_trip else career.route_now()
	_canvas.jams.clear()
	if in_trip:
		_canvas.me = MapData.place(route, player.s)
		_canvas.facing = MapData.place(route, player.s + 6.0) - MapData.place(route, player.s - 6.0)
		for j in jams.jams:
			var line := PackedVector2Array()
			for i in 11:
				line.append(MapData.place(route, maxf(j.at - 170.0 + i * 17.0, Route.BACK[0] + 1.0 if Route.on_detour(j.at) else 0.0)))
			_canvas.jams.append([line, j.level])
	else:
		var r := MapData.road(chosen)
		var back := career.way_back(chosen)
		var s: float = r.stage_s[-1 if back else 0]
		_canvas.me = r.at(s)
		_canvas.facing = (r.at(s + 6.0) - r.at(s - 6.0)) * (-1.0 if back else 1.0)
	_root.visible = true
	_show_button()
	_canvas.fit.call_deferred()
	_fill()


func close() -> void:
	if is_open():
		_root.visible = false
		_show_button()
		closed.emit()


func choose(id: String) -> void:
	if id != chosen:
		stage = 0
	chosen = id
	_canvas.queue_redraw()
	_fill()


func pick_stage(i: int) -> void:
	stage = i
	_canvas.queue_redraw()
	_fill()


func show_tab(id: String) -> void:
	tab = id
	_scroll.scroll_vertical = 0
	_canvas.queue_redraw()
	_fill()


## Keeps the panel clear of a camera notch on the right.
func _fit_notch() -> void:
	var side := SIDE_BIG if Help.big else SIDE
	_panel.offset_left = -side
	_canvas.offset_right = -side
	if not OS.has_feature("mobile"):
		return
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x > 0.0 and safe.size.x > 0.0:
		var gap := maxf(0.0, win.x - safe.end.x) * _root.get_viewport_rect().size.x / win.x
		_panel.offset_left = -side - gap
		_canvas.offset_right = -side - gap
		_panel.get_theme_stylebox("panel").content_margin_right = 20.0 + gap
		_open.offset_left = -174.0 - gap
		_open.offset_right = -24.0 - gap


func _fill() -> void:
	var at := _scroll.scroll_vertical
	for box: Node in [_list, _traffic, _tabs]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	for t: Array in [["routes", "Routes"], ["places", "Places"], ["stickers", "Stickers"], ["tests", "Tests"]]:
		var b := CareerUi.button(_tabs, t[1], func() -> void: show_tab(t[0]), t[0] == tab, 17)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for look: String in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(look).content_margin_left = 5.0
			b.get_theme_stylebox(look).content_margin_right = 5.0
	match tab:
		"places": PlacesPage.stage(self, _list)
		"stickers": PlacesPage.stickers(self, _list)
		"tests": PlacesPage.tests(self, _list)
		_: _routes()
	_scroll.set_deferred("scroll_vertical", at)
	Help.grow(_root)


func _routes() -> void:
	for id: String in Route.ALL:
		var info: Dictionary = Route.ALL[id]
		var here := id == chosen
		var b := CareerUi.button(_list, info.name, func() -> void: choose(id), here, 25)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not here:
			continue
		var r := MapData.road(id)
		if not career.route_open(id):
			var need := int(info.get("level", 1))
			CareerUi.text(_list, "Opens at level %d" % need if need > 1 else "Not open yet", 21, CareerUi.BAD, true)
		CareerUi.text(_list, info.about, 20, CareerUi.SOFT, true)
		var hops := r.stages.size() - 1
		_line("Distance", "%.1f km" % ((r.stage_s[-1] - r.stage_s[0]) / 1000.0))
		_line("Stages", str(hops + 1))
		_line("Fares", "KSh %d to %d" % [info.fare[0] + info.fare[1], info.fare[0] + info.fare[1] * hops])
		for back: Dictionary in r.backs.values():
			_line("Back road", back.name)
	if in_trip:
		for level in [1, 2]:
			if _canvas.jams.any(func(j: Array) -> bool: return j[1] == level):
				_key(MiniMap.JAM[level], "Slow traffic" if level == 1 else "Traffic jam")
		if _canvas.jams.is_empty():
			CareerUi.text(_traffic, "Traffic is moving well.", 20, CareerUi.GOOD, true)


func _line(what: String, value: String) -> void:
	var row := HBoxContainer.new()
	_list.add_child(row)
	CareerUi.text(row, what, 20, CareerUi.SOFT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CareerUi.text(row, value, 20, Color.WHITE)


func _key(colour: Color, words: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_traffic.add_child(row)
	var dot := ColorRect.new()
	dot.color = colour
	dot.custom_minimum_size = Vector2(30, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	CareerUi.text(row, words, 20, Color.WHITE)


## The drawing. Drag to move, pinch or use the buttons to zoom, tap a road to choose it.
class MapCanvas extends Control:
	const GROUND := Color("23282a")
	const LAND := {"city": Color("343942"), "town": Color("31363b"), "estate": Color("30362f"), "park": Color("23402c"), "rongai": Color("3a342c"), "tea": Color("24482a"), "dry": Color("4a3f28"), "coast": Color("3f3a30"), "sea": Color("4a4430"), "lake": Color("2c4030")}
	const HOUSE := {"city": Color("4d5562"), "town": Color("474d54"), "estate": Color("474f45"), "park": Color("33603f"), "rongai": Color("554b3e"), "tea": Color("3b6d3a"), "dry": Color("6a5a37"), "coast": Color("5f5747"), "sea": Color("6b6244"), "lake": Color("3f5f42")}
	const WATER := Color("24506b")
	const FREE := Color("c3c9d2")
	const LOCKED := Color("6d747e")

	var owner_map: AreaMap
	var me := Vector2.ZERO
	var facing := Vector2.UP
	var jams: Array = []         # [line, level]
	var _plots: Array = []
	var _scale := 0.1            # pixels for each metre
	var _least := 0.1
	var _mid := Vector2.ZERO     # the map position in the middle of the view
	var _whole := Rect2()
	var _fingers := {}
	var _moved := 0.0
	var _taken: Array[Rect2] = []
	var _named := {}             # names already written -> where

	func _init() -> void:
		clip_contents = true

	func fit() -> void:
		if _plots.is_empty():
			_plots = MapData.plots()
			_whole = Rect2(MapData.roads()[0].stages[0], Vector2.ZERO)
			for r in MapData.roads():
				for p in r.line:
					_whole = _whole.expand(p)
				for b: Dictionary in r.backs.values():
					for p: Vector2 in b.line:
						_whole = _whole.expand(p)
		var room := size - Vector2(230, 130)      # names stand outside the roads
		_least = minf(room.x / maxf(_whole.size.x, 1.0), room.y / maxf(_whole.size.y, 1.0))
		_scale = _least
		_mid = _whole.get_center()
		queue_redraw()

	func zoom(by: float, around := size * 0.5) -> void:
		var fixed := _to_map(around)
		_scale = clampf(_scale * by, _least, maxf(_least * 2.0, 0.9))
		_mid += fixed - _to_map(around)
		_keep()

	func _keep() -> void:
		_mid = _mid.clamp(_whole.position, _whole.end)
		queue_redraw()

	func _to_map(p: Vector2) -> Vector2:
		return (p - size * 0.5) / _scale + _mid

	func _to_screen(p: Vector2) -> Vector2:
		return (p - _mid) * _scale + size * 0.5

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom(1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, e.position)
		elif e is InputEventScreenTouch:
			if e.pressed:
				if _fingers.is_empty():
					_moved = 0.0
				_fingers[e.index] = e.position
			else:
				if _fingers.size() == 1 and _moved < 14.0 and not e.canceled:
					_tap(e.position)
				_fingers.erase(e.index)
		elif e is InputEventScreenDrag and _fingers.has(e.index):
			var before: Vector2 = _fingers[e.index]
			_moved += before.distance_to(e.position)
			if _fingers.size() == 2:
				var other: Vector2 = _fingers[_fingers.keys()[0] if _fingers.keys()[1] == e.index else _fingers.keys()[1]]
				var centre := (before + other) * 0.5
				zoom(maxf(e.position.distance_to(other), 1.0) / maxf(before.distance_to(other), 1.0), centre)
				_mid -= (e.position - before) * 0.5 / _scale
			else:
				_mid -= (e.position - before) / _scale
			_fingers[e.index] = e.position
			_keep()

	func _tap(p: Vector2) -> void:
		var best := 44.0
		var found := ""
		if owner_map.tab == "places":
			var at := -1
			for r in MapData.roads():
				for i in r.stages.size():
					var far := _to_screen(r.stages[i]).distance_to(p)
					# A stage shared by two roads stays with the road already chosen.
					if far < best or (far < best + 1.0 and r.id == owner_map.chosen):
						best = far
						found = r.id
						at = i
			if at >= 0:
				owner_map.choose(found)
				owner_map.pick_stage(at)
			return
		for r in MapData.roads():
			for q in r.line:
				var far := _to_screen(q).distance_to(p)
				if far < best:
					best = far
					found = r.id
		if found != "":
			owner_map.choose(found)

	func _line(points: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in points:
			out.append(_to_screen(p))
		return out

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), GROUND)
		if _plots.is_empty():
			return
		var roads := MapData.roads()
		for r in roads:
			for i in r.line.size():
				if i % 3 == 0:
					draw_circle(_to_screen(r.line[i]), 270.0 * _scale, LAND.get(r.land_at(i * MapData.STEP), LAND.town))
			for i in r.line.size():
				var side := r.water_at(i * MapData.STEP)
				if side != 0.0:
					var along := (r.at((i + 1) * MapData.STEP) - r.at((i - 1) * MapData.STEP)).normalized()
					draw_circle(_to_screen(r.line[i] + along.orthogonal() * -side * 165.0), 125.0 * _scale, WATER)
		for h: Array in _plots:
			var p := _to_screen(h[0])
			if h[3] in ["park", "tea", "dry"]:
				draw_circle(p, h[1].x * 0.5 * _scale, HOUSE[h[3]])
			else:
				draw_set_transform(p, h[2])
				draw_rect(Rect2(-h[1] * 0.5 * _scale, h[1] * _scale), HOUSE.get(h[3], HOUSE.town))
		draw_set_transform(Vector2.ZERO)
		# The chosen road is drawn last, so it lies on top.
		var order := roads.filter(func(r: MapData.Road) -> bool: return r.id != owner_map.chosen)
		order.append(MapData.road(owner_map.chosen))
		for r: MapData.Road in order:
			_road(r)
		for j: Array in jams:
			draw_polyline(_line(j[0]), MiniMap.JAM[j[1]], 6.0, true)
		_taken.clear()
		_named.clear()
		_taken.append(Rect2(_to_screen(me) - Vector2(18, 18), Vector2(36, 36)))
		order.reverse()
		for r: MapData.Road in order:
			_stages(r)
		for r: MapData.Road in order:
			_names(r)
		_marker()
		_compass()

	func _colour(r: MapData.Road) -> Color:
		if r.id == owner_map.chosen:
			return Hud.YELLOW
		return FREE if owner_map.career.route_open(r.id) else LOCKED

	func _road(r: MapData.Road) -> void:
		var colour := _colour(r)
		for b: Dictionary in r.backs.values():
			draw_polyline(_line(b.line), Hud.INK, 6.0, true)
			draw_polyline(_line(b.line), colour.darkened(0.3), 3.0, true)
		var line := _line(r.line)
		var fast := line.slice(int(r.highway[0] / MapData.STEP), int(r.highway[1] / MapData.STEP) + 1)
		draw_polyline(line, Hud.INK, 11.0, true)
		if fast.size() > 1:
			draw_polyline(fast, Hud.INK, 15.0, true)
		draw_polyline(line, colour, 6.0, true)
		if fast.size() > 1:
			draw_polyline(fast, colour, 10.0, true)

	func _stages(r: MapData.Road) -> void:
		var names: Array = Route.ALL[r.id].names
		for i in r.stages.size():
			var p := _to_screen(r.stages[i])
			if owner_map.tab == "places":
				if r.id == owner_map.chosen and i == owner_map.stage:
					draw_circle(p, 15.0, Hud.YELLOW)
				if not FuelPrices.station(r.id, i, 0).is_empty():
					_pump(p + Vector2(0, -21))
			draw_circle(p, 9.0, Hud.INK)
			draw_circle(p, 6.5, Color("62bd84") if owner_map.places.stages.built.has(names[i]) else Color.WHITE)
			_taken.append(Rect2(p - Vector2(9, 9), Vector2(18, 18)))
		for i in r.stages.size():
			var at := r.stages[i]
			# Routes share stages, and each is named once.
			if _named.has(names[i]) and _named[names[i]].distance_to(at) < 60.0:
				continue
			_named[names[i]] = at
			var end := i == 0 or i == r.stages.size() - 1
			_label(names[i], _to_screen(r.stages[i]), 24 if end else 20, Color.WHITE if r.id == owner_map.chosen or end else FREE, 21.0 if me.distance_to(at) * _scale < 20.0 else 15.0)

	## A little fuel pump over the stages that sell fuel.
	func _pump(p: Vector2) -> void:
		draw_rect(Rect2(p - Vector2(8, 9), Vector2(16, 18)), Hud.INK)
		draw_rect(Rect2(p - Vector2(5, 6), Vector2(8, 13)), Color("3fae7c"))
		draw_rect(Rect2(p - Vector2(3.5, 4.5), Vector2(5, 4)), Hud.INK)
		draw_polyline(PackedVector2Array([p + Vector2(3, -1), p + Vector2(5.5, -1), p + Vector2(5.5, 5), p + Vector2(3, 5)]), Color("3fae7c"), 1.5)

	func _names(r: MapData.Road) -> void:
		for b: Dictionary in r.backs.values():
			_label(b.name, _to_screen(b.line[b.line.size() / 2]), 17, Color("cdb891"), 9.0)
		_label(Route.ALL[r.id].road, _to_screen(r.at((r.highway[0] + r.highway[1]) * 0.5)), 18, _colour(r), 14.0)

	## Writes a name on whichever side is free. A name with no room is left out until you zoom in.
	func _label(words: String, p: Vector2, font_size: int, colour: Color, gap: float) -> void:
		var font := get_theme_default_font()
		font_size = Help.size(font_size)
		var box := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		for side: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			var rect := Rect2(p + side * (box * 0.5 + Vector2(gap, gap * 0.6)) - box * 0.5, box)
			if _blocked(rect):
				continue
			_taken.append(rect)
			var base := rect.position + Vector2(0, font.get_ascent(font_size))
			draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Hud.INK)
			draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
			return

	func _blocked(rect: Rect2) -> bool:
		for t in _taken:
			if t.grow(2.0).intersects(rect):
				return true
		for r in MapData.roads():
			for q in r.line:
				if rect.has_point(_to_screen(q)):
					return true
			for b: Dictionary in r.backs.values():
				for q: Vector2 in b.line:
					if rect.has_point(_to_screen(q)):
						return true
		return false

	func _marker() -> void:
		var p := _to_screen(me)
		var turn := Transform2D(facing.angle() + PI * 0.5, p)
		draw_circle(p, 17.0, Hud.INK)
		draw_circle(p, 14.5, Color("2f7de1"))
		draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -10), Vector2(7, 7), Vector2(0, 3.5), Vector2(-7, 7)]), Color.WHITE)

	func _compass() -> void:
		var p := Vector2(44, 52)
		draw_circle(p, 26.0, Color(Hud.INK, 0.8))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(7, 14), p + Vector2(0, 9), p + Vector2(-7, 14)]), Color.WHITE)
		draw_string(get_theme_default_font(), p + Vector2(-5.5, -10), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Hud.YELLOW)
