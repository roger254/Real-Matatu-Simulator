class_name DreamUi
extends Node
## The pinned dream on the menu, the page where one is picked, and the pictures of vehicles and homes on both.
## CareerUi owns one of these.

const SIZE := Vector2i(300, 170)

var _shots := {}              # key -> SubViewport, drawn once


func card(ui: CareerUi) -> void:
	var c := ui.career
	if c.dream == "":
		var v := ui._card("What are you saving for?", "Pin a vehicle or a home, and watch it come closer after every trip.")
		CareerUi.button(ui._row(v), "Pin a dream", func() -> void: _browse(ui, true))
		return
	var cost := Dream.cost(c, c.dream)
	var box := ui._card(Dream.label(c.dream), "", "Your dream")
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_picture(row, c.dream)
	var v2 := VBoxContainer.new()
	v2.mouse_filter = Control.MOUSE_FILTER_PASS
	v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v2.add_theme_constant_override("separation", 8)
	row.add_child(v2)
	var short := cost - c.money
	CareerUi.text(v2, "%s to go for %s" % [CareerUi.ksh(short), Dream.what(c)] if short > 0 else "You have saved enough for %s!" % Dream.what(c), 22, CareerUi.SOFT if short > 0 else CareerUi.GOOD, true)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = Dream.part(c)
	bar.add_theme_stylebox_override("fill", CareerUi.box(Hud.YELLOW, 6))
	bar.add_theme_stylebox_override("background", CareerUi.box(Color(1, 1, 1, 0.15), 6))
	v2.add_child(bar)
	CareerUi.text(v2, "%s of %s" % [CareerUi.ksh(mini(c.money, cost)), CareerUi.ksh(cost)], 21, Color.WHITE)
	CareerUi.button(v2, "Change", func() -> void: _browse(ui, true)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _browse(ui: CareerUi, on: bool) -> void:
	ui.dreaming = on
	ui._scroll.scroll_vertical = 0
	ui._draw_page()


func page(ui: CareerUi) -> void:
	var c := ui.career
	for key in Dream.all():
		if Dream.owned(c, key):
			continue
		var car := key.begins_with("car:")
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 16)
		ui._card(Dream.label(key), "", CareerUi.ksh(c.price(key.get_slice(":", 1)) if car else Dream.cost(c, key))).add_child(row)
		_picture(row, key)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 8)
		row.add_child(v)
		CareerUi.text(v, Dream.about(key), 21, CareerUi.SOFT, true)
		if car:
			CareerUi.text(v, "Yours with a deposit of %s" % CareerUi.ksh(c.deposit(key.get_slice(":", 1))), 20, Color.WHITE, true)
		var pinned := c.dream == key
		CareerUi.button(v, "Pinned" if pinned else "Pin this", func() -> void:
			ui.dreaming = false
			c.dream = key
			c.pinned(), not pinned).disabled = pinned


func footer(ui: CareerUi) -> void:
	CareerUi.button(ui._foot, "Back", func() -> void: _browse(ui, false), false, 26).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _picture(parent: Control, key: String) -> void:
	if not _shots.has(key):
		_shots[key] = _shoot(key)
	var t := TextureRect.new()
	t.texture = _shots[key].get_texture()
	t.custom_minimum_size = Vector2(240, 136)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(t)


## A little studio of its own, drawn a single time.
func _shoot(key: String) -> SubViewport:
	var port := SubViewport.new()
	port.size = SIZE * 2
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("7f97ad")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfd9e6")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	port.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("fff0da")
	sun.light_energy = 1.3
	port.add_child(sun)
	var k := Kit.new()
	k.quad(Mats.surface("asphalt"), Vector3(-60, 0, 30), Vector3(60, 0, 30), Vector3(60, 0, -60), Vector3(-60, 0, -60), Vector3.UP, Rect2(0, 0, 40, 30))
	port.add_child(k.node(false))
	var cam := Camera3D.new()
	port.add_child(cam)
	add_child(port)
	var id := key.get_slice(":", 1)
	if key.begins_with("car:"):
		var car := Vehicles.player_car(id)
		car.rotation.y = PI          # the front towards the camera
		port.add_child(car)
		var far: float = CarData.of(id).length
		cam.fov = 21.0
		cam.look_at_from_position(Vector3(far * 0.95, 1.9, far * 1.55), Vector3(0, 0.85, 0))
	else:
		port.add_child(_home(int(id)))
		cam.fov = 31.0
		var back: float = [0.0, 21.0, 27.0, 17.0, 23.0][int(id)]
		cam.look_at_from_position(Vector3(back * 0.45, back * 0.2, back), Vector3(0, [0.0, 4.2, 6.0, 2.2, 2.8][int(id)], 0))
	return port


