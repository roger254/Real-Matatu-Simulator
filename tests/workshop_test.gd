extends SceneTree
## Workshop checks: godot --headless --path . -s tests/workshop_test.gd

var _bad := 0


func ok(what: bool, words: String) -> void:
	print(("ok    " if what else "FAIL  ") + words)
	_bad += 0 if what else 1


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://workshop_test.json"
	DirAccess.remove_absolute(Career.test_path)
	_rules()
	await _game()
	print("workshop: ", "all good" if _bad == 0 else "%d failed" % _bad)
	quit(1 if _bad else 0)


func _rules() -> void:
	for slot: String in Workshop.SLOTS:
		var options: Dictionary = Workshop.SLOTS[slot][3]
		ok(options[Workshop.first(slot)][1] == 0 and Workshop.SLOTS[slot][0] in Workshop.GROUPS.map(func(g: Array) -> String: return g[0]), "%s has a free first option and a page" % slot)
		for id: String in options:
			for e: String in (options[id][3] if options[id].size() > 3 else {}):
				ok(Workshop.EFFECTS.has(e) or e == "ride", "%s %s: %s is known" % [slot, id, e])
	var c := Career.new()
	c.money = 10000
	var car := c._add_car("matatu_14", 0.0)
	var before := c.mods(car)
	ok(not c.fit_parts(car.uid, {"turbo": "big"}) and c.money == 10000, "parts need money")
	ok(not c.fit_parts(car.uid, {"turbo": "nonsense"}) and not c.fit_parts(car.uid, {"doors": "gull"}), "unknown parts are refused")
	ok(not c.fit_parts(car.uid, {"tread": "rain", "turbo": "big"}) and c.workshop.fit(car).tread == "road", "all or nothing")
	var worth := c.value(car)
	ok(c.fit_parts(car.uid, {"tread": "rain", "gears": "short"}) and c.money == 2500, "two parts are paid for together")
	var after := c.mods(car)
	ok(after.accel > before.accel and after.top_speed < before.top_speed and after.wet > 1.1, "parts change how it drives")
	ok(c.value(car) > worth, "parts add to the price of the car")
	ok(c.fit_parts(car.uid, {"tread": "road"}) and c.fit_parts(car.uid, {"tread": "rain"}) and c.money == 2500, "parts already bought go back on for nothing")
	ok(c.fit_parts(car.uid, {"accent": "red"}) and c.money == 2100, "a colour is paid for each time")
	ok(c.paint(car.uid, "teal") and car.paint == "teal" and c.money == 1300 and not c.paint(car.uid, "teal"), "paint works as before")
	c.money = 99999
	ok(c.fit_parts(car.uid, {"springs": "raised"}) and c.mods(car).holes < 0.7, "raised springs take potholes")
	var low := c._add_car("umeme", 0.0)
	ok(not c.fit_parts(low.uid, {"front": "bull"}), "parts that do not fit a car are refused")
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.workshop.fit(again.cars[0]) == c.workshop.fit(car), "parts are saved")
	c.workshop.restore({str(car.uid): {"fit": {"turbo": "big", "roof": "moon", "accent": 4, "rims": "mesh"}, "own": ["rims:mesh", "what", "roof:moon", 7]}, "9": 3}, c.cars)
	var f := c.workshop.fit(car)
	ok(f.turbo == "none" and f.roof == "none" and f.rims == "mesh" and f.accent == "yellow", "a broken save keeps only what makes sense")
	c.sell_car(low.uid)
	ok(not c.workshop._cars.has(low.uid), "a sold car takes its parts along")


func _game() -> void:
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.home = 3
	c.money = 9000000
	var ui: WorkshopUi = main.garage
	for id: String in CarData.CARS:
		var car := c._add_car(id, 0.0)
		ui.open(car.uid)
		ok(ui.visible and main.player.car_id == id, "%s stands in the workshop" % id)
		var worst := 0
		for slot: String in Workshop.SLOTS:
			for o: String in Workshop.SLOTS[slot][3]:
				if Workshop.fits(slot, o, id):
					ui.try_on(slot, o)
					worst = maxi(worst, _triangles(main.player))
		var most := {"front": "bull", "rear": "wing", "roof": "luggage", "rims": "trail", "exhaust": "twin", "strips": "blue", "under": "blue", "skirts": "chrome", "flaps": "red", "lamps": "ice"}
		for slot: String in most:
			if Workshop.fits(slot, most[slot], id):
				ui.try_on(slot, most[slot])
		worst = maxi(worst, _triangles(main.player))
		var plain := _triangles(Vehicles.car_body(id))
		ok(worst < plain + 14000, "%s with everything on: %d triangles, %d as it came" % [id, worst, plain])
		ui.trial.clear()
		ui.try_on("rims", "mesh")
		ok(c.workshop.fit(car).rims == "stock" and ui.buy() and c.workshop.fit(car).rims == "mesh", "%s: trying is free, buying stays" % id)
		ui.close()
	ok(main.player.car_id == c.active_car().id and main.career_ui.visible, "the car you drive comes back")
	ok(main.player._body.visible, "the workshop closes on the outside of the car")
	main._on_work("drive")
	main.cam_mode = 3
	for i in 5:
		await process_frame
	var pit: Cockpit = main.player.get_node("cockpit")
	ok(pit.visible and not main.player._body.visible, "the fourth view is from the driver's seat")
	ok(main.cam.global_position.distance_to(pit.to_global(pit.eye)) < 0.3, "the camera is where the driver sits")
	main.player.in_gas = true
	main.player.locked = false
	for i in 200:
		main.player.step(1.0 / 60.0)
		pit._process(1.0 / 60.0)
	ok(absf(pit._hang.rotation.x) > 0.01 and absf(pit._hang.rotation.x) < 1.1, "what hangs from the mirror swings")
	main.cam_mode = 0
	await process_frame
	ok(main.player._body.visible and not pit.visible, "and back outside")


func _triangles(n: Node) -> int:
	var sum := 0
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count():
			var a: Array = n.mesh.surface_get_arrays(i)
			sum += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
	for c in n.get_children():
		if not c.is_queued_for_deletion():
			sum += _triangles(c)
	return sum
