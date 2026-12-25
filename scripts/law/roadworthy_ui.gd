class_name RoadworthyUi
## "Ready for a police check" on the Work page: what would fail, what it would cost, and a button to put each thing right.


static func card(ui: CareerUi, car: Dictionary) -> void:
	var c := ui.career
	var checks := c.roadworthy.list(c, car)
	var bad := checks.filter(func(x: Dictionary) -> bool: return not x.good)
	var about := "The police will find nothing wrong with this matatu. Mind your speed, and carry no more people than you have seats."
	if not bad.is_empty():
		about = "If the police stop you now, the fines come to %s. Put it right first, or take the chance." % CareerUi.ksh(c.roadworthy.risk(c, car))
	var v := ui._card("Ready for a police check?", about, "All in order" if bad.is_empty() else "%d to put right" % bad.size(), CareerUi.GOOD if bad.is_empty() else CareerUi.BAD)
	for x in checks:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		v.add_child(r)
		CareerUi.text(r, x.name, 22, Color.WHITE).custom_minimum_size.x = 230.0
		CareerUi.text(r, x.state, 22, (CareerUi.SOFT if x.cost == 0 else CareerUi.YELLOW) if x.good else CareerUi.BAD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if x.cost > 0 and x.id != "body":
			var words: String = {"insurance": "Renew", "lights": "New bulb", "tyres": "New tyres", "belts": "Fix belts"}[x.id]
			CareerUi.button(r, "%s, %s" % [words, CareerUi.ksh(x.cost)], func() -> void: c.put_right(car.uid, x.id), not x.good, 21).disabled = c.money < x.cost
		elif x.cost > 0:
			CareerUi.button(r, "Repair %s" % CareerUi.ksh(x.cost), func() -> void: c.repair(car.uid), true, 21).disabled = c.money <= 0
