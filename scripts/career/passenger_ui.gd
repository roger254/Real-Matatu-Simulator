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
