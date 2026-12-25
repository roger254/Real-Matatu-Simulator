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
	_traffic.add_theme_constant_override("separation", 2)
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
	places.guide.look()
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


## Sets the destination and shows the way there.
func go_to(spot: Dictionary) -> void:
	places.guide.go(spot)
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
	for t: Array in [["go", "Go to"], ["routes", "Routes"], ["places", "Places"], ["stickers", "Stickers"], ["tests", "Tests"]]:
		var b := CareerUi.button(_tabs, t[1], func() -> void: show_tab(t[0]), t[0] == tab, 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for look: String in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(look).content_margin_left = 3.0
			b.get_theme_stylebox(look).content_margin_right = 3.0
	match tab:
		"go": GoPage.fill(self, _list)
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
	for k: Array in [["main", "Main road"], ["fast", "Fast road"], ["back", "Back road"], ["dirt", "Dirt road"]]:
		if k[0] in ["main", "back"] or MapData.roads().any(func(r: MapData.Road) -> bool: return "dry" in r.land if k[0] == "dirt" else r.highway[1] - r.highway[0] > 40.0):
			_key(k[0], k[1])
	if in_trip:
		for level in [1, 2]:
			if _canvas.jams.any(func(j: Array) -> bool: return j[1] == level):
				_key("jam%d" % level, "Slow traffic" if level == 1 else "Traffic jam")
		if _canvas.jams.is_empty():
			CareerUi.text(_traffic, "Traffic is moving well.", 20, CareerUi.GOOD, true)


func _line(what: String, value: String) -> void:
	var row := HBoxContainer.new()
	_list.add_child(row)
	CareerUi.text(row, what, 20, CareerUi.SOFT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CareerUi.text(row, value, 20, Color.WHITE)


func _key(look: String, words: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_traffic.add_child(row)
	var line := Control.new()
	line.custom_minimum_size = Vector2(34, 18)
	line.draw.connect(_draw_key.bind(line, look))
	row.add_child(line)
	CareerUi.text(row, words, 18, Color.WHITE)


func _draw_key(line: Control, look: String) -> void:
	var bar := func(high: float, colour: Color) -> void: line.draw_rect(Rect2(0, 12.0 - high * 0.5, 34, high), colour)
	match look:
		"main":
			bar.call(6.0, Hud.YELLOW)
		"fast":
			bar.call(11.0, Hud.YELLOW)
			bar.call(1.5, Hud.INK)
		"back":
			bar.call(4.0, Hud.YELLOW.lerp(MapCanvas.DIRT, 0.55))
		"dirt":
			bar.call(7.0, MapCanvas.DIRT.darkened(0.35))
			for x in 3:
				line.draw_rect(Rect2(x * 13.0, 9.5, 8, 5), Hud.YELLOW)
		_:
			bar.call(6.0, MiniMap.JAM[int(look.right(1))])


## The drawing. Drag to move, pinch or use the buttons to zoom, tap a road to choose it.
class MapCanvas extends Control:
	const GROUND := Color("23282a")
	const FREE := Color("c3c9d2")
	const LOCKED := Color("7d848e")
	const DIRT := Color("c08a4e")

	var owner_map: AreaMap
	var me := Vector2.ZERO
	var facing := Vector2.UP
	var jams: Array = []         # [line, level]
	var _ground: Node2D          # the detail, drawn once and then only moved
	var _detail: MapDetail
	var _scale := 0.1            # pixels for each metre
	var _least := 0.1
	var _mid := Vector2.ZERO     # the map position in the middle of the view
	var _whole := Rect2()
	var _fingers := {}
	var _moved := 0.0
	var _taken: Array[Rect2] = []
	var _named := {}             # names already written -> where
	var _spots: Array = []       # [where on the screen, the place]

	func _init() -> void:
		clip_contents = true
		var back := ColorRect.new()
		back.color = GROUND
		back.show_behind_parent = true
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(back)
		_ground = Node2D.new()
		_ground.show_behind_parent = true
		_ground.draw.connect(func() -> void: _ground.draw_mesh(_detail.mesh, null))
		_ground.visible = false
		add_child(_ground)

	func _look() -> void:
		_ground.transform = Transform2D(0.0, Vector2.ONE * _scale, 0.0, size * 0.5 - _mid * _scale)
		queue_redraw()

	func fit() -> void:
		if _detail == null:
			_detail = MapDetail.build()
			_ground.visible = true
			_ground.queue_redraw()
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
		_look()

	func zoom(by: float, around := size * 0.5) -> void:
		var fixed := _to_map(around)
		_scale = clampf(_scale * by, _least, maxf(_least * 2.0, 1.5))
		_mid += fixed - _to_map(around)
		_keep()

	func _keep() -> void:
		_mid = _mid.clamp(_whole.position, _whole.end)
		_look()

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
		if owner_map.tab == "go":
			var to := {}
			best = 30.0
			for x: Array in _spots:
				if x[0].distance_to(p) < best:
					best = x[0].distance_to(p)
					to = x[1]
			for x in Guide.spots(owner_map.career):
				if x.kind == "stage" and _to_screen(_where(x.stage)).distance_to(p) < best:
					best = _to_screen(_where(x.stage)).distance_to(p)
					to = x
			if not to.is_empty():
				owner_map.go_to(to)
			return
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
		if _detail == null:
			return
		var roads := MapData.roads()
		# The chosen road is drawn last, so it lies on top.
		var order := roads.filter(func(r: MapData.Road) -> bool: return r.id != owner_map.chosen)
		order.append(MapData.road(owner_map.chosen))
		for r: MapData.Road in order:
			_road(r)
		_way()
		for j: Array in jams:
			draw_polyline(_line(j[0]), MiniMap.JAM[j[1]], 6.0, true)
		_taken.clear()
		_named.clear()
		_taken.append(Rect2(_to_screen(me) - Vector2(18, 18), Vector2(36, 36)))
		order.reverse()
		_signs()
		for r: MapData.Road in order:
			_stages(r)
		for r: MapData.Road in order:
			_names(r)
		for r: MapData.Road in order:
			_sights(r)
		for x: Array in _detail.waters:
			_label(x[0], _to_screen(x[1]), 20, Color("8fc3dd"), 0.0)
		if not owner_map.places.guide.to.is_empty():
			_flag(_to_screen(_where(owner_map.places.guide.to.stage)))
		_marker()
		_compass()

	func _colour(r: MapData.Road) -> Color:
		if r.id == owner_map.chosen:
			return Hud.YELLOW
		return FREE if owner_map.career.route_open(r.id) else LOCKED

	## Main roads are thick, fast ones thicker with a line in the middle, dirt roads brown and broken, back roads thin.
	func _road(r: MapData.Road) -> void:
		var colour := _colour(r)
		var wide := clampf(_scale * 20.0, 6.0, 20.0)
		for b: Dictionary in r.backs.values():
			var way := _line(b.line)
			if b.has("panya"):
				_dashes(way, colour.lerp(DIRT, 0.5), 3.0, 5.0)
			else:
				draw_polyline(way, Hud.INK, wide * 0.6 + 4.0, true)
				draw_polyline(way, colour.lerp(DIRT, 0.55), wide * 0.6, true)
		var line := _line(r.line)
		draw_polyline(line, Hud.INK, wide + 5.0, true)
		var fast := line.slice(int(r.highway[0] / MapData.STEP), int(r.highway[1] / MapData.STEP) + 1)
		if fast.size() > 2:
			draw_polyline(fast, Hud.INK, wide * 1.45 + 5.0, true)
		draw_polyline(line, colour, wide, true)
		if fast.size() > 2:
			draw_polyline(fast, colour, wide * 1.45, true)
			draw_polyline(fast, Hud.INK, 1.5, true)
		var from := -1
		for i in line.size():
			var dirt := i < line.size() - 1 and r.land_at((i + 0.5) * MapData.STEP) == "dry"
			if dirt and from < 0:
				from = i
			elif not dirt and from >= 0:
				var part := line.slice(from, i + 1)
				draw_polyline(part, DIRT.darkened(0.35), wide, true)
				_dashes(part, colour, wide * 0.7, 9.0)
				from = -1

	func _dashes(line: PackedVector2Array, colour: Color, wide: float, long: float) -> void:
		var walked := 0.0
		for i in line.size() - 1:
			var far := line[i].distance_to(line[i + 1])
			var at := 0.0
			while at < far:
				var on := fposmod(walked + at, long * 2.0)
				var step := minf(long - on if on < long else long * 2.0 - on, far - at) + 0.01
				if on < long:
					draw_line(line[i].lerp(line[i + 1], at / far), line[i].lerp(line[i + 1], minf((at + step) / far, 1.0)), colour, wide)
				at += step
			walked += far

	## The way to the destination, and a flag where it ends.
	func _way() -> void:
		var guide := owner_map.places.guide
		if guide.to.is_empty() or guide.way.is_empty() or guide.way.has("no"):
			return
		for leg: Dictionary in guide.way.legs:
			var line := _part(leg)
			if line.size() > 1:
				draw_polyline(line, Hud.INK, 13.0, true)
				draw_polyline(line, Guide.COLOUR, 9.0, true)

	func _part(leg: Dictionary) -> PackedVector2Array:
		var r := MapData.road(leg.road)
		var out := PackedVector2Array()
		var n := maxi(1, int(absf(leg.to - leg.from) / MapData.STEP))
		for i in n + 1:
			out.append(_to_screen(r.at(lerpf(leg.from, leg.to, i / float(n)))))
		return out

	func _where(stage: String) -> Vector2:
		for id: String in [owner_map.chosen] + Route.ALL.keys():
			var i: int = Route.ALL[id].names.find(stage)
			if i >= 0:
				return MapData.road(id).stages[i]
		return Vector2.ZERO

	## The direction straight across the road at a stage.
	func _across(stage: String) -> Vector2:
		for r in MapData.roads():
			var i: int = Route.ALL[r.id].names.find(stage)
			if i >= 0:
				return (r.at(r.stage_s[i] + 25.0) - r.at(r.stage_s[i] - 25.0)).normalized().orthogonal()
		return Vector2.UP

	func _flag(p: Vector2) -> void:
		draw_line(p, p + Vector2(0, -34), Hud.INK, 5.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2, -37), p + Vector2(24, -27), p + Vector2(-2, -15)]), Hud.INK)
		draw_line(p, p + Vector2(0, -34), Color.WHITE, 2.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -34), p + Vector2(20, -27), p + Vector2(0, -18)]), Guide.COLOUR)

	## The places to drive to, as round signs beside their stage.
	func _signs() -> void:
		var count := {}
		_spots.clear()
		for x in Guide.spots(owner_map.career):
			if x.kind == "stage" or (_scale < _least * 1.05 and x.kind in ["fuel", "repair"] and owner_map.tab != "go"):
				continue
			var n: int = count.get(x.stage, 0)
			count[x.stage] = n + 1
			# Beside the road, one on each side and then further round.
			var p := _to_screen(_where(x.stage)) + _across(x.stage).rotated(PI * (n % 2) + n / 2 * 0.95) * 27.0
			_sign(p, x.kind)
			_spots.append([p, x])
			_taken.append(Rect2(p - Vector2(11, 11), Vector2(22, 22)))

	const SIGNS := {"fuel": Color("3fae7c"), "repair": Color("d9763a"), "home": Color("5b8fd6"), "garage": Color("5b8fd6"), "property": Color("a779d1"), "yard": Color("c9a13b"),
		"market": Color("b5733c"), "tree": Color("3f8a4d"), "stadium": Color("6d7fb5"), "plane": Color("5a88a8"), "lion": Color("6f8a3a"), "sight": Color("9a6d9e"), "train": Color("7a7f88"), "peak": Color("8a7355")}

	func _sign(p: Vector2, kind: String) -> void:
		draw_circle(p, 12.0, Hud.INK)
		draw_circle(p, 10.0, SIGNS[kind])
		var ink := Color.WHITE
		match kind:
			"fuel":
				draw_rect(Rect2(p + Vector2(-5, -5), Vector2(6, 11)), ink)
				draw_rect(Rect2(p + Vector2(-3.5, -3.5), Vector2(3, 3)), SIGNS.fuel)
				draw_polyline(PackedVector2Array([p + Vector2(1, 0), p + Vector2(3, 0), p + Vector2(3, 4), p + Vector2(5, 4), p + Vector2(5, -3)]), ink, 1.4)
			"repair":
				draw_line(p + Vector2(-4, 4), p + Vector2(2, -2), ink, 3.0)
				draw_arc(p + Vector2(3, -3), 3.0, -0.2, 4.6, 12, ink, 2.2)
			"home":
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(4, 0), p + Vector2(4, 5), p + Vector2(-4, 5), p + Vector2(-4, 0), p + Vector2(-6, 0)]), ink)
			"garage", "yard":
				draw_rect(Rect2(p + Vector2(-6, -3), Vector2(12, 6)), ink)
				for x: float in [-3.5, 3.5]:
					draw_circle(p + Vector2(x, 3.5), 2.0, Hud.INK)
			"property":
				draw_rect(Rect2(p + Vector2(-4, -6), Vector2(8, 12)), ink)
				for y: float in [-4, 0]:
					draw_rect(Rect2(p + Vector2(-2.5, y), Vector2(5, 2)), SIGNS.property)
			"market":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -5), p + Vector2(5, -5), p + Vector2(7, 0), p + Vector2(-7, 0)]), ink)
				draw_rect(Rect2(p + Vector2(-5, 1), Vector2(10, 4)), ink)
			"tree":
				draw_circle(p + Vector2(0, -2), 4.5, ink)
				draw_line(p + Vector2(0, 0), p + Vector2(0, 7), ink, 2.0)
			"stadium":
				draw_set_transform(p, 0.0, Vector2(1.0, 0.65))
				draw_arc(Vector2.ZERO, 6.0, 0.0, TAU, 20, ink, 2.6)
				draw_set_transform(Vector2.ZERO)
			"plane":
				draw_line(p + Vector2(0, -7), p + Vector2(0, 6), ink, 2.4)
				draw_line(p + Vector2(-6, 1), p + Vector2(0, -2), ink, 2.4)
				draw_line(p + Vector2(6, 1), p + Vector2(0, -2), ink, 2.4)
				draw_line(p + Vector2(-3, 6), p + Vector2(3, 6), ink, 1.6)
			"lion":
				draw_circle(p + Vector2(0, 2.5), 3.2, ink)
				for x: Vector2 in [Vector2(-4.5, -1), Vector2(-1.6, -4), Vector2(1.6, -4), Vector2(4.5, -1)]:
					draw_circle(p + x, 1.7, ink)
			"train":
				draw_rect(Rect2(p + Vector2(-4, -6), Vector2(8, 9)), ink)
				draw_rect(Rect2(p + Vector2(-2.5, -4), Vector2(5, 3)), SIGNS.train)
				draw_line(p + Vector2(-5, 6), p + Vector2(5, 6), ink, 1.6)
			"peak":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 5), p + Vector2(-1.5, -5), p + Vector2(1.5, 0), p + Vector2(3.5, -2.5), p + Vector2(7, 5)]), ink)
			_:
				for i in 5:
					var a := -PI * 0.5 + i * TAU / 5.0
					draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * 7.0, p + Vector2.from_angle(a + 1.0) * 3.0, p + Vector2.from_angle(a - 1.0) * 3.0]), ink)
				draw_circle(p, 3.2, ink)

	func _sights(r: MapData.Road) -> void:
		for x: Array in MapDetail.sights(r):
			var p := _to_screen(x[2])
			var rect := Rect2(p - Vector2(13, 13), Vector2(26, 26))
			if _taken.any(func(t: Rect2) -> bool: return t.intersects(rect)):
				continue
			_sign(p, x[1])
			_taken.append(rect)
			_label(x[0], p, 16, Color("c6d2c4"), 15.0)

	func _stages(r: MapData.Road) -> void:
		var names: Array = Route.ALL[r.id].names
		for i in r.stages.size():
			var p := _to_screen(r.stages[i])
			if owner_map.tab == "places":
				if r.id == owner_map.chosen and i == owner_map.stage:
					draw_circle(p, 15.0, Hud.YELLOW)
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
