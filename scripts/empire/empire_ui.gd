class_name EmpireUi
## The long game's cards. CareerUi puts them on its pages.

static var page := "people"
static var moving := ""        # the city being looked at



## A free skill point and a visitor, on the Work page.
static func hints(ui: CareerUi) -> void:
	var n := ui.career.empire.skills.spare(ui.career)
	if n > 0:
		var v := ui._card("You have learned something", "Choose what you got better at.", "%d skill point%s" % [n, "" if n == 1 else "s"], CareerUi.GOOD)
		CareerUi.button(ui._row(v), "Choose a skill", func() -> void: ui.open("record"), true)
	if ui.career.empire.newcomer.asking():
		var v := ui._card("Someone is asking for you", "A young person with one bag is standing by your matatu.")
		CareerUi.button(ui._row(v), "Talk to them", func() -> void:
			page = "people"
			ui.open("staff"), true)


static func skills(ui: CareerUi) -> void:
	var c := ui.career
	var s := c.empire.skills
	var n := s.spare(c)
	var v := ui._card("What you are good at", "Every new level gives you one point.", "%d to spend" % n if n > 0 else "", CareerUi.GOOD)
	for id: String in DriverSkills.ALL:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		CareerUi.text(words, "%s  %d/%d" % [DriverSkills.ALL[id][0], s.of(id), DriverSkills.MOST], 23, Color.WHITE)
		CareerUi.text(words, DriverSkills.ALL[id][1], 19, CareerUi.SOFT, true)
		if s.of(id) >= DriverSkills.MOST:
			CareerUi.text(row, "Mastered", 22, CareerUi.GOOD)
		elif n > 0:
			CareerUi.button(row, "Learn", func() -> void: s.learn(c, id), true, 21)


static func newcomer(ui: CareerUi) -> void:
	var c := ui.career
	var n := c.empire.newcomer
	if n.asking():
		PhoneUi.bubble(ui, n.who, "Excuse me, boss. I finished school in November and came with one bag. They say you started on the door too. Is there work?")
		CareerUi.text(ui._list, "Hire %s and give one piece of advice for the first day:" % n.who, 21, CareerUi.SOFT, true)
		for i in Newcomer.ADVICE.size():
			CareerUi.button(ui._list, "\"%s\"" % Newcomer.ADVICE[i][0], func() -> void: n.hire(c, i), false, 22)
	elif n.state == "hired" and n.worked == 0:
		PhoneUi.bubble(ui, "", Newcomer.ADVICE[n.advice][0], true)
		PhoneUi.bubble(ui, n.who, Newcomer.ADVICE[n.advice][2])


