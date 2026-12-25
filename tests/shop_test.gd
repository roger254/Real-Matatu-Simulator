extends SceneTree
## The shop and the ads: godot --headless --fixed-fps 60 --path . -s tests/shop_test.gd

const Pretend := preload("res://scripts/tester/pretend_store.gd")

var bad := 0
var main: Node
var store: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	bad += 0 if cond else 1


func frames(n := 3) -> void:
	for i in n:
		await process_frame


func _clean() -> void:
	for p in [Career.test_path, Shop._path(), Ads._path()]:
		SafeFile.drop(p)
	Shop.load_all()
	Ads.load_all()


## Is there a Shop button on the strip of the lobby?
func in_lobby(main: Node) -> bool:
	main.career_ui.open("lobby")
	return main.career_ui.lobby.find_child("shop", true, false) != null


func _initialize() -> void:
	Career.test_path = "user://shop_test.json"
	Weather.force = 0
	_clean()
	_goods()
	_limits()
	_clean()
	await _nobody()
	await _game()
	_clean()
	print("shop: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(1 if bad else 0)


func _goods() -> void:
	for id in [Ads.REWARD_AD, Ads.FULL_AD]:
		ok(id.begins_with("ca-app-pub-3940256099942544/"), "%s is one of Google's test ads" % id)
	ok(FileAccess.get_file_as_string("res://addons/matatu_shop/export_plugin.gd").contains("ca-app-pub-3940256099942544~3347511713"), "the app id is Google's test id")
	for key: String in Workshop.PACKS:
		var p := key.split(":")
		var o := Workshop.option(p[0], p[1])
		ok(Shop.GOODS.has(Workshop.PACKS[key]) and o[1] == 0 and (o.size() < 4 or o[3].is_empty()), "%s is only a look or a sound" % key)
	for id: String in Shop.GOODS:
		var c := Career.new()
		Shop.owned = []
		var money := c.money
		var places := c.places()
		var car := c._add_car(CarData.FIRST, 0.0)
		var plain := [c.mods(car), c.comfort_factor(car), c.fuel_cost(car), c.value(car)]
		Shop.take([id], [])
		var wanted := {}
		for key: String in Workshop.PACKS:
			if Workshop.PACKS[key] == id:
				wanted[key.get_slice(":", 0)] = key.get_slice(":", 1)
		ok(wanted.is_empty() or c.fit_parts(car.uid, wanted), "%s: what it holds goes on the car" % id)
		ok(c.money == money and not c.licensed and c.cars.size() == 1, "%s gives no money, licence or car" % id)
		ok([c.mods(car), c.comfort_factor(car), c.fuel_cost(car), c.value(car)] == plain, "%s changes nothing about the drive or the price of the car" % id)
		ok(Fans.style(c.workshop.fit(car)) == 1.0, "%s brings no fans" % id)
		ok(c.places() == places + (1 if id == Shop.PASS else 0), "%s and parking places" % id)
		Shop.take([], [])
		ok(wanted.is_empty() or not c.workshop.may_use(car.uid, wanted.keys()[0], wanted.values()[0]), "%s: refunded, it can't be put on again" % id)
	var c := Career.new()
	var car := c._add_car(CarData.FIRST, 0.0)
	ok(not c.fit_parts(car.uid, {"graphic": "legend"}), "the Legend edition is not free at first")
	c.trips = Shop.LEGEND_TRIPS
	ok(c.fit_parts(car.uid, {"graphic": "legend"}), "but %d trips earn it" % Shop.LEGEND_TRIPS)
	Shop.take(["owners_pass", "nonsense", "owners_pass"], ["paint_sound_pack"])
	Shop.load_all()
	ok(str(Shop.owned) == str(["owners_pass"]) and Shop.waiting.is_empty(), "purchases are remembered without internet, and unknown ones are not")
	var f := FileAccess.open(Shop._path(), FileAccess.WRITE)
	f.store_string("[shop]\nowned=7\n")
	f.close()
	Shop.load_all()
	ok(Shop.owned.is_empty(), "a broken file means nothing is owned until Google Play says so")


func _limits() -> void:
	var year: int = Time.get_date_dict_from_system().year
	ok(not Ads.allowed(), "no ads before the age is known")
	ok(not Ads.answer(0) and not Ads.answer(year + 1) and not Ads.asked(), "an impossible year is not taken")
	Ads.answer(year - 13)
	ok(not Ads.allowed() and not Ads.may_fill(50), "somebody who may still be 12 gets no ads and no shop")
	Ads.answer(year - 14)
	ok(Ads.allowed() and Ads.teen(), "13 gets the settings for teenagers")
	Ads.answer(year - 18)
	ok(Ads.teen(), "so does somebody who may still be 17")
	Ads.answer(year - 30)
	ok(Ads.allowed() and not Ads.teen(), "and a grown-up does not")
	ok(not Ads.may_fill(1) and not Ads.may_fill(3) and Ads.may_fill(4), "no full-screen ads in the first three working days")
	Ads.ended()
	ok(not Ads.may_fill(4), "nor soon after another ad")
	Ads.last -= Ads.APART
	ok(Ads.may_fill(4), "but ten minutes later")
	Shop.take([Shop.PASS], [])
	ok(not Ads.may_fill(40), "never with the Owner's Pass")
	Shop.take([], [])
	for i in Ads.MOST_A_DAY:
		ok(Ads.left_today() == Ads.MOST_A_DAY - i, "%d ads that pay are left today" % (Ads.MOST_A_DAY - i))
		Ads.count()
	Ads.load_all()
	ok(Ads.left_today() == 0, "and then none, also after starting the game again")
	Ads.date = "2020-01-01"
	ok(Ads.left_today() == Ads.MOST_A_DAY, "the next day there are new ones")


func _start() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames()
	main.opening = null
	main._new_trip()
	main._menu()
	await frames()


func _buttons(n: Node) -> Array:
	return n.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())


