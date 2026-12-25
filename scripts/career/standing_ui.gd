class_name StandingUi
## The cards for reputation, levels and the plan for the day. CareerUi puts them on its pages.


static func summary(ui: CareerUi) -> void:
	var s := ui.career.standing
	var next := s.level() + 1
	var v := ui._card("Level %d" % s.level(), ui.career.story.titles.shown(), "%s, reputation %d" % [s.label(), s.rep], CareerUi.BAD if s.rep < 20 else CareerUi.GOOD)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = float(s.xp - Standing.xp_for(next - 1)) / (Standing.xp_for(next) - Standing.xp_for(next - 1))
	bar.add_theme_stylebox_override("fill", CareerUi.box(Hud.YELLOW, 3))
	bar.add_theme_stylebox_override("background", CareerUi.box(Color(1, 1, 1, 0.15), 3))
	v.add_child(bar)
	boost(ui, v)


## How much double XP is left, or nothing.
static func boost(ui: CareerUi, v: VBoxContainer) -> void:
	var b := ui.career.story.boost
	if b.on():
		CareerUi.text(v, "Double XP, %s left. It runs only while you work" % b.clock(), 22, CareerUi.GOOD, true)


## Route and passengers for the day. The route is settled once the trip out is done.
static func day(ui: CareerUi) -> void:
	var c := ui.career
	var now := c.route_now()
	var back := c.way_back(now)
	var own := not c.active_car().is_empty()
	var about: String = Route.ALL[now].about
	if not own:
		about = "The owner sends his matatu to %s." % Route.ALL[Route.FIRST].name
	elif back:
		about = "Drive back to town to end the day. Tomorrow you can pick another route."
	var v := ui._card("Day %d, %s" % [c.standing.days + 1, "evening" if back else "morning"], about, "Back to town" if back else "To %s" % Route.ALL[now].name, CareerUi.SOFT)
	if own and not back:
		var r := ui._row(v)
		for id: String in Route.ALL:
			if c.route_open(id):
				CareerUi.button(r, Route.ALL[id].name, func() -> void: c.pick_route(id), id == now)
	for id: String in Route.ALL:
		if not c.route_open(id):
			CareerUi.text(v, "%s opens %s" % [Route.ALL[id].name, c.route_needs(id)], 20, CareerUi.SOFT, true)
	if own and not c.is_psv(c.active_car()):
		return
	CareerUi.text(v, "Who gets in", 22, Color.WHITE)
	var who := ui._row(v)
	for all: bool in [false, true]:
		CareerUi.button(who, "Anyone who pays" if all else "Only for my route", func() -> void: c.pick_riders(all), c.standing.anyone == all)
	CareerUi.text(v, "People for other places fill empty seats and pay more, but each one costs %d reputation." % Standing.WRONG if c.standing.anyone
		else "People stay happy when you take them where they are going.", 20, CareerUi.BAD if c.standing.anyone else CareerUi.SOFT, true)
	PassengerUi.fares(ui, v)


## How it works, on the Record page.
static func about(ui: CareerUi) -> void:
	var s := ui.career.standing
	var gets := "People are avoiding your matatu."
	if s.rep >= Standing.TIERS[2][0]:
		gets = "Cars cost you %d%% less, %d more wait for you at every stage, and they get in faster." % [int(round(s.tier()[2] * 100.0)), s.tier()[3]]
	elif s.rep >= Standing.TIERS[1][0]:
		gets = "People don't know you yet."
	var next := s.next_tier()
	if not next.is_empty():
		gets += " %s starts at %d." % [next[1], next[0]]
	ui._card("Reputation: %d of 100" % s.rep, gets + " Gentle, punctual trips raise it. Fines, missed stops and wrong passengers lower it.", s.label(), CareerUi.BAD if s.rep < 20 else CareerUi.GOOD)
	ui._card("Level %d" % s.level(), "Every passenger taken to the right stop, gentle driving and trips without fines bring you closer to level %d. Longer routes open as you go up." % (s.level() + 1), "%d of %d" % [s.xp, Standing.xp_for(s.level() + 1)], CareerUi.SOFT)
	var b := ui.career.story.boost
	var v := ui._card("Double XP", "Doing something you don't have to makes every trip and shift count double for a while. The clock only runs while you work, so it waits for you.", b.clock() if b.on() else "Off", CareerUi.GOOD if b.on() else CareerUi.SOFT)
	for way: Array in Boost.WAYS:
		var row := HBoxContainer.new()
		v.add_child(row)
		CareerUi.text(row, way[0], 20, Color.WHITE, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CareerUi.text(row, "%d min" % way[1], 20, CareerUi.GOOD)
	PassengerUi.comments(ui)


## The price tag of a car, with what a good name saves.
static func discount(ui: CareerUi) -> void:
	var off := int(round(ui.career.standing.tier()[2] * 100.0))
	if off > 0:
		CareerUi.text(ui._list, "Your good name takes %d%% off every car." % off, 22, CareerUi.GOOD, true)