## Training for one person, under their wage on the Crew page.
static func training(ui: CareerUi, p: Dictionary, v: VBoxContainer) -> void:
	var c := ui.career
	if p.role == "manager":
		CareerUi.text(v, "Gets %d%% more out of every crew and keeps their vehicles in order." % int(round(Ladder.bonus(p) * 100.0)), 20, CareerUi.GOOD, true)
		return
	var next: String = Ladder.STEPS[p.role][0]
	if p.lessons > 0:
		CareerUi.text(v, "Training as a %s: %d more trip%s." % [next, p.lessons, "" if p.lessons == 1 else "s"], 20, CareerUi.GOOD, true)
		return
	var why := Ladder.why_not(c, p)
	var row := ui._row(v)
	CareerUi.button(row, "Train as %s, %s" % [next, CareerUi.ksh(Ladder.STEPS[p.role][3])], func() -> void: c.empire.ladder.train(c, p.uid), why == "", 20).disabled = why != ""
	if why != "":
		CareerUi.text(row, why, 20, CareerUi.SOFT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif p.mood < Ladder.HAPPY and p.uid != c.empire.newcomer.uid:
		CareerUi.text(v, "%s is not happy here and may leave with what they learn. Pay above the asking price first." % p.name, 20, CareerUi.BAD, true)


## An invitation to lead the fleet somewhere, on the Work page.
static func convoy(ui: CareerUi) -> void:
	var c := ui.career
	var v := c.empire.convoy
	if not v.invited(c):
		return
	var roads := FleetBoard.open_roads(c)
	v.road = roads[v.led % roads.size()]
	var e: Array = Convoy.EVENTS[v.kind()]
	var card := ui._card(e[0], "\"%s\"" % e[1], "To %s" % Route.ALL[v.road].name, CareerUi.GOOD)
	CareerUi.text(card, "You lead and your crews follow. Go at their pace: the pay falls when the line breaks.%s The working day waits for you." % (" Best so far: %d%% together." % v.best if v.led > 0 else ""), 20, CareerUi.SOFT, true)
	var row := ui._row(card)
	for n in range(2, mini(Convoy.crews(c).size(), Convoy.MOST) + 1):
		CareerUi.button(row, "Take %d, up to %s" % [n, CareerUi.ksh(Convoy.full_pay(n))], func() -> void: ui.work_pressed.emit("convoy%d" % n), true, 21).disabled = c.broken(c.active_car())


## The choice at the top of the Crew page. False when another page than the crew itself is shown.
static func crew_pages(ui: CareerUi) -> bool:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	ui._list.add_child(row)
	for p: Array in [["people", "People"], ["board", "Morning board"], ["routes", "Routes"]]:
		CareerUi.button(row, p[1], func() -> void:
			page = p[0]
			ui._scroll.scroll_vertical = 0
			ui._draw_page(), page == p[0], 21).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match page:
		"board": _board(ui)
		"routes": _routes(ui)
	return page == "people"


static func _board(ui: CareerUi) -> void:
	var c := ui.career
	var b := c.empire.board
	if not FleetBoard.open(c):
		CareerUi.text(ui._list, "With %d matatus and a second route you can send each crew where the people are. You have %d matatu%s and %d route%s." % [FleetBoard.VEHICLES, c.cars.filter(c.can_work).size(),
			"" if c.cars.filter(c.can_work).size() == 1 else "s", FleetBoard.open_roads(c).size(), "" if FleetBoard.open_roads(c).size() == 1 else "s"], 21, CareerUi.SOFT, true)
		return
	if b._day < 0:
		b.after_round(c)
	if not b.last.is_empty():
		var v := ui._card("Yesterday you read %d of %d right" % [b.last.right, b.last.of], " ".join(b.last.lines), "+ %s" % CareerUi.ksh(b.last.pay) if b.last.pay > 0 else "", CareerUi.GOOD)
		if b.last.right == b.last.of and b.last.of > 1:
			CareerUi.text(v, "A perfect board. Perfect days so far: %d." % b.perfect, 20, CareerUi.GOOD)
	CareerUi.text(ui._list, "What people say this morning", 26, CareerUi.YELLOW)
	for h in b.heard:
		var s: Array = b.score.get(h.who, [0, 0])
		var v := PhoneUi.bubble(ui, h.who, FleetBoard.words(h))
		if s[1] > 0:
			CareerUi.text(v, "Right %d of %d times" % s, 19, CareerUi.SOFT)
	CareerUi.text(ui._list, "%s Big vehicles win and lose the most on busy and quiet roads.%s" % ["It is raining." if b.wet else "The sky is clear.", " Only careful drivers do well on wet dirt." if b.wet else ""], 20, CareerUi.SOFT, true)
	CareerUi.text(ui._list, "Where they drive today", 26, CareerUi.YELLOW)
	var fleet := FleetBoard.working(c)
	if fleet.is_empty():
		CareerUi.text(ui._list, "Nobody drives for you yet. Hire a driver on the People page.", 21, CareerUi.SOFT, true)
	for car in fleet:
		var d := c.crew(car.uid, "driver")
		var v := ui._card(c.title(car), "", "%s, %s" % [d.name, Career.HABITS[d.habit][0].to_lower()], CareerUi.SOFT)
		CareerUi.text(v, "%d seats%s" % [c.info(car).seats, ". Needs a repair first" if c.broken(car) else ""], 20, CareerUi.BAD if c.broken(car) else CareerUi.SOFT)
		var row := ui._row(v)
		for id: String in FleetBoard.open_roads(c):
			CareerUi.button(row, Route.ALL[id].name, func() -> void: b.send(c, car.uid, id), b.road_of(c, car) == id, 21)


static func _routes(ui: CareerUi) -> void:
	var c := ui.career
	var t := c.empire.turf
	CareerUi.text(ui._list, "Full, gentle and punctual trips take passengers from the other SACCOs, and crews hold on to them. Whoever leads a road gets the best bay: more people waiting, and crews earn a tenth more.", 20, CareerUi.SOFT, true)
	for id: String in Route.ALL:
		if not c.route_open(id):
			ui._card(Route.ALL[id].name, "Opens %s." % c.route_needs(id))
			continue
		var tag := "Won" if id in t.won else ("You lead" if t.leads(id) else "Win it at %d%%: %s" % [int(Turf.CROWN), CareerUi.ksh(Turf.prize(id))])
		var v := ui._card(Route.ALL[id].name, "", tag, CareerUi.GOOD if t.leads(id) else CareerUi.SOFT)
		for r: Array in t.table(id, "You", c.empire.ladder.rivals):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			v.add_child(row)
			var who := CareerUi.text(row, r[0], 21, CareerUi.YELLOW if r[2] else Color.WHITE)
			who.custom_minimum_size.x = 230.0
			var hold := VBoxContainer.new()
			hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hold.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_child(hold)
			PhoneUi.bar(hold, r[1] / 100.0)
			if not r[2]:
				hold.get_child(0).modulate = Color(0.55, 0.6, 0.7)
			CareerUi.text(row, "%d%%" % int(round(r[1])), 21, CareerUi.SOFT).custom_minimum_size.x = 60.0
	_cities(ui)


## The way to another city, under the roads of this one.
static func _cities(ui: CareerUi) -> void:
	var c := ui.career
	var t := c.empire.cities
	CareerUi.text(ui._list, "Another city", 26, CareerUi.YELLOW)
	if not t.behind.is_empty():
		CareerUi.text(ui._list, "Your people in %s send you %s after every trip." % [" and ".join(t.behind.map(func(id: String) -> String: return Route.CITIES[id][0])), CareerUi.ksh(t.sends())], 20, CareerUi.GOOD, true)
	var why := Cities.why_not(c)
	if why != "":
		ui._card("Start again somewhere new", "With a real empire behind you, you can begin again in Mombasa or Kisumu with one skill mastered for good. " + why)
		return
	for id: String in Route.CITIES:
		if id == c.city:
			continue
		var v := ui._card(Route.CITIES[id][0], Route.CITIES[id][3])
		if moving != id:
			CareerUi.button(ui._row(v), "Begin again here", func() -> void:
				moving = id
				ui._draw_page(), true)
			continue
		CareerUi.text(v, "Your vehicles, money, homes, crew, level and roads here stay behind, and this can't be undone. Your people run it all and send %s after every trip. You arrive with a licence, %s, your phone and titles, and one skill mastered. Which one?" % [CareerUi.ksh(Cities.SENDS + Cities.ESTATE * Estate.owned(c)), CareerUi.ksh(Cities.POCKET)], 20, CareerUi.SOFT, true)
		var row := ui._row(v)
		for s: String in DriverSkills.ALL:
			if s in c.empire.skills.kept:
				continue
			CareerUi.button(row, "Tap again to leave" if ui._confirm == "move" + s else DriverSkills.ALL[s][0], func() -> void:
				if ui._confirm == "move" + s:
					ui._confirm = ""
					moving = ""
					page = "people"
					t.move(c, id, s)
				else:
					ui._confirm = "move" + s
					ui._draw_page(), ui._confirm == "move" + s, 21)
		CareerUi.button(row, "Stay in %s" % Route.CITIES[c.city][0], func() -> void:
			moving = ""
			ui._confirm = ""
			ui._draw_page(), false, 21)


## The goal once the fleet has five matatus.
static func goal(ui: CareerUi) -> void:
	var t := ui.career.empire.turf
	var all := Route.ALL.size()
	ui._goal.text = "Goal: win every road (you hold %d of %d). See Crew, Routes" % [t.won.size(), all] if t.won.size() < all else "Every road is yours. Another city is calling. See Crew, Routes"
	ui._bar.value = t.won.size() / float(all)
