class_name HustleUi
## The choice before a trip: three offers, or a plain drive. CareerUi shows it in place of its pages.


static func page(ui: CareerUi) -> void:
	var c := ui.career
	var unit := Hustle.unit_for(c)
	for id: String in Hustle.offers(c):
		var job: Array = Hustle.ALL[id]
		var pay := Hustle.pay_for(id, unit)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 14)
		var v := ui._card(job[0], "")
		v.add_child(row)
		CareerUi.text(row, job[1], 20, CareerUi.SOFT, true)
		# One button wide enough for a thumb, with the pay on it, so all three jobs fit on the screen.
		var b := CareerUi.button(row, "+ " + CareerUi.ksh(pay) if pay > 0 else job[2], func() -> void: go(ui, id), true)
		b.custom_minimum_size.x = 170.0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func footer(ui: CareerUi) -> void:
	CareerUi.button(ui._foot, "Back", func() -> void: ui.open("lobby"))
	CareerUi.button(ui._foot, "No extra job, just drive", func() -> void: go(ui, ""), false, 26).size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func go(ui: CareerUi, id: String) -> void:
	ui.career.hustle = id
	ui.work_pressed.emit("drive")
