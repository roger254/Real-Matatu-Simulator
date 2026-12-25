class_name PlacesPage
extends RefCounted
## What the area map's side panel shows under "Places" and "Stickers".

const SMALL := 19


## The chosen stage, and the road from it to the next one.
static func stage(area: AreaMap, list: VBoxContainer) -> void:
	var hub := area.places
	var c := hub.career
	var id := area.chosen
	var names: Array = Route.ALL[id].names
	var i := area.stage
	var row := HBoxContainer.new()
	list.add_child(row)
	CareerUi.button(row, "<", func() -> void: area.pick_stage(posmod(i - 1, names.size())))
	var head := CareerUi.text(row, names[i], 25, CareerUi.YELLOW)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.clip_text = true
	CareerUi.button(row, ">", func() -> void: area.pick_stage((i + 1) % names.size()))
	var st := FuelPrices.station(id, i, c.standing.days)
	if not st.is_empty():
		area._line(st.name, "KSh %d a litre" % st.price)
	area._line("Average fuel today", "KSh %d" % roundi(FuelPrices.price(c.standing.days)))
	area._line("In your tank", "%.1f of %.1f litres" % [hub.fuel.share() * hub.fuel.holds(), hub.fuel.holds()])
	if hub.fuel.card >= 0.1:
		area._line("Left on your fuel card", "%.1f litres" % hub.fuel.card)
	if c.is_owner():
		area._line("Next inspection", "in %d days" % hub.inspection.days_left())
	CareerUi.text(list, "Improve this stage", 22, Color.WHITE)
	for thing: String in StageUpgrades.THINGS:
		var t: Array = StageUpgrades.THINGS[thing]
		if hub.stages.has(names[i], thing):
			area._line(t[0], "Built")
		else:
			_buy(list, t[0], t[2], t[1], c.money, func() -> void: hub.stages.buy(names[i], thing))
	if i == names.size() - 1:
		return
	CareerUi.text(list, "Road to %s" % names[i + 1], 22, Color.WHITE)
	var holes := hub.mending.holes(id, i)
	if holes == 0:
		CareerUi.text(list, "No potholes to mend here.", SMALL, CareerUi.SOFT, true)
	elif hub.mending.mended(id, i):
		CareerUi.text(list, "Mended for good.", SMALL, CareerUi.GOOD, true)
	else:
		var need := hub.mending.cost(id, i)
		var have := hub.mending.collected(id, i)
		_buy(list, "Harambee: %d hole%s" % [holes, "" if holes == 1 else "s"], "KSh %s of %s collected. The whole job brings %d min of double XP" % [Career.cash(have), Career.cash(need), Boost.ROAD], mini(RoadMending.GIFT, need - have), c.money, func() -> void: hub.mending.give(id, i))
	var called: String = hub.panya.known.get(id, {}).get(i, "")
	if called != "":
		CareerUi.text(list, "Your short cut. Name it:", SMALL, CareerUi.SOFT)
		var edit := LineEdit.new()
		edit.text = called
		edit.max_length = 18
		edit.custom_minimum_size = Vector2(0, 52)
		edit.add_theme_font_size_override("font_size", 22)
		var done := func() -> void:
			if edit.text.strip_edges() != hub.panya.known[id][i]:
				hub.panya.rename(id, i, edit.text)
		edit.text_submitted.connect(func(_t: String) -> void: done.call())
		edit.focus_exited.connect(done)
		list.add_child(edit)
	elif i in PanyaRoutes.possible(id):
		CareerUi.text(list, "They say there is a short cut here. Ask a boda rider.", SMALL, CareerUi.SOFT, true)


static func _buy(list: VBoxContainer, what: String, about: String, cost: int, money: int, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	CareerUi.text(words, what, 20, Color.WHITE)
	CareerUi.text(words, about, 16, CareerUi.SOFT, true)
	var b := CareerUi.button(row, "KSh %s" % Career.cash(cost), action, money >= cost, SMALL)
	b.disabled = money < cost
	b.custom_minimum_size.y = 52.0


static func stickers(area: AreaMap, list: VBoxContainer) -> void:
	var s := area.places.stickers
	var all := Stickers.everything()
	CareerUi.text(list, "%d of %d found" % [s.found.size(), all.size()], 22, CareerUi.YELLOW)
	CareerUi.text(list, "Stop at a stage or drive through a landmark to get its sticker. Tap one to wear it on the back of your car, %d at most." % Stickers.WORN, SMALL, CareerUi.SOFT, true)
	for n in all:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		var pic := TextureRect.new()
		pic.texture = Stickers.paper(n)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(44, 44)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pic)
		if n in s.found:
			CareerUi.button(row, n, func() -> void: s.wear(n), n in s.worn, 20).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			pic.modulate = Color(0.25, 0.25, 0.27)
			CareerUi.text(row, n, 20, Color("7d838d"))


static func tests(area: AreaMap, list: VBoxContainer) -> void:
	var hub := area.places
	var best := hub.best
	CareerUi.text(list, "Driving tests, %d of %d stars" % [hub.tests.total(), SkillTests.TESTS.size() * 3], 22, CareerUi.YELLOW)
	var why := "Get your licence first." if not hub.career.licensed else ("Finish your trip first." if area.in_trip else "KSh %d and %d min of double XP for every new star." % [SkillTests.PRIZE, Boost.TEST_STAR])
	CareerUi.text(list, why, SMALL, CareerUi.SOFT, true)
	for i in SkillTests.TESTS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		list.add_child(row)
		var b := CareerUi.button(row, SkillTests.TESTS[i][0], func() -> void:
			area.close()
			hub.tests.start(i), false, 19)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = area.in_trip or not hub.career.can_drive()
		var three := Control.new()
		three.custom_minimum_size = Vector2(78, 52)
		var got: int = hub.tests.stars.get(i, 0)
		three.draw.connect(func() -> void:
			for n in 3:
				var star := PackedVector2Array()
				for q in 10:
					star.append(Vector2(13 + n * 26, 27) + Vector2.UP.rotated(q * TAU / 10.0) * (11.5 if q % 2 == 0 else 5.0))
				three.draw_colored_polygon(star, CareerUi.YELLOW if n < got else Color("4a505a")))
		row.add_child(three)
	CareerUi.text(list, "Race your best trip", 22, CareerUi.YELLOW)
	CareerUi.text(list, "A faint copy of your best trip drives with you. Comfort and clean driving count more than speed.", SMALL, CareerUi.SOFT, true)
	for k: String in best.points:
		var r: Dictionary = Route.ALL[k.trim_suffix("<")]
		area._line("%s to %s" % ([r.names[-1], r.names[0]] if k.ends_with("<") else [r.names[0], r.names[-1]]), Career.cash(best.points[k]))
	CareerUi.button(list, "Copy: on" if best.on else "Copy: off", func() -> void:
		best.on = not best.on
		hub.save(), best.on, 20)