## 1 a block of bedsitters over a shop, 2 a taller block of flats, 3 a house with a red roof and a gate,
## 4 a villa with an upper floor and old cars on show.
func _home(n: int) -> Node3D:
	var k := Kit.new()
	var wall := Mats.surface("plaster")
	if n < 3:
		var w := 9.6 if n == 1 else 12.8
		var high := 9.6 if n == 1 else 12.8
		var look := Mats.facade("fac_apartment" if n == 1 else "fac_casement")
		var tint := Color.WHITE if n == 1 else Color("f3e6c8")
		var deep := 9.6
		var x := w * 0.5
		var up := Vector3(0, high, 0)
		var a := Vector3(-x, 0, 0)
		var b := Vector3(x, 0, 0)
		var c := Vector3(x, 0, -deep)
		k.quad(look, a, b, b + up, a + up, Vector3.BACK, Rect2(0, 1, w / 12.8, -high / 12.8), tint)
		k.quad(look, b, c, c + up, b + up, Vector3.RIGHT, Rect2(0.25, 1, deep / 12.8, -high / 12.8), tint)
		k.box(wall, Vector3(0, high + 0.35, -deep * 0.5), Vector3(w + 0.3, 0.7, deep + 0.3), Basis.IDENTITY, 0.3, tint)
		k.box(Mats.plain("plastic", 0.4), Vector3(-x * 0.4, high + 1.5, -deep * 0.5), Vector3(1.6, 1.7, 1.6), Basis.IDENTITY, 0.5, Color("22262c"))
		return k.node()
	if n == 4:
		return _villa()
	var cream := Color("f4ead2")
	k.box(wall, Vector3(0, 1.6, -4.0), Vector3(10, 3.2, 7), Basis.IDENTITY, 0.3, cream)
	var iron := Mats.surface("iron")
	var red := Color("b5482f")
	var top := 5.3
	k.quad(iron, Vector3(-5.7, 3.1, 0.2), Vector3(5.7, 3.1, 0.2), Vector3(4.0, top, -4.0), Vector3(-4.0, top, -4.0), Vector3(0, 0.88, 0.47), Rect2(0, 0, 5, -2), red)
	k.tri(iron, [Vector3(5.7, 3.1, 0.2), Vector3(5.7, 3.1, -8.2), Vector3(4.0, top, -4.0)], [Vector2(0, 0), Vector2(4, 0), Vector2(2, -2)], Vector3(0.8, 0.6, 0), [red, red, red])
	k.tri(iron, [Vector3(-5.7, 3.1, 0.2), Vector3(-5.7, 3.1, -8.2), Vector3(-4.0, top, -4.0)], [Vector2(0, 0), Vector2(4, 0), Vector2(2, -2)], Vector3(-0.8, 0.6, 0), [red, red, red])
	var glass := Mats.plain("glass_home", 0.1, 0.2)
	for x: float in [-3.2, 3.2]:
		k.box(glass, Vector3(x, 1.8, -0.48), Vector3(1.9, 1.3, 0.1), Basis.IDENTITY, 0.5, Color("24313c"))
		k.box(wall, Vector3(x, 1.08, -0.42), Vector3(2.2, 0.12, 0.25), Basis.IDENTITY, 0.3, Color.WHITE)
	k.box(Mats.plain("door_home", 0.6), Vector3(0, 1.1, -0.48), Vector3(1.1, 2.2, 0.1), Basis.IDENTITY, 0.5, Color("5b3420"))
	k.quad(Mats.surface("grass"), Vector3(-14, 0.02, 3.4), Vector3(14, 0.02, 3.4), Vector3(14, 0.02, -14), Vector3(-14, 0.02, -14), Vector3.UP, Rect2(0, 0, 9, 6))
	for side: float in [-1.0, 1.0]:
		k.box(wall, Vector3(side * 6.4, 0.55, 3.5), Vector3(7.6, 1.1, 0.25), Basis.IDENTITY, 0.3, cream)
		k.box(wall, Vector3(side * 2.5, 0.8, 3.5), Vector3(0.45, 1.6, 0.45), Basis.IDENTITY, 0.3, Color.WHITE)
	var steel := Mats.plain("steel", 0.42, 0.75)
	for i in 15:
		k.box(steel, Vector3(-2.1 + i * 0.3, 0.7, 3.5), Vector3(0.05, 1.3, 0.05), Basis.IDENTITY, 0.5, Color("1d2126"))
	return k.node()


func _villa() -> Node3D:
	var k := Kit.new()
	var wall := Mats.surface("plaster")
	var white := Color("f7f3ea")
	var slab := Color("8c8f92")
	var glass := Mats.plain("glass_home", 0.1, 0.2)
	k.box(wall, Vector3(-1.5, 1.6, -6.0), Vector3(15, 3.2, 8), Basis.IDENTITY, 0.3, white)
	k.box(wall, Vector3(-3.5, 4.9, -6.4), Vector3(11, 3.0, 7), Basis.IDENTITY, 0.3, white)
	k.box(wall, Vector3(-3.5, 6.55, -6.2), Vector3(12.4, 0.3, 8.6), Basis.IDENTITY, 0.3, slab)
	k.box(wall, Vector3(-1.5, 3.35, -5.6), Vector3(16, 0.3, 9.4), Basis.IDENTITY, 0.3, slab)
	for x: float in [-7.0, -3.5, 0.0]:
		k.box(glass, Vector3(x, 4.8, -2.88), Vector3(2.4, 1.9, 0.1), Basis.IDENTITY, 0.5, Color("24313c"))
	for x: float in [-6.6, 3.0]:
		k.box(glass, Vector3(x, 1.6, -1.98), Vector3(3.6, 2.2, 0.1), Basis.IDENTITY, 0.5, Color("24313c"))
	k.box(Mats.plain("door_home", 0.6), Vector3(-1.6, 1.2, -1.98), Vector3(1.6, 2.4, 0.1), Basis.IDENTITY, 0.5, Color("5b3420"))
	k.quad(Mats.surface("grass"), Vector3(-18, 0.02, 6), Vector3(18, 0.02, 6), Vector3(18, 0.02, -16), Vector3(-18, 0.02, -16), Vector3.UP, Rect2(0, 0, 12, 8))
	k.box(wall, Vector3(1.0, 0.03, 2.4), Vector3(15, 0.06, 5.6), Basis.IDENTITY, 0.3, Color("b9b2a4"), false)
	var out := k.node()
	var x := -3.6
	for id: String in ["sungura", "mzee", "shamba"]:
		var car := Vehicles.player_car(id)
		car.position = Vector3(x, 0.06, 2.3)
		car.rotation.y = PI - 0.35
		out.add_child(car)
		x += 4.4
	return out
