extends SceneTree
## Checks tilt steering, moved buttons, and changed keys: godot --headless --fixed-fps 60 -s tests/controls_test.gd
## With a screen and `-- DIR` it takes pictures too.

var bad := 0
var main: Node
var hud: Hud
var dir := ""


func _initialize() -> void:
	_run()


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func shot(what: String) -> void:
	if dir == "":
		return
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, what], 0.92)


## Holds the phone with its right side this many degrees down, and leaning back.
func hold(degrees: float, back := 40.0) -> void:
	var a := deg_to_rad(degrees)
	var b := deg_to_rad(back)
	Input.set_gravity(Vector3(sin(a), -cos(a) * cos(b), -cos(a) * sin(b)) * 9.8)
	OS.delay_msec(600)        # longer than the evening out
	Tilt.angle()


func finger(at: Vector2, i: int, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func drag(at: Vector2, i: int) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = at
	root.push_input(e, true)


func key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	dir = args[0] if not args.is_empty() else ""
	PoliceStop.always = 0
	Career.test_path = "user://controls_test.json"
	for f: String in [Career.test_path, Controls._path(), Help._path()]:
		DirAccess.remove_absolute(f)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	hud = main.hud
	main.career.licensed = true
	_tilt()
	await _page()
	await _ways()
	await _layout()
	await _keys()
	await _files()
	await _music()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _tilt() -> void:
	ok(Controls.way == "arrows" and Controls.pads.is_empty(), "nothing is changed for a new player")
	Input.set_gravity(Vector3.ZERO)
	ok(not Tilt.works(), "a computer has no tilt")
	Controls.way = "tilt"
	ok(Controls.working() == "arrows" and Controls.shows("left"), "without a reading the arrows stay")
	Input.set_accelerometer(Vector3(0, -9.8, 0))
	ok(Tilt.works() and Controls.working() == "tilt" and not Controls.shows("left"), "a phone with only an accelerometer can tilt")
	Input.set_accelerometer(Vector3.ZERO)
	for back: float in [0.0, 45.0, 85.0]:
		hold(20.0, back)
		ok(absf(Tilt.angle() - 20.0) < 0.5, "20 degrees are 20 degrees when it leans back %d" % back)
	ok(Tilt.steer() > 0.3, "right side down steers right")
	hold(-20.0)
	ok(Tilt.steer() < -0.3, "left side down steers left")
	hold(2.0)
	ok(Tilt.steer() == 0.0, "a small shake does nothing")
	hold(50.0)
	ok(Tilt.steer() == 1.0, "and far over is a full turn, no more")
	hold(12.0)
	Tilt.set_middle()
	ok(Tilt.steer() == 0.0, "the middle can be set")
	Tilt.reverse = true
	hold(40.0)
	ok(Tilt.steer() < -0.8, "and the sides changed")
	Tilt.reverse = false
	Tilt.middle = 0.0
	Controls.way = "arrows"


func _page() -> void:
	main.help_ui.open()
	main.controls_ui.open()
	Input.set_gravity(Vector3.ZERO)
	main.controls_ui._draw_page()
	await shot("1_no_tilt")
	hold(9.0)
	main.controls_ui._draw_page()
	await shot("2_arrows")
	main.controls_ui._pick_way("tilt")
	ok(absf(Tilt.middle - 9.0) < 1.0, "choosing tilt takes the way it is held as straight")
	Tilt.middle = 0.0
	hold(-14.0)
	main.controls_ui._draw_page()
	await shot("3_tilt")
	Help.big = true
	main.controls_ui._draw_page()
	await shot("4_tilt_larger_text")
	await frames(4)
	ok(main.controls_ui._list.get_parent().size.y <= 720.0, "larger text fits (%d high)" % main.controls_ui._list.get_parent().size.y)
	Help.big = false
	main._back()
	ok(not main.controls_ui.is_open() and main.help_ui.is_open(), "back leads to the page before")
	main._back()


func _ways() -> void:
	main._on_work("drive")
	await frames(200)
	var p: Player = main.player
	hold(25.0)
	key(KEY_W)
	await frames(80)
	ok(p.in_steer > 0.7 and p.steer > 0.4 and p.kmh() > 8.0, "tilting drives the matatu (%.2f)" % p.steer)
	await shot("5_driving_tilt")
	Input.set_gravity(Vector3.ZERO)
	await frames(3)
	ok(hud._pads["left"].visible and p.in_steer == 0.0, "when the reading stops, the arrows are back")
	key(KEY_W, false)
	Controls.way = "wheel"
	hud.arrange()
	var w: Vector2 = hud._pads["wheel"].get_global_rect().get_center()
	finger(w, 3, true)
	drag(w + Vector2(-40, 0), 3)
	await frames(3)
	ok(p.in_steer < -0.3 and p.in_steer > -0.9, "the wheel turns as far as the thumb goes (%.2f)" % p.in_steer)
	await shot("6_driving_wheel")
	drag(w + Vector2(420, -60), 3)
	await frames(3)
	ok(p.in_steer == 1.0 and not hud.gas, "and keeps the thumb when it slides away")
	finger(w, 3, false)
	await frames(3)
	ok(p.in_steer == 0.0, "letting go straightens it")
	Controls.way = "arrows"
	hud.arrange()


func _layout() -> void:
	var ed: LayoutEditor = main.controls_ui.editor
	main._pause()
	main.controls_ui.open()
	ed.open()
	await frames(3)
	ok(not ed.crowded(), "the usual places are clear of each other")
	await shot("7_editor")
	# By finger, far over the edge.
	var from: Vector2 = ed.rect("gas").get_center() + ed._board.global_position
	finger(from, 0, true)
	drag(Vector2(5000, 5000), 0)
	finger(Vector2(5000, 5000), 0, false)
	var all := Rect2(Vector2.ZERO, ed._board.size)
	ok(ed._picked == "gas" and all.encloses(ed.rect("gas")), "a button stays on the screen however far it is dragged")
	ed.resize(9.0)
	ok(all.encloses(ed.rect("gas")) and ed.rect("gas").size.x > 240.0, "also when it grows")
	ed.move("horn", ed.rect("gas").get_center())
	ok(ed.crowded() and ed._warn.visible and "touch" in ed._warn.text, "two that touch each other are told about")
	await shot("8_editor_warning")
	ed.reset()
	ok(not ed.crowded() and Controls.pads.is_empty(), "everything can be put back")
	var left := ed.rect("left")
	ed.swap()
	ok(ed.rect("gas").get_center().x < 400.0 and ed.rect("left").get_center().x > 800.0 and ed.rect("left").get_center().x < ed.rect("right").get_center().x, "the sides change")
	ok(not ed.crowded(), "without touching")
	await shot("9_editor_swapped")
	ed.swap()
	ok(ed.rect("left").is_equal_approx(left), "and change back")
	# Nobody can lose the menu.
	for i in 20:
		ed.fade(-0.1)
	ed._picked = "pause"
	ed.resize(-5.0)
	ed.move("radio", ed.rect("pause").get_center())
	ok(ed.rect("pause").size.x >= 64.0 and Controls.seen("pause") >= 0.8 and Controls.seen("gas") >= 0.35, "the menu button stays big and clear enough")
	ed.close()
	main.controls_ui.close()
	main.menu.carry_on()
	await frames(3)
	ok(hud._pad_at(hud._pads["pause"].get_global_rect().get_center()) == "pause", "and gets the touch when another one lies on it")
	finger(hud._pads["pause"].get_global_rect().get_center(), 0, true)
	finger(Vector2.ZERO, 0, false)
	ok(main.state == main.PAUSED, "so the menu opens")
	main.menu.carry_on()
	ed.visible = true
	ed.swap()
	ed.close()
	for sz: Vector2 in [Vector2(1280, 720), Vector2(1600, 720), Vector2(960, 720), Vector2(1280, 590)]:
		var fits := true
		for id: String in Controls.PADS:
			fits = fits and Rect2(Vector2.ZERO, sz).encloses(Controls.rect(id, hud.usual(id, sz), sz))
		ok(fits, "every button is on a screen of %s" % sz)
	hud.show_roam(true)
	await frames(2)
	ok(hud._pads["round"].get_global_rect().is_equal_approx(hud._pads["more"].get_global_rect()), "turning round moves with the extra button")
	await shot("10_driving_swapped")
	var card: PlaceCard = main.places.card
	main.set_physics_process(false)      # it would take the question away again
	card.ask({"text": "Fuel here?", "buttons": ["Yes", "No"], "act": func(_i: int) -> void: pass})
	card.aside(false)
	await process_frame
	card.aside(false)
	ok(["horn", "more", "gas", "brake"].all(func(id: String) -> bool: return not card.get_global_rect().intersects(hud._pads[id].get_global_rect())), "a question beside the road moves out of their way")
	card.visible = false
	main.set_physics_process(true)
	hud.show_roam(false)
	Controls.pads = {}
	Controls.strength = 1.0
	hud.arrange()
	Input.set_gravity(Vector3.ZERO)


func _keys() -> void:
	ok(Controls.bind("horn", KEY_C, false) == "camera" and Controls.keys.horn == KEY_C and Controls.keys.camera == KEY_H, "a key that is taken changes places")
	ok(Controls.keys.values().size() == Controls.ACTIONS.size(), "nothing is left without a key")
	var before: int = main.cam_mode
	key(KEY_H)
	await frames(2)
	key(KEY_H, false)
	ok(main.cam_mode != before, "the new key works")
	Controls.bind("gas", KEY_SPACE, false)
	key(KEY_SPACE)
	await frames(2)
	ok(hud.gas, "also for the pedals")
	key(KEY_SPACE, false)
	key(KEY_UP)
	await frames(2)
	ok(hud.gas, "and the arrow keys work beside it")
	key(KEY_UP, false)
	Controls.bind("horn", KEY_UP, false)
	key(KEY_UP)
	await frames(2)
	ok(not hud.gas, "until they get another job")
	key(KEY_UP, false)
	# A trigger counts once for each push.
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_TRIGGER_LEFT
	Controls.bind("map", Controls.AXIS + JOY_AXIS_TRIGGER_LEFT * 2, true)
	var got := []
	for v: float in [0.2, 0.6, 0.8, 1.0, 0.1, 0.9]:
		e.axis_value = v
		got.append(Controls.action_of(e))
	ok(got == ["", "map", "", "", "", "map"], "a trigger acts once for each push")
	main._pause()
	main.controls_ui.open()
	main.controls_ui.show_tab("keys")
	await shot("11_keys")
	main.controls_ui._ask("brake", false)
	key(KEY_B)
	await frames(2)
	ok(Controls.keys.brake == KEY_B and main.controls_ui._asked == "", "the page takes the next key")
	main.controls_ui._ask("brake", false)
	key(KEY_ESCAPE)
	await frames(2)
	ok(Controls.keys.brake == KEY_B and main.controls_ui.is_open() and main.controls_ui._asked == "", "escape leaves it as it was")
	main.controls_ui.close()
	key(KEY_ESCAPE, false)
	key(KEY_ESCAPE)
	await frames(2)
	ok(main.state == main.DRIVING, "escape carries on from the pause menu")
	key(KEY_ESCAPE, false)


func _files() -> void:
	Controls.way = "wheel"
	Controls.pads = {"gas": [0.5, 0.5, 1.2]}
	Tilt.full = 34.0
	Controls.store()
	Controls.way = "arrows"
	Controls.pads = {}
	Tilt.full = 20.0
	Controls.load_all()
	ok(Controls.way == "wheel" and Controls.pads.gas == [0.5, 0.5, 1.2] and Tilt.full == 34.0 and Controls.keys.brake == KEY_B, "the choices are remembered")
	var f := ConfigFile.new()
	f.set_value("steer", "way", 7)
	f.set_value("steer", "middle", NAN)
	f.set_value("buttons", "gas", [NAN, "x", 3])
	f.set_value("buttons", "horn", [9.0, -4, 99])
	f.set_value("keys", "gas", KEY_S)
	f.save(Controls._path())
	Controls.load_all()
	ok(Controls.way == "arrows" and Tilt.middle == 0.0 and not Controls.pads.has("gas") and Controls.pads.horn == [1.0, 0.0, 1.5] and Controls.keys == Controls.first(1), "a damaged file does no harm")
	hud.arrange()
	ok(Rect2(Vector2.ZERO, hud._game.size).encloses(Rect2(hud._pads["horn"].position, hud._pads["horn"].size)), "and every button is still there")
	await frames(1)


func _music() -> void:
	for id: String in Radio.STATIONS.keys() + ["menu"]:
		ok(Radio.tracks(id).size() > 0, "there is music for %s" % id)
	var m: MenuMusic = main.menu_music
	ok(not m.wanted(), "the menu music is silent on the road")
	main.menu.carry_on()
	main._pause()
	main.menu_music._process(0.1)
	ok(not m.wanted(), "and in the pause menu")
	main._menu()
	for i in 40:
		m._process(0.1)
	ok(m.wanted() and m.stream != null and m.volume_db == MenuMusic.LOUD, "it plays behind the career pages")
	Help.music = false
	for i in 20:
		m._process(0.1)
	ok(m.stream_paused, "and can be switched off")
	Help.music = true
	await frames(1)
