class_name PhoneUi
## The player's phone, on its own page of the career screen: a row of apps, and the open one below.

const APPS := [["jobs", "Crew chat"], ["home", "Mum"], ["chama", "Chama"]]

static var app := "jobs"


## The tab for the career screen, or nothing before the first shift.
static func tab(c: Career) -> Array:
	if Story.work_done(c) == 0:
		return []
	var n := c.story.unread(c)
	return ["phone", "Phone (%d)" % n if n > 0 else "Phone"]


static func page(ui: CareerUi) -> void:
	var c := ui.career
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	ui._list.add_child(row)
	for a: Array in APPS:
		var n := _count(c, a[0])
		CareerUi.button(row, "%s (%d)" % [a[1], n] if n > 0 else a[1], func() -> void:
			app = a[0]
			if app == "home":
				c.story.family.read = c.story.family.step
			ui._draw_page(), app == a[0], 21)
	match app:
		"home": _home(ui)
		"chama": _chama(ui)
		_: _jobs(ui)


static func _count(c: Career, id: String) -> int:
	match id:
		"jobs": return c.story.jobs.ready()
		"home": return int(c.story.family.calling(c))
		"chama": return int(c.story.chama.due())
	return 0


static func bar(v: VBoxContainer, part: float) -> void:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 8)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.max_value = 1.0
	b.step = 0.001
	b.value = part
	b.add_theme_stylebox_override("fill", CareerUi.box(Hud.YELLOW, 4))
	b.add_theme_stylebox_override("background", CareerUi.box(Color(1, 1, 1, 0.15), 4))
	v.add_child(b)


## A chat bubble. `mine` puts it on the right.
static func bubble(ui: CareerUi, who: String, words: String, mine := false) -> VBoxContainer:
	var side := MarginContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_PASS
	side.add_theme_constant_override("margin_left", 130 if mine else 0)
	side.add_theme_constant_override("margin_right", 0 if mine else 90)
	ui._list.add_child(side)
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := CareerUi.box(Color("24523d") if mine else Color("2b3038"), 12)
	st.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", st)
	side.add_child(pc)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	if who != "":
		CareerUi.text(v, who, 20, Hud.YELLOW)
	CareerUi.text(v, words, 23, Color.WHITE, true)
	return v


