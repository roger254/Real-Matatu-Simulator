class_name NganyaUi
extends RefCounted
## The build page of one matatu, inside its card in the garage.

static var budget := 1


static func show(ui: CareerUi, v: Node, car: Dictionary) -> void:
	var c := ui.career
	var n := c.nganya
	var b := n.of(car.uid)
	CareerUi.text(v, "Four artisans make a nganya, one after the other. They work while you drive.", 20, CareerUi.SOFT, true)
	var r := ui._row(v)
	for i in NganyaBuild.BUDGETS.size():
		CareerUi.button(r, NganyaBuild.BUDGETS[i][0], func() -> void:
			budget = i
			ui._draw_page(), i == budget, 20)
	for t: String in NganyaBuild.ORDER:
		var who: Array = NganyaBuild.TRADES[t]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(words)
		CareerUi.text(words, "%s, %s" % [who[0], NganyaBuild.SKILL_NAMES[n.skill(t) - 1].to_lower()], 23, Color.WHITE)
		var about: String = who[1]
		if b.done.has(t):
			about = "Done, %d out of %d." % [b.done[t], NganyaBuild.BEST]
		CareerUi.text(words, about, 19, CareerUi.SOFT, true)
		var why := n.why_not(car.uid, t, budget)
		var price := NganyaBuild.cost(t, budget)
		if b.job.get("trade") == t:
			CareerUi.text(h, "%d more trips" % b.job.left if b.job.left > 1 else "1 more trip", 21, CareerUi.YELLOW)
		elif why == "":
			CareerUi.button(h, CareerUi.ksh(price), func() -> void: c.build(car.uid, t, budget), c.money >= price, 21).disabled = c.money < price
			CareerUi.text(words, "Would be %d out of %d, in %d trips" % [n.quality(t, budget), NganyaBuild.BEST, NganyaBuild.BUDGETS[budget][2]], 19, CareerUi.GOOD, true)
	if n.whole(car.uid):
		CareerUi.text(v, "A nganya with %d of 5 stars." % n.stars(car.uid), 23, CareerUi.YELLOW)
	if n.can_launch(car.uid):
		CareerUi.text(v, "Launch day: smoke, music and the whole street at the first stage. Fares are %d%% higher all day." % roundi((NganyaBuild.LAUNCH_FARE - 1.0) * 100.0), 20, CareerUi.SOFT, true)
		CareerUi.button(v, "Launch it, %s" % CareerUi.ksh(NganyaBuild.LAUNCH_COST), func() -> void: c.launch(car.uid), true).disabled = c.money < NganyaBuild.LAUNCH_COST
	elif n.party(car.uid):
		CareerUi.text(v, "Launch day! Drive it now, the street is waiting.", 22, CareerUi.GOOD, true)