func _button(n: Node, words: String) -> Button:
	for b: Button in _buttons(n):
		if b.text.contains(words):
			return b
	return null


## A build without Google's part: nothing about money or ads is anywhere.
func _nobody() -> void:
	await _start()
	var s: ShopUi = main.shop
	ok(s.store == null and not s.on() and not s.is_open() and not in_lobby(main), "without Google's part there is no shop and no question about age")
	s.open()
	s.offer(500)
	s.day_break(50)
	ok(not s.is_open() and not s.reward_ready(), "and nothing opens it")
	var c: Career = main.career
	c.licensed = true
	main.garage.open(c._add_car(CarData.FIRST, 0.0).uid)
	main.garage._pick_group("graphics")
	ok(_button(main.garage, "In the shop") == null and _button(main.garage, "Leso") == null, "the workshop does not mention it either")
	main.garage.close()
	main.queue_free()
	await frames()


func _game() -> void:
	_clean()
	ShopUi.try_out = true
	await _start()
	var s: ShopUi = main.shop
	var c: Career = main.career
	store = s.store
	store.quick = true
	ok(s.is_open() and s._page == "age" and store.calls.is_empty(), "the age comes first, and nothing is sent before it")
	s.close()
	ok(s.is_open(), "the question can't be waved away")
	s.typed("abc")
	ok(s._year == 0 and s._note != "", "letters are not a year")
	s.typed("1990")
	ok(not Ads.asked(), "the year is checked once more")
	_button(s, "Yes").pressed.emit()
	await frames()
	ok(not s.is_open() and s.on() and ",".join(store.calls) == "open,ads" and not store.teen, "then the shop and the ads start")
	ok(in_lobby(main), "the Shop button is in the lobby")

	s.open()
	ok(_button(s, "KSh 350") != null and not _button(s, "KSh 350").disabled, "prices come from the store")
	store.slow_pay = true
	s.buy(Shop.PACK)
	ok(not Shop.has(Shop.PACK) and _button(s, "Payment on its way") != null, "an unpaid purchase opens nothing yet")
	store.slow_pay = false
	store.have = store.paying.duplicate()
	store.paying = []
	store.restore()
	ok(Shop.has(Shop.PACK) and _button(s, "Yours") != null, "it opens by itself when the payment arrives")
	Shop.owned = []
	s.restore()
	ok(Shop.has(Shop.PACK) and s._note.contains("Asante"), "Restore purchases brings back what is on the account")

	store.online = false
	s.state = "away"
	s.open()
	await frames()
	ok(s.state == "away" and s._list.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("can't be reached")), "without internet the shop says so")
	ok(_button(s, "Yours") != null and _buttons(s).filter(func(b: Button) -> bool: return b.text.begins_with("KSh") and not b.disabled).is_empty(), "what is owned stays, and nothing can be bought")
	s.buy(Shop.PASS)
	s.restore()
	ok(not Shop.has(Shop.PASS) and Shop.has(Shop.PACK) and s.state == "away", "and nothing gets lost")
	s.close()
	c.licensed = true
	c.stage = "owner"
	c.money = 5000
	var car := c._add_car(CarData.FIRST, 60.0)
	c.active = car.uid
	main.career_ui.open("garage")
	ok(_button(main.career_ui, "Watch an ad") == null, "no ad is offered without internet")
	main._new_trip()
	main.state = main.DRIVING
	main._on_finished(_result(600, 0))
	ok(main.state == main.RESULT and _button(main.hud, "Watch an ad") == null, "a trip ends as usual without internet")
	main._panel_pressed(true)

	store.online = true
	s.open()
	await frames()
	ok(s.state == "open", "the shop opens again when the internet is back")
	s.close()
	car.wear = 80.0
	main.career_ui.open("garage")
	var before := c.money
	_button(main.career_ui, "free repair").pressed.emit()
	ok(car.wear == 0.0 and c.money == before and Ads.left_today() == 3, "an ad repairs the car for nothing")
	await frames()

	main._new_trip()
	main.state = main.DRIVING
	main._on_finished(_result(3000, 0))
	before = c.money
	var b := _button(main.hud, "double your pay")
	ok(b != null, "a paid trip offers to double the pay")
	var sum := int(b.text.get_slice("KSh ", 1).replace(",", ""))
	b.pressed.emit()
	ok(c.money == before + sum and sum > 0 and b.disabled, "watching pays KSh %d once" % sum)
	b.pressed.emit()
	ok(c.money == before + sum, "and not twice")
	main._panel_pressed(true)

	# Full-screen ads: only when a working day ends, and only after the third.
	store.calls.clear()
	Ads.last = 0
	for days: int in [2, 8]:
		c.standing.days = days
		for back in [false, true]:
			Ads.last = 0
			c.trips = 1 if back else 0
			main._new_trip()
			main.state = main.DRIVING
			var ends: bool = c.way_back(c.route_now())
			main._on_finished(_result(500, 200))
			ok(not "full" in store.calls, "no full-screen ad on top of the bill")
			main._panel_pressed(true)
			ok(("full" in store.calls) == (ends and days > 3), "%s of day %d: %s" % ["the evening" if ends else "the morning", days, "one full-screen ad" if "full" in store.calls else "no full-screen ad"])
			store.calls.clear()
	Shop.take([Shop.PASS], [])
	Ads.last = 0
	s.day_break(20)
	ok(store.calls.is_empty(), "the Owner's Pass stops them")

	# A bad trip offers the fines back.
	Ads.seen = 0
	main._new_trip()
	main.state = main.DRIVING
	main._on_finished(_result(0, 2500))
	ok(_button(main.hud, "fines back") != null, "a trip that lost money offers the fines back")
	main._panel_pressed(true)
	Ads.seen = 4
	Ads.date = Time.get_date_string_from_system()
	main.career_ui.open("garage")
	ok(not s.reward_ready(), "after four ads nothing more is offered that day")

	# Trying before buying.
	Shop.take([], [])
	main.garage.open(car.uid)
	main.garage._pick_group("graphics")
	ok(_button(main.garage, "In the shop") != null, "designs from the shop can be tried in the workshop")
	main.garage.try_on("graphic", "leso")
	_button(main.garage, "See it in the shop").pressed.emit()
	ok(s.is_open() and not main.garage.buy(), "and lead to the shop, not onto the car")
	store.have = []
	s.buy(Shop.PACK)
	s.close()
	ok(main.garage.buy() and c.workshop.fit(car).graphic == "leso", "bought, the design goes on for nothing")
	main.garage.close()
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.workshop.fit(again.car_by(car.uid)).graphic == "leso", "and is saved with the car")

	# The menu behind the pause button leads to the shop too.
	main._on_work("drive")
	main._pause()
	await frames()
	main.menu._root.find_child("Shop", true, false).pressed.emit()
	ok(s.is_open() and main.menu.is_open(), "the pause menu opens the shop over the drive")
	main._back()
	ok(not s.is_open() and main.menu.is_open(), "and back leads to the menu again")
	main.stop_drive()

	# Children.
	Ads.answer(Time.get_date_dict_from_system().year - 10)
	await frames()
	ok(not s.on() and not in_lobby(main) and not s.reward_ready(), "a child sees no shop and no ads")
	main.queue_free()
	await frames()


func _result(fares: int, fines: int) -> Dictionary:
	return {"carried": 10, "comfort": 90, "fares": fares, "tips": 0, "target": 0, "fines": fines, "offences": []}
