extends SceneTree
## Artisans and launch day: godot --headless --path . -s tests/nganya_test.gd

var _bad := 0


func ok(what: bool, words: String) -> void:
	print(("ok    " if what else "FAIL  ") + words)
	_bad += 0 if what else 1


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://nganya_test.json"
	DirAccess.remove_absolute(Career.test_path)
	_rules()
	await _game()
	print("nganya: ", "all good" if _bad == 0 else "%d failed" % _bad)
	quit(1 if _bad else 0)


func _rules() -> void:
	var c := Career.new()
	c.money = 500000
	c.home = 3
	var car := c._add_car("matatu_14", 0.0)
	var private := c._add_car("umeme", 0.0)
	c.active = car.uid
	var n := c.nganya
	ok(not c.build(private.uid, "body", 0), "only matatus become nganyas")
	ok(not c.build(car.uid, "paint", 0), "the work goes in order")
	ok(c.build(car.uid, "body", 0) and c.money == 491000, "the fabricator starts and is paid")
	ok(not c.build(car.uid, "body", 2), "one job at a time")
	n.after_trip(c)
	ok(n.levels(car.uid).is_empty(), "it takes more than one trip")
	n.after_trip(c)
	ok(n.levels(car.uid).body == 1, "a new friend does simple work")
	ok(n.skill("body") == 2 and n.quality("body", 2) == 6, "and does better next time")
	ok(not c.fit_parts(car.uid, {"graphic": "skyline"}), "no art before the painter has been")
	var was := c.value(car)
	for t: String in ["paint", "sound", "lights"]:
		ok(c.build(car.uid, t, 2), "%s starts" % NganyaBuild.TRADES[t][0])
		for i in 4:
			n.after_trip(c)
	ok(n.whole(car.uid) and n.stars(car.uid) >= 2, "a whole nganya, %d stars" % n.stars(car.uid))
	ok(c.workshop.fit(car).graphic == "skyline" and c.fit_parts(car.uid, {"graphic": "rays"}) and not c.fit_parts(car.uid, {"graphic": "tiger"}), "the painter's art is free, the finest needs a better painter")
	ok(not c.workshop.may_use(private.uid, "graphic", "rays"), "and only for this matatu")
	var design := LiveryCode.read(LiveryCode.write(c.workshop.fit(car)))
	ok(design.graphic == "rays" and not LiveryCode.for_car(design, private, c.workshop).has("graphic"), "a code does not give the art away")
	ok(c.value(car) > was, "it is worth more")
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.nganya.save() == n.save() and again.workshop.fit(again.car_by(car.uid)).graphic == "rays", "the work is saved")
	ok(c.launch(car.uid) and n.party(car.uid) and c.fans.count(car.uid) > 0, "launch day begins")
	ok(not c.launch(car.uid), "only once")
	n.after_trip(c)
	ok(n.party(car.uid), "it lasts for the way back")
	n.after_trip(c)
	ok(not n.party(car.uid), "and then it is over")
	n.restore({"jobs": 4, "cars": {str(car.uid): {"done": {"sound": 9}, "job": {"trade": "x"}}}}, c.cars)
	ok(n.levels(car.uid).is_empty() and n.of(car.uid).job.is_empty(), "a broken save does no harm")


func _game() -> void:
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.money = 99999
	c.trips = 4
	for id: String in ["matatu_14", "nyota"]:
		var car := c._add_car(id, 0.0)
		c.active = car.uid
		for q: int in [1, 5, 10]:
			for t: String in NganyaBuild.ORDER:
				c.nganya.of(car.uid).done[t] = q
			main._on_work("drive")
			await process_frame
			ok(main.player._body.get_node("parts").get_child_count() > 0, "%s is drawn at %d out of 10" % [id, q])
		c.launch(car.uid)
		main._on_work("drive")
		await process_frame
		var party: Array = main.trip.extras.filter(func(x: TripExtra) -> bool: return x is LaunchParty)
		ok(party.size() == 1 and party[0]._dancers.size() == LaunchParty.PEOPLE and party[0].fare(50) == 70, "the street is there, and fares are higher")
		main.player.s = Route.STAGE_S[0] + 120.0
		party[0].step(0.02, main.player)
		ok(party[0]._dancers.is_empty() and not party[0]._drum.playing, "the party stays behind")
	main._menu()
	main.career_ui.open("garage")
	main.career_ui._open_build = c.cars[0].uid
	main.career_ui._draw_page()
	ok(true, "the build page opens")