static func _jobs(ui: CareerUi) -> void:
	var c := ui.career
	var jobs := c.story.jobs
	jobs.morning(c)
	CareerUi.text(ui._list, "Three small jobs from the crew. They wait until you finish them, and new ones come in the morning.", 20, CareerUi.SOFT, true)
	for s in jobs.slots:
		var j: Array = CrewJobs.JOBS[s.id]
		var v := bubble(ui, j[0], j[1])
		bar(v, s.done / float(j[3]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		CareerUi.text(row, "%d of %d" % [s.done, j[3]], 21, CareerUi.SOFT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if jobs.finished(s):
			CareerUi.button(row, "Collect %s" % CareerUi.ksh(s.pay), func() -> void: jobs.collect(c, s.id), true, 21)
		else:
			CareerUi.text(row, "Pays %s" % CareerUi.ksh(s.pay), 21, CareerUi.GOOD)
			if jobs.swaps > 0:
				CareerUi.button(row, "Not this one", func() -> void: jobs.swap(c, s.id), false, 19)
	if jobs.slots.size() < CrewJobs.SLOTS:
		CareerUi.text(ui._list, "The next one comes in the morning.", 20, CareerUi.SOFT, true)


static func _home(ui: CareerUi) -> void:
	var c := ui.career
	var f := c.story.family
	if not f.open(c):
		CareerUi.text(ui._list, "Mum has your new number. She will ring once you have settled in.", 21, CareerUi.SOFT, true)
		return
	for i in range(maxi(0, f.step - 1), f.step):
		bubble(ui, "Mum", Family.PLANS[i][4])
	bubble(ui, "Mum", f.message())
	f.read = f.step
	if f.finished():
		ui._card("Everything is paid for", "You sent %s home over the years. Tips are %d%% higher, because a light heart shows." % [CareerUi.ksh(f.sent), int(round(f.bonus() * 100.0))])
		return
	var plan := f.plan()
	var v := ui._card(plan[0], "", "%s of %s" % [Career.cash(f.saved), CareerUi.ksh(plan[1])])
	bar(v, f.saved / float(plan[1]))
	var row := ui._row(v)
	var rest: int = plan[1] - f.saved
	for n: int in Family.AMOUNTS:
		if n < rest:
			CareerUi.button(row, "Send %s" % CareerUi.ksh(n), func() -> void: f.send(c, n), false, 21).disabled = c.money < n
	CareerUi.button(row, "Send the last %s" % CareerUi.ksh(rest), func() -> void: f.send(c, rest), c.money >= rest, 21).disabled = c.money < rest
	CareerUi.text(v, "Send when you can. Each finished plan adds %d%% to your tips, for good.%s" % [int(Family.TIPS * 100.0), " So far: %d%%." % int(round(f.bonus() * 100.0)) if f.step > 0 else ""], 20, CareerUi.SOFT, true)


static func _chama(ui: CareerUi) -> void:
	var c := ui.career
	var g := c.story.chama
	if not g.open(c):
		CareerUi.text(ui._list, "The crew runs a savings group. They invite people they have worked with for a while.", 21, CareerUi.SOFT, true)
		return
	var trust := "Trust %d of %d" % [g.trust, Chama.MOST_TRUST]
	if not g.on:
		bubble(ui, "Shiro", "Four of us put in the same money every round, and one takes the whole pot. After four rounds everybody has had it. You in?")
		if g.owed > 0:
			var v := ui._card("You still owe the group", "They covered for you. Settle it and you can join again.", CareerUi.ksh(g.owed), CareerUi.BAD)
			CareerUi.button(ui._row(v), "Settle it", func() -> void: g.settle(c), true).disabled = c.money < g.owed
			return
		var v := ui._card("Join a round", "A round lasts %d trips or shifts. Pay on time each time and you get a little extra at the end." % Chama.ROUND, trust, CareerUi.GOOD)
		for s: Array in Chama.STAKES:
			var why := g.why_not(c, s[0], s[1])
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			v.add_child(row)
			CareerUi.text(row, "%s each, pot of %s" % [CareerUi.ksh(s[0]), CareerUi.ksh(s[0] * 4)], 22, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			CareerUi.button(row, "Join" if why == "" else why, func() -> void: g.join(c, s[0]), why == "", 20).disabled = why != ""
		return
	var v := ui._card("Round %d of 4" % (g.turn + 1), "", "Pot %s" % CareerUi.ksh(g.pot()))
	for i in g.order.size():
		var who: String = Chama.MEMBERS[g.order[i]]
		var when := "had the pot" if i < g.turn else ("takes this one" if i == g.turn else "round %d" % (i + 1))
		if g.order[i] == 0:
			when = {"takes this one": "take this one"}.get(when, when)
		var row := HBoxContainer.new()
		v.add_child(row)
		var col := CareerUi.SOFT if i < g.turn else (Hud.YELLOW if i == g.turn else Color.WHITE)
		CareerUi.text(row, who, 23, col).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CareerUi.text(row, when, 21, col)
	var ends := "The round ends after %d more trip%s or shift%s." % [g.left, "" if g.left == 1 else "s", "" if g.left == 1 else "s"]
	if g.paid:
		CareerUi.text(v, "You have paid. " + ends, 21, CareerUi.GOOD, true)
	else:
		CareerUi.text(v, ends + (" You owe %s from before." % CareerUi.ksh(g.owed) if g.owed > 0 else ""), 21, CareerUi.SOFT, true)
		CareerUi.button(ui._row(v), "Pay %s" % CareerUi.ksh(g.bill()), func() -> void: g.pay(c), true).disabled = c.money < g.bill()
	CareerUi.text(v, trust, 20, CareerUi.SOFT)
