extends SceneTree
## Picture levels and staying alive: godot --headless --fixed-fps 60 -s tests/quality_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func drive(q: Quality, each: float, seconds: float) -> void:
	for i in int(seconds / each):
		q.judge(each)


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://quality_test.json"
	for f: String in ["user://quality_test.json", "user://quality_test_picture.cfg"]:
		SafeFile.drop(f)
	_guesses()
	_files()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.opening = null
	main.career.licensed = true
	main.quality.set_process(false)
	_steps()
	await _levels()
	await _back()
	await _many_trips()
	for f: String in ["user://quality_test.json", "user://quality_test_picture.cfg"]:
		SafeFile.drop(f)
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _guesses() -> void:
	var gb := 1 << 30
	var level := func(chip: String, memory: float, cores := 8) -> String: return Quality.STEPS[Quality.guess(chip, int(memory * gb), cores)][0]
	ok(level.call("PowerVR Rogue GE8320", 1.9) == "low" and level.call("Mali-G52 MC2", 3.7) == "low", "cheap phones start low")
	ok(level.call("Mali-G57 MC2", 5.6) == "medium" and level.call("Adreno (TM) 619", 5.5) == "medium", "ordinary phones start in the middle")
	ok(level.call("Adreno (TM) 660", 7.4) == "high", "good phones start high")
	ok(level.call("Adreno (TM) 750", 11.2) == "ultra" and level.call("Immortalis-G720 MC12", 11.0) == "ultra", "the best phones get everything")
	ok(level.call("Adreno (TM) 750", 1.9) == "low", "little memory counts for more than the chip")
	ok(level.call("Some new chip", 0.0) == "medium", "an unknown phone starts in the middle")


func _files() -> void:
	var p := "user://quality_test.json"
	var c := Career.new(p)
	c.money = 111
	c.store()
	c.money = 222
	c.store()
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string('{"money": 22')
	f.close()
	var d := Career.new(p)
	d.load_save()
	ok(d.money == 111, "a damaged save falls back to the one before it")
	f = FileAccess.open(p + ".old", FileAccess.WRITE)
	f.store_string("nothing")
	f.close()
	d = Career.new(p)
	d.load_save()
	ok(d.money == 0 and FileAccess.file_exists(p + ".broken"), "with nothing to read the game starts afresh and keeps the file")
	DirAccess.remove_absolute(p + ".broken")
	# Any value of a save may turn into rubbish. The game must load what is left.
	c = Career.new(p)
	c.money = 900000
	c.trips = 12
	c.licensed = true
	c.new_hopefuls()
	c.buy_garage(Career.GARAGES.keys()[0])
	c.buy_car(CarData.FIRST, false)
	c.hire(c.hopefuls[0].uid)
	c.store()
	var whole: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p))
	var tried := 0
	for path in _places(whole, []):
		for junk: Variant in [null, "x", -5.0, [], {}, [null], {"a": null}, true]:
			var copy := whole.duplicate(true)
			var at: Variant = copy
			for k: Variant in path.slice(0, -1):
				at = at[k]
			at[path[-1]] = junk
			f = FileAccess.open(p, FileAccess.WRITE)
			f.store_string(JSON.stringify(copy))
			f.close()
			d = Career.new(p)
			d.load_save()
			d.active_car()
			d.finish_trip({"fares": 900, "tips": 10, "fines": 0, "offences": [], "comfort": 90.0, "target": 0, "knocks": 0, "carried": 9, "time": 100.0})
			tried += 1
	ok(tried > 200, "%d damaged saves were loaded and played" % tried)    # a script error makes tools/test.sh fail
	SafeFile.drop(p)


func _places(d: Variant, path: Array) -> Array:
	var out := []
	for k: Variant in d.keys() if d is Dictionary else range(mini(d.size(), 1)):
		out.append(path + [k])
		if d[k] is Dictionary or d[k] is Array:
			out.append_array(_places(d[k], path + [k]))
	return out


func _steps() -> void:
	var q: Quality = main.quality
	Quality.mode = "auto"
	Quality.step = 5
	Quality.limit = 8
	q.begin()
	drive(q, 1.0 / 60.0, 80.0)
	ok(Quality.step == 5, "a smooth drive changes nothing on the way")
	q.begin()
	ok(Quality.step == 6, "after it the next trip looks a step better")
	drive(q, 1.0 / 24.0, 8.0)
	ok(Quality.step == 5 and Quality.limit == 5, "a jerky drive goes down a step at once")
	drive(q, 0.9, 3.0)
	ok(Quality.step == 5, "loading does not count as jerky")
	q.begin()
	drive(q, 1.0 / 60.0, 80.0)
	q.begin()
	ok(Quality.step == 5, "it does not try again what just failed")
	drive(q, 1.0 / 12.0, 200.0)
	ok(Quality.step == 0 and Engine.max_fps == 30, "the weakest phone ends at a steady 30")
	Quality.step = 8
	drive(q, 0.4, 24.0)
	ok(Quality.step == 0, "a phone that hardly moves gets there too")
	q.pick("ultra")
	drive(q, 1.0 / 12.0, 60.0)
	ok(q.level() == "ultra" and Engine.max_fps == 60, "a level the player picked stays")
	# A drive that never ended.
	q.pick("auto")
	Quality.step = 6
	Quality.limit = 8
	q.driving(true)
	var again := Quality.new()
	again.main = main
	main.add_child(again)
	again.setup(main)
	ok(Quality.step == 5, "after a drive that broke off, the game asks less of the phone")
	again.free()
	q.driving(false)


func _levels() -> void:
	var q: Quality = main.quality
	main.career_ui.work_pressed.emit("drive")
	for l: String in ["low", "ultra", "medium", "low", "high"]:
		q.pick(l)
		for i in 3:
			await process_frame
		var street: StreetSet = main.world.get_children().filter(func(n: Node) -> bool: return n is StreetSet)[0]
		var plain: bool = street._materials.values().any(func(m: ShaderMaterial) -> bool: return m.shader.resource_path.contains("plain"))
		ok(plain == (l == "low") and main.sun.shadow_enabled == (l != "low"), "%s is put to work" % l)
	var m := Mats.surface("concrete")
	ok(m.normal_enabled and not m.has_meta("rich"), "surfaces come back whole after the low level")
	q.pick("auto")


func _back() -> void:
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.state == main.PAUSED, "the back button pauses a drive")
	ok(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "and does not close the game")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.state == main.DRIVING, "and once more carries on")
	main._open_map()
	TripSave.drop(main.career)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(FileAccess.file_exists(TripSave.path(main.career)), "a call while the map is open costs nothing")
	main.area.close()
	await process_frame


## A long evening of play must not fill the memory.
func _many_trips() -> void:
	var count := func() -> Array: return [Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), OS.get_static_memory_usage() / 1000000.0]
	var before := []
	for i in 24:
		main.career.trips = i % 8
		main.career.any_route = true
		main.career.route = Route.ALL.keys()[i % 4]
		main._new_trip()
		main._on_start()
		for k in 20:
			await physics_frame
		main._pause()
		main._second_pressed()
		for k in 3:
			await process_frame
		if i == 11:
			before = count.call()
	var after: Array = count.call()
	print("     objects %d to %d, loose nodes %d to %d, memory %.0f to %.0f MB" % [before[0], after[0], before[1], after[1], before[2], after[2]])
	ok(after[1] <= before[1] and after[0] < before[0] * 1.05 and after[2] < before[2] + 12.0, "the same trips over and over keep the memory level")
