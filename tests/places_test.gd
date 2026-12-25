extends SceneTree
## Checks the things to do along the road: godot --headless --fixed-fps 60 --path . -s tests/places_test.gd
## With a screen and "-- DIR" it also takes pictures.

var bad := 0
var main: Node
var hub: Places
var dir := ""


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func snap(id: String) -> void:
	if dir == "":
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func jump(s: float, d := Route.LANE_OUTER) -> void:
	main.player.s = s
	main.player.d = d
	main.player.speed = 0.0
	main.player.yaw = main.route.yaw_at(s)
	main.player.position = main.route.point(s, d)


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	PoliceStop.always = 0
	Career.test_path = "user://places_test.json"
	DirAccess.remove_absolute(Career.test_path)
	_short_cuts()
	await _play()
	print("%d failed" % bad)
	quit(1 if bad else 0)


## Every possible short cut, both ways: the road must stay whole.
func _short_cuts() -> void:
	var n := 0
	for id: String in Route.ALL:
		var last: int = Route.ALL[id].stages.size() - 1
		for i in PanyaRoutes.possible(id):
			n += 1
			Route.PANYA = {id: {i: ["Test", PanyaRoutes.pieces(id, i)]}}
			for back: bool in [false, true]:
				var plain := Route.new(back, id)
				var long := Route.LENGTH
				var stages := Route.STAGE_S.duplicate()
				var after := last - 1 - i if back else i
				ok(plain.is_panya(after) and Route.turn_off(after) < stages[after + 1] - 60.0, "%s %d: room to turn off" % [id, i])
				var r := Route.new(back, id, after)
				var what := "%s%s, short cut %d" % [id, " to town" if back else "", i]
				ok(Route.LENGTH < long - 180.0, what + ": shorter by %d m" % (long - Route.LENGTH))
				var fine := true
				for j in last + 1:
					fine = fine and not Route.on_detour(Route.STAGE_S[j] - 19.0) and not Route.on_detour(Route.STAGE_S[j] + 19.0)
					fine = fine and (j == 0 or Route.STAGE_S[j] > Route.STAGE_S[j - 1] + 100.0)
				ok(fine, what + ": stages in order and on the main road")
				ok(Route.HIGHWAY[0] <= Route.HIGHWAY[1] and Route.START + Route.LAYOUT.size() * Route.TILE >= Route.STAGE_S[last] + 200.0, what + ": the street goes on past the end")
				for s in range(0, int(Route.LENGTH), 2):
					if absf(wrapf(r.yaw_at(s + 4.0) - r.yaw_at(s), -PI, PI)) / 4.0 > 1.0 / 60.0 or absf(r.slope_at(s)) > 0.11:
						ok(false, what + ": too sharp or steep at %d" % s)
						break
	ok(n >= 3, "%d short cuts to find" % n)
	Route.PANYA = {}


