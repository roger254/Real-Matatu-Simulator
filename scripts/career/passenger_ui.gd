class_name PassengerUi
## The cards for fares and passenger comments. CareerUi and StandingUi put them on their pages.


## The fare for the next trip, inside the card for the day.
static func fares(ui: CareerUi, v: VBoxContainer) -> void:
	var c := ui.career
	var rush := FareBoard.rush(c.trips)
	var rain := Weather.rolls_rain(c.trips, c.shifts)
	var value := FareBoard.worth(rush, rain)
	CareerUi.text(v, "Your fare", 22, Color.WHITE)
	var r := ui._row(v)
	for i in FareBoard.LEVELS.size():
		CareerUi.button(r, FareBoard.LEVELS[i][0], func() -> void: c.pick_fare(i), c.fares.level == i)
	var now := "An ordinary time of day."
	if rush or rain:
		now = "%s: people accept a higher fare." % ("Rush hour and rain" if rush and rain else ("Rush hour" if rush else "Rain"))
	var leave := c.fares.leaving(value)
	if leave > 0.0:
		now += " About %d in 10 will walk away%s." % [maxi(1, int(round(leave * 10.0))), ", and some remember your last price" if c.fares.grudge > 0 else ""]
	elif c.fares.factor() < 1.0:
		now += " A cheap ride is good for your name, and people forget old quarrels."
	CareerUi.text(v, now, 20, CareerUi.BAD if leave > 0.0 else (CareerUi.GOOD if rush or rain else CareerUi.SOFT), true)


static func comments(ui: CareerUi) -> void:
	var c := ui.career.comments
	if c.count == 0:
		return
	var v := ui._card("What passengers say", "", "%.1f of 5" % c.rating(), CareerUi.GOOD if c.rating() >= 3.5 else CareerUi.BAD)
	for one: Array in c.latest:
		CareerUi.text(v, Comments.line(one), 21, CareerUi.SOFT, true)


## Something left on a seat, or the latest part of the story it started.
static func lost(ui: CareerUi) -> void:
	var c := ui.career
	if c.lost.told != "":
		ui._card("A small story", c.lost.told, "To be continued" if c.lost.story != "" else "The end", CareerUi.SOFT)
	if c.lost.found == "":
		return
	var t: Dictionary = LostFound.THINGS[c.lost.found]
	var v := ui._card("Left behind: %s" % t.what.to_lower(), t.found, "Lost property")
	var r := ui._row(v)
	CareerUi.button(r, "Take it back, %s" % CareerUi.ksh(t.cost), func() -> void: c.return_lost(), true).disabled = c.money < t.cost
	CareerUi.button(r, "Keep it, + %s" % CareerUi.ksh(t.keep), func() -> void: c.keep_lost())
	CareerUi.text(v, "Taking it back brings %d minutes of double XP. Keeping it costs %d reputation." % [Boost.LOST, LostFound.SHAME], 20, CareerUi.SOFT, true)


static func night(ui: CareerUi) -> void:
	var c := ui.career
	var why := c.night.why_not(c)
	var v := ui._card("Night shift", "Hospital workers, clubbers and airport staff pay half as much again. The road is dark, and tired drivers make mistakes. Drink tea at the stages.", "Fares +50%", CareerUi.GOOD if why == "" else CareerUi.SOFT)
	if why != "":
		CareerUi.text(v, why, 21, CareerUi.SOFT, true)
		return
	var row := c.night.in_a_row(c.standing.days)
	if row > 0:
		CareerUi.text(v, "%d night%s in a row. You start tired." % [row, "" if row == 1 else "s"], 21, CareerUi.BAD, true)
	CareerUi.button(ui._row(v), "Drive tonight", func() -> void: ui.work_pressed.emit("night"))