func _play() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	hub = main.places
	var c: Career = main.career
	c.licensed = true
	c.trips = 10
	c.trust = 9
	c.money = 90000
	c.buy_car(CarData.FIRST, false)
	c.money = 50000
	ok(Route.current == Route.FIRST and Route.POTHOLES.size() > 0, "setting up leaves the first road alone")

	# Fuel
	var low := 999.0
	var high := 0.0
	for day in 60:
		low = minf(low, FuelPrices.price(day))
		high = maxf(high, FuelPrices.price(day))
	ok(low > 150.0 and high < 210.0 and high - low > 20.0, "fuel moves between KSh %d and %d" % [low, high])
	var car := c.active_car()
	var full := c.trip_fuel(car)
	hub.stages.buy("Pangani", "kiosk")
	for thing: String in StageUpgrades.THINGS:
		hub.stages.buy("City Centre", thing)
	ok(hub.stages.built["City Centre"].size() == 4 and c.money == 50000 - 6000 - 14000, "a stage can be improved")
	main._on_work("drive")
	await frames(3)
	ok(main.trip.waiting[0].size() + main.trip.aboard.size() == 12 + c.standing.tier()[3], "three more people wait there")
	await snap("p1_stage")
	jump(40.0)
	main.cam_mode = 1
	await frames(20)
	await snap("p1_stage_high")
	main.cam_mode = 0
	jump(Route.STAGE_S[1], Route.BAY_D)
	await frames(20)
	await snap("p2_fuel")
	ok(hub.card.size.y < 180.0 and hub.card.get_global_rect().end.y <= main.hud._pads["left"].get_global_rect().position.y, "the card fits above the arrows")
	ok(hub.card.visible and hub.card._words.text.contains("a litre"), "a station offers fuel")
	var level: float = hub.fuel.share()
	hub.card.press(0)
	while hub.fuel.pump.busy():
		await frames(1)
	ok(hub.fuel.share() > 0.99 and hub.fuel.share() > level and hub.fuel.bought > 0 and full > 0, "a stop at the pump fills the tank for KSh %d" % hub.fuel.bought)
	var paid: int = hub.fuel.bought
	ok("Pangani" in hub.stickers.found and "Pangani" in hub.stickers.worn, "stopping gives the stage's sticker")
	ok(main.player._body.has_node("stickers"), "and it is on the car")

	# Short cuts
	hub.panya._rider = {"stretch": 3, "stage": 3, "s": 900.0}
	jump(900.0)
	await frames(3)
	ok(hub.card.visible, "the boda rider offers a short cut")
	hub.card.press(0)
	ok(Route.PANYA[Route.FIRST].has(3) and MapData.road(Route.FIRST).backs.has(3), "it is on the road and on the map")
	hub.panya.rename(Route.FIRST, 3, "Kwa Rafiki")
	main.trip.next_stage = 4
	jump(Route.STAGE_S[3] + 10.0)
	await frames(3)
	ok(main.hud._offer.visible and main.hud._offer_buttons[0].text == "Take Kwa Rafiki", "you can turn into it under your own name")
	await snap("p3_short_cut")
	main.hud.turn_pressed.emit()
	jump(Route.turn_off(3))
	await frames(90)
	ok(Route.on_detour(main.player.s) and main.route.detour == 3, "and drive it")
	await snap("p4_in_short_cut")

	# Mending
	main.trip._finish()
	ok(main.state == 3, "the trip ends")
	ok(main.hud._panel_box.find_children("*", "Label", true, false).any(func(n: Label) -> bool: return n.text == "Your stage kiosks"), "the kiosk earns")
	ok(main.hud._panel_box.find_children("*", "Label", true, false).any(func(n: Label) -> bool: return n.text == "- KSh " + Career.cash(paid)), "the fuel is on the bill")
	main._panel_pressed()
	var where := -1
	for i in 4:
		if hub.mending.holes(Route.FIRST, i) > 0:
			where = i
	var before := Route.new(false, Route.FIRST)
	var holes := Route.POTHOLES.size()
	ok(before.id == Route.FIRST and where >= 0, "there are holes to mend")
	while not hub.mending.mended(Route.FIRST, where):
		hub.mending.give(Route.FIRST, where)
	var after := 0
	for back: bool in [false, true]:
		var r := Route.new(back, Route.FIRST)
		for h in Route.POTHOLES:
			after += int(r.stretch_of(h.x) == where)
	Route.new(false, Route.FIRST)
	ok(after == 0 and Route.POTHOLES.size() <= holes, "a mended stretch has no holes, either way")

	# Inspection
	var rep: int = c.standing.rep
	c.standing.days = hub.inspection.due
	car.wear = 20.0
	hub.inspection.menu()
	ok(c.standing.rep == rep + 3 and hub.inspection.days_left() == Inspection.YEAR, "a well-kept matatu passes inspection")
	c.standing.days = hub.inspection.due
	car.wear = 80.0
	var money := c.money
	hub.inspection.menu()
	ok(c.money == money - Inspection.FEE, "a worn one costs a second visit")
	car.wear = 20.0

	# The map
	main._new_trip()
	main._menu()
	main.area.open()
	main.area.show_tab("places")
	main.area.pick_stage(3)
	await frames(3)
	await snap("p5_places")
	main.area._scroll.scroll_vertical = 900
	await frames(2)
	await snap("p6_places_below")
	main.area.show_tab("stickers")
	hub.stickers.found.assign(Stickers.everything().slice(0, 9))
	hub.stickers.worn.assign(["City Centre", "Pangani", "Allsops"])
	hub.save()
	await frames(3)
	await snap("p7_stickers")
	main.area.close()

	# Saving
	var again := Career.new(Career.test_path)
	again.load_save()
	var hub2 := Places.new()
	for f: Place in [hub2.fuel, hub2.stickers, hub2.panya, hub2.mending, hub2.stages, hub2.inspection]:
		f.hub = hub2
	hub2.fuel.restore(again.roadside.fuel)
	hub2.stickers.restore(again.roadside.stickers)
	hub2.panya.restore(again.roadside.panya)
	hub2.mending.restore(again.roadside.mending)
	hub2.stages.restore(again.roadside.stages)
	hub2.inspection.restore(again.roadside.inspection)
	ok(hub2.stickers.worn == hub.stickers.worn and hub2.stages.built == hub.stages.built and hub2.panya.known == hub.panya.known and hub2.mending.paid == hub.mending.paid and hub2.inspection.due == hub.inspection.due, "everything is saved")
	for junk: Variant in [null, 3.0, "x", [1.0], {"kasarani": 2.0, "found": 1.0, "Pangani": 4.0}, {"nowhere": {"9": 1.0}, "kasarani": {"9": "x", "zz": {}}}]:
		for f: Place in [hub2.fuel, hub2.stickers, hub2.panya, hub2.mending, hub2.stages, hub2.inspection]:
			f.restore(junk)
	ok(true, "damaged saves are ignored")
	hub2.free()
	main._on_work("drive")
	jump(130.0)
	main.cam_mode = 0
	await frames(30)
	await snap("p8_stickers_on")
