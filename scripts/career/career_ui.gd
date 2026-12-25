class_name CareerUi
extends CanvasLayer
## The screen between trips: work, garage, market, staff, property and driving record.

signal work_pressed(kind: String)   # "conduct" or "drive"
signal workshop_pressed(uid: int)

## The web address of the privacy policy. Google Play wants a link to it in the game. Empty: no link is shown.
const PRIVACY := ""

const INK := Hud.INK
const YELLOW := Hud.YELLOW
const SOFT := Board.SOFT
static var GOOD: Color:
	get: return Help.c("8fe0ae")
static var BAD: Color:
	get: return Help.c("ff9a8f")

const QUIZ := [
	["Which side of the road do you drive on in Kenya?", ["The left", "The right", "Whichever is empty"]],
	["What is the usual speed limit in town?", ["50 km/h", "80 km/h", "100 km/h"]],
	["What is the highest speed for a matatu on the highway?", ["80 km/h", "100 km/h", "110 km/h"]],
	["The light ahead is red and the road looks empty. What do you do?", ["Stop and wait for green", "Hoot and drive through", "Slow down and go"]],
	["A passenger waves between two stages. Where do you pick them up?", ["Only at a stage", "Right where they stand", "In the middle lane"]],
	["Your 14 seats are full and two more want to stand. What do you do?", ["Leave them for the next matatu", "Let them stand at the door", "Charge them double"]],
	["Traffic is stuck. May you drive on the pavement?", ["Never", "If you hoot first", "Only in the evening"]],
	["Your phone rings while you drive. What do you do?", ["Leave it until you have stopped", "Answer quickly", "Text back at the lights"]],
]

var career: Career
var tab := "work"
var lobby: Lobby             # shown in place of the pages, see main
var _root: Control
var _page: PanelContainer
var _home: Button
var _title: Label
var _money: Label
var _goal: Label
var _picking := false         # choosing a side job before the trip
var dreaming := false         # choosing what to save for
var dreams := DreamUi.new()
var shop: ShopUi
var _bar: ProgressBar
var _tabs: HBoxContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _foot: HBoxContainer
var _open_car := -1
var _open_book := -1
var _open_build := -1
var _quiz: Array = []
var _quiz_right := 0
var tab_buttons := {}                # id of a page -> its button
var _note := ""
var _confirm := ""


func setup(c: Career) -> void:
	career = c
	layer = 2
	add_child(dreams)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var panel := PanelContainer.new()
	_page = panel
	panel.anchor_bottom = 1.0
	panel.offset_left = 20.0
	panel.offset_top = 14.0
	panel.offset_bottom = -14.0
	panel.offset_right = 800.0
	panel.add_theme_stylebox_override("panel", box(Color(INK, 0.96), 10))
	_root.add_child(panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	panel.add_child(all)
	var head := _margin(all, 14, 12, 20, 10)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	head.add_child(top)
	_home = button(top, "", func() -> void: open("lobby"))
	_home.name = "Home"
	_home.custom_minimum_size = Vector2(66, 60)
	_home.icon = Board.sign_of("back")
	_home.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home.add_theme_constant_override("icon_max_width", 34)
	_title = text(top, "", 36, Color.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money = text(top, "", 34, YELLOW)
	var stripe := ColorRect.new()
	stripe.color = YELLOW
	stripe.custom_minimum_size.y = 8.0
	all.add_child(stripe)
	var rest := _margin(all, 20, 12, 20, 16)
	rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	rest.add_child(v)
	_goal = text(v, "", 20, SOFT)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bar = Board.bar()
	v.add_child(_bar)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 12
	v.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 10)
	v.add_child(_foot)
	career.changed.connect(func() -> void:
		if visible:
			_draw_later.call_deferred())
	visible = false


func _margin(parent: Node, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	for side: Array in [["left", left], ["top", top], ["right", right], ["bottom", bottom]]:
		m.add_theme_constant_override("margin_" + side[0], side[1])
	parent.add_child(m)
	return m


static func box(col: Color, radius: int) -> StyleBoxFlat:
	return Board.box(col, radius)


static func text(parent: Node, words: String, size: int, col: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if size >= Board.LARGE:
		Board.head(l, roundi(size * Board.WIDER))
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


static func button(parent: Node, words: String, action: Callable, main := false, size := 23) -> Button:
	var b := Button.new()
	b.text = words
	b.add_theme_font_size_override("font_size", roundi(size * Board.WIDER) if main else size)
	b.custom_minimum_size = Vector2(0, 60)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	Board.dress(b, main)
	Board.springy(b)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func open(which := "work") -> void:
	visible = true
	_picking = false
	dreaming = false
	tab = which
	_note = ""
	_scroll.scroll_vertical = 0
	_draw_page()


## Straight to the choice of side jobs, for one more trip.
func open_offers() -> void:
	open()
	if career.can_drive() and not career.broken(career.active_car()):
		_drive()


func _drive() -> void:
	career.hustle = ""
	if Hustle.ready(career):
		_picking = true
		_scroll.scroll_vertical = 0
		_draw_page()
	else:
		work_pressed.emit("drive")


func close() -> void:
	visible = false


## A block with a heading, a line of text and a row of buttons.
func _card(head: String, about: String, tag := "", tag_col := YELLOW) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := box(Board.CARD, 8)
	st.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", st)
	_list.add_child(pc)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	text(row, head, 26, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tag != "":
		text(row, tag, 24, tag_col)
	if about != "":
		text(v, about, 21, SOFT, true)
	return v


func _row(v: VBoxContainer) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 8)
	h.add_theme_constant_override("v_separation", 8)
	v.add_child(h)
	return h


static func ksh(n: int) -> String:
	return "KSh\u00a0" + Career.cash(n)


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _tab_list() -> Array:
	var out := [["work", "Jobs"]]
	if career.licensed:
		out.append(["garage", "Garage"])
		out.append(["buy", "Buy"])
	if career.is_owner():
		out.append(["staff", "Crew"])
	if career.licensed:
		out.append(["property", "Property"])
		out.append(["record", "Record"])
	if not PhoneUi.tab(career).is_empty():
		out.append(PhoneUi.tab(career))
	return out


## Not after the tester menu has stopped this game for another city, whose roads this career does not know.
func _draw_later() -> void:
	if can_process():
		_draw_page()


func in_lobby() -> bool:
	return visible and lobby != null and lobby.visible


func _draw_page() -> void:
	if lobby:
		lobby.visible = tab == "lobby" and _quiz.is_empty() and not _picking and not dreaming
		_page.visible = not lobby.visible
		if lobby.visible:
			lobby.draw()
			return
	var room := Board.notch(_root)
	_page.offset_left = maxf(20.0, room.x + 4.0)
	_page.offset_right = _page.offset_left + 780.0
	var at := _scroll.scroll_vertical
	_clear(_tabs)
	_clear(_list)
	_clear(_foot)
	_money.text = ksh(career.money)
	_goal.visible = true
	_heading()
	if not _quiz.is_empty():
		_bar.visible = false
		_quiz_page()
		return
	if _picking:
		_bar.visible = false
		_tabs.visible = false
		_title.text = "Pick your hustle"
		_goal.visible = false
		HustleUi.page(self)
		HustleUi.footer(self)
		Help.grow(_list)
		return
	if dreaming:
		_bar.visible = false
		_tabs.visible = false
		_title.text = "Pin your dream"
		_goal.text = "Pick the one thing you are saving for."
		dreams.page(self)
		dreams.footer(self)
		Help.grow(_list)
		return
	_bar.visible = true
	tab_buttons.clear()
	for t: Array in _tab_list():
		tab_buttons[t[0]] = button(_tabs, t[1], func() -> void:
			tab = t[0]
			_confirm = ""
			_note = ""
			_scroll.scroll_vertical = 0
			_draw_page(), t[0] == tab, 22)
		tab_buttons[t[0]].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.visible = _tabs.get_child_count() > 1
	if _note != "":
		text(_list, _note, 22, GOOD, true)
	match tab:
		"garage": _garage()
		"buy": _buy()
		"staff": _staff()
		"property": _property()
		"record": _record()
		"phone": PhoneUi.page(self)
		_:
			_work()
			if PRIVACY != "":
				button(_row(_list), "Privacy policy", func() -> void: OS.shell_open(PRIVACY))
	_footer()
	Help.grow(_list)
	_scroll.set_deferred("scroll_vertical", at)


func rank() -> String:
	var c := career
	if c.suspended > 0:
		return "Suspended"
	if not c.licensed:
		return "Conductor"
	if not c.is_owner():
		return "Hired driver"
	var psv := c.cars.filter(func(x: Dictionary) -> bool: return c.can_work(x)).size()
	return "Transport boss" if psv >= 5 else ("Fleet owner" if psv >= 2 else "Matatu owner")


func _heading() -> void:
	var c := career
	if c.suspended > 0:
		_title.text = rank()
		_goal.text = "Your licence is suspended. Work %d more shift%s as a conductor to get it back." % [c.suspended, "" if c.suspended == 1 else "s"]
		_bar.value = 0.0
	elif not c.licensed:
		_title.text = rank()
		_goal.text = "Goal: your driving licence"
		_bar.value = maxf(c.money / float(Career.LICENCE_COST), minf(c.shifts / float(Journey.HELPS_AFTER), 1.0))
	elif not c.is_owner():
		var need := c.deposit(CarData.FIRST)
		_title.text = rank()
		_goal.text = "Goal: your own matatu. Save %s and earn %d good trips (you have %d)" % [ksh(need), Career.TRUST_NEEDED, mini(c.trust, Career.TRUST_NEEDED)]
		_bar.value = minf(c.money / float(need), 1.0) * 0.5 + minf(c.trust / float(Career.TRUST_NEEDED), 1.0) * 0.5
	else:
		var psv := c.cars.filter(func(x: Dictionary) -> bool: return c.can_work(x)).size()
		_title.text = rank()
		if psv >= 5:
			EmpireUi.goal(self)
			return
		_goal.text = "Goal: run five matatus (you have %d)" % psv
		_bar.value = psv / 5.0


func _work() -> void:
	var c := career
	TripSave.card(self)
	PhoneUi.today(self)
	for n: String in c.news:
		text(_list, n, 21, Color("ffe2a0"), true)
	if c.waiting_money != 0:
		var v := _card("Crews and rent", "Earned while you were busy." if c.waiting_money > 0 else "Your crews spent more than they earned. Check their wages and repairs.", ksh(c.waiting_money), GOOD if c.waiting_money > 0 else BAD)
		button(_row(v), "Collect" if c.waiting_money > 0 else "Pay the bill", func() -> void:
			c.news.clear()
			c.collect(), true)
	elif PhoneLink.here() and not Help.notice and Reminder.works(c):
		text(_list, "Want to know when your crews' earnings are full? Turn on the reminder in the settings.", 20, SOFT, true)
	PassengerUi.lost(self)
	if c.shifts + c.trips > 0:
		dreams.card(self)
		StandingUi.summary(self)
		EmpireUi.hints(self)
	if not c.licensed:
		if c.shifts == 0:
			_card("New in town", ("It was only a dream: Dhahabu, the highway, the cameras. " if c.opened else "") + "You came to Nairobi with one bag and a phone number. Your friend Otis lets you sleep on his couch and has found you work as a conductor on the matatu to Kasarani.")
		var v := _card("Conductor shift", "Call out the route, collect fares and give the right change. Pay is %s, and up to %s more for accurate change." % [ksh(Career.CONDUCTOR_PAY), ksh(100)], "%d done" % c.shifts)
		button(_row(v), "Start shift", func() -> void: work_pressed.emit("conduct"), true)
		var price := Journey.licence_price(c)
		v = _card("Driving lessons and licence", "Learn the road rules, pass a short test, and Otis's boss will let you drive." + (" You pay %s and Otis puts in the rest." % ksh(price) if price < Career.LICENCE_COST else " After two shifts Otis puts in what is missing." if c.shifts < Journey.HELPS_AFTER else ""), ksh(Career.LICENCE_COST))
		var b := button(_row(v), "Take the test", start_quiz, c.money >= price)
		b.disabled = c.money < price
		return
	if c.suspended == 0:
		var car := c.active_car()
		EmpireUi.convoy(self)
		StandingUi.day(self)
		if car.is_empty():
			_card("The owner's matatu", "Bring home the target of %s. What is left is yours, and so are the fines." % ksh(Trip.TARGET), "Good trips: %d" % c.trust)
		elif not c.is_psv(car):
			_card(c.title(car), "A free drive in your own car. No passengers, no target, only fuel.", "Fuel %s" % ksh(c.trip_fuel(car)))
		else:
			var costs := "Every trip costs about %s in fuel and %s to the SACCO%s." % [ksh(c.trip_fuel(car)), ksh(Estate.fee(c)), ", plus a %s loan payment" % ksh(mini(car.pay, car.loan)) if car.loan > 0 else ""]
			var v := _card(c.title(car), costs, "Wear %d%%" % car.wear, BAD if car.wear > 60.0 else SOFT)
			if car.wear >= 1.0:
				button(_row(v), "Repair %s" % ksh(c.repair_cost(car)), func() -> void: c.repair(car.uid)).disabled = c.money <= 0
			RoadworthyUi.card(self, car)
		PassengerUi.night(self)
		if not car.is_empty():
			var free := _card("Free roam", "Drive any road you like, turn round where you want and look for hidden cars. It costs fuel, and the day waits for you.", "Your car", SOFT)
			button(_row(free), "Drive freely", func() -> void: work_pressed.emit("roam")).disabled = c.broken(car)
		if c.is_owner():
			for other in c.cars:
				if other.uid != c.active and c.restoring.whole(other.uid):
					var v2 := _card(c.title(other), _where(other))
					button(_row(v2), "Drive this one", func() -> void: c.drive_car(other.uid))
			if not car.is_empty():
				var v3 := _card("Otis's shift", "Short of cash? Drive the owner's matatu for a day.")
				button(_row(v3), "Take his shift", func() -> void: c.drive_car(-1))
	var v4 := _card("Conductor shift", "Steady pay: %s and a bonus for accurate change." % ksh(Career.CONDUCTOR_PAY))
	button(_row(v4), "Start shift", func() -> void: work_pressed.emit("conduct"), c.suspended > 0)


## Does what a step of the first days asks for, see Journey.objective().
func start_step(kind: String) -> void:
	if kind in ["licence", "dream"] and tab == "lobby":
		open("work")
	match kind:
		"licence": start_quiz()
		"drive": _drive()
		"dream":
			dreaming = true
			_scroll.scroll_vertical = 0
			_draw_page()
		_: work_pressed.emit(kind)


func _where(car: Dictionary) -> String:
	var d := career.crew(car.uid, "driver")
	if not career.restoring.whole(car.uid):
		return "Found by the road, and waiting for its parts."
	if not career.is_psv(car):
		return "Parked. " + str(career.info(car).get("about", ""))
	if car.uid == career.active:
		return "You drive this one."
	if career.broken(car):
		return "Broken down. It needs repairs."
	return "Parked. It needs a driver to earn." if d.is_empty() else "On the road with %s." % d.name


func _garage() -> void:
	var c := career
	text(_list, "Parking places: %d of %d used" % [c.cars.size(), c.places()], 22, SOFT)
	for id: String in c.held:
		_card(CarData.CARS[id].name, "Otis is keeping it for you. Free or buy a parking place.", "Waiting")
	if c.cars.is_empty():
		_card("Empty for now", "Your first matatu will stand here. Look under Buy.")
	if c.repairs == 0 and c.cars.any(func(x: Dictionary) -> bool: return x.wear >= 1.0):
		text(_list, "Otis knows a mechanic. Your first full repair is half price.", 20, GOOD, true)
	for car in c.cars:
		var open_now: bool = car.uid == _open_car
		var v := _card(c.title(car), _where(car), "Wear %d%%" % car.wear, BAD if car.wear > 60.0 else SOFT)
		if car.loan > 0:
			text(v, "Loan left: %s, %s a trip" % [ksh(car.loan), ksh(car.pay)], 21, SOFT)
		if c.is_psv(car):
			var n := c.fans.count(car.uid)
			text(v, "%s fans. %s" % [Career.cash(n), Fans.LEVELS[Fans.level(n)][1]], 21, SOFT)
		var r := _row(v)
		button(r, "Workshop", func() -> void: workshop_pressed.emit(int(car.uid)), true)
		button(r, "Close" if open_now else "Upgrades and name", func() -> void:
			_open_car = -1 if open_now else int(car.uid)
			_draw_page())
		if car.wear >= 1.0:
			button(r, "Repair %s" % ksh(c.repair_cost(car)), func() -> void: c.repair(car.uid)).disabled = c.money <= 0
		if car.wear >= 50.0 and shop != null and shop.reward_ready():
			button(r, "Watch an ad, free repair", func() -> void: shop.watch(func() -> void: c.mend(car.uid)))
		if car.loan > 0:
			button(r, "Clear loan", func() -> void: c.clear_loan(car.uid)).disabled = c.money < car.loan
		var key := "sell%d" % car.uid
		var gets := c.value(car) - int(car.loan)
		button(r, "Tap again to sell" if _confirm == key else ("Sell for %s" % ksh(gets) if gets >= 0 else "Sell and pay %s" % ksh(-gets)), func() -> void:
			if _confirm == key:
				_confirm = ""
				c.sell_car(car.uid)
			else:
				_confirm = key
				_draw_page()).disabled = c.money + gets < 0
		var reading: bool = car.uid == _open_book
		button(r, "Close logbook" if reading else "Logbook", func() -> void:
			_open_book = -1 if reading else int(car.uid)
			_draw_page())
		if reading:
			c.logbook.show(self, v, car)
		if not c.restoring.whole(car.uid):
			c.restoring.show(self, v, car)
		if c.yard.fault(car.uid) != "":
			var bad := c.yard.fault(car.uid)
			text(v, UsedYard.FAULTS[bad][0], 21, BAD)
			button(r, "Put it right, %s" % ksh(UsedYard.fix_cost(car.id, bad)), func() -> void: c.fix_fault(car.uid)).disabled = c.money < UsedYard.fix_cost(car.id, bad)
		if c.can_work(car):
			var building: bool = car.uid == _open_build
			button(r, "Close build" if building else "Launch it!" if c.nganya.can_launch(car.uid) else "Build a nganya", func() -> void:
				_open_build = -1 if building else int(car.uid)
				_draw_page(), c.nganya.can_launch(car.uid))
			if building:
				NganyaUi.show(self, v, car)
		if open_now:
			_workshop(car, v)


func _workshop(car: Dictionary, v: VBoxContainer) -> void:
	var c := career
	for id: String in Career.UPGRADES:
		var u: Array = Career.UPGRADES[id]
		var lv := c.level(car, id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		v.add_child(h)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(words)
		text(words, "%s  %d/%d" % [u[0], lv, Career.MAX_LEVEL], 23, Color.WHITE)
		text(words, u[2], 19, SOFT, true)
		if lv >= Career.MAX_LEVEL:
			text(h, "Full", 22, GOOD)
		else:
			var cost := c.upgrade_cost(car, id)
			button(h, ksh(cost), func() -> void: c.upgrade(car.uid, id), c.money >= cost).disabled = c.money < cost
	text(v, "Name on the back", 23, Color.WHITE)
	var edit := LineEdit.new()
	edit.text = car.name
	edit.max_length = 16
	edit.placeholder_text = "Give it a name"
	edit.custom_minimum_size = Vector2(0, 56)
	edit.add_theme_font_size_override("font_size", 24)
	edit.text_submitted.connect(func(t: String) -> void: c.rename(car.uid, t))
	edit.focus_exited.connect(func() -> void:
		if edit.text.strip_edges() != car.name:
			c.rename(car.uid, edit.text))
	v.add_child(edit)


func _buy() -> void:
	var c := career
	StandingUi.discount(self)
	for id: String in CarData.CARS:
		var car: Dictionary = CarData.CARS[id]
		if car.hidden or not ResourceLoader.exists("res://assets/models/%s.glb" % car.model):
			continue
		var v := _card(car.name, "%s %d seats, top speed %d km/h." % [car.about, car.seats, car.top_speed * 3.6], ksh(c.price(id)))
		var why := c.why_not_buy(id, true)
		var r := _row(v)
		button(r, "Deposit %s" % ksh(c.deposit(id)), func() -> void:
			if c.buy_car(id, true):
				_note = "Hongera! The keys are yours. Pay %s a trip for %d trips." % [ksh(c.cars[-1].pay), Career.LOAN_TRIPS], why == "").disabled = why != ""
		button(r, "Pay it all", func() -> void:
			if c.buy_car(id, false):
				_note = "Hongera! Paid in full. The keys are yours.").disabled = c.why_not_buy(id, false) != ""
		if why != "":
			text(v, why, 20, BAD, true)
	YardUi.show(self)
	text(_list, "Some cars are never for sale. Keep your eyes on the roadside.", 20, SOFT, true)
	text(_list, "Garages", 26, YELLOW)
	for id: String in Career.GARAGES:
		var g: Array = Career.GARAGES[id]
		_offer(g[0], "Room for %d more cars." % g[2] + (" Your mechanics mend the crews' matatus before they break down, and every repair is half price." if id == "service" else ""), g[1], id in c.garages, func() -> void: c.buy_garage(id))


func _offer(head: String, about: String, price: int, owned: bool, action: Callable) -> VBoxContainer:
	var v := _card(head, about, "Yours" if owned else ksh(price), GOOD if owned else YELLOW)
	if not owned:
		button(_row(v), "Buy", action, career.money >= price).disabled = career.money < price
	return v


func _property() -> void:
	var c := career
	text(_list, "Home", 26, YELLOW)
	var now: Array = Career.HOMES[c.home]
	var here := _card(now[0], now[4], "You live here", GOOD)
	if c.home >= Estate.VILLA:
		text(here, "%d restored hidden car%s on show: visitors pay %s a trip." % [Estate.on_show(c), "" if Estate.on_show(c) == 1 else "s", ksh(Estate.visitors(c))], 21, SOFT, true)
	if c.home + 1 < Career.HOMES.size():
		var next: Array = Career.HOMES[c.home + 1]
		var v := _offer(next[0], next[4], next[1], false, func() -> void: c.buy_home())
		dreams._picture(v, "home:%d" % (c.home + 1))
		var shot: TextureRect = v.get_child(-1)
		shot.custom_minimum_size.y = 250.0
		v.move_child(shot, 1)
	text(_list, "Property that earns", 26, YELLOW)
	for id: String in Career.PROPERTY:
		var p: Array = Career.PROPERTY[id]
		_offer(p[0], Estate.about(c, id), p[1], id in c.property, func() -> void: c.buy_property(id))


func _staff() -> void:
	var c := career
	if not EmpireUi.crew_pages(self):
		return
	EmpireUi.newcomer(self)
	text(_list, "A hired driver earns on a matatu you are not driving. A conductor fills more seats. Pay them fairly or they leave.", 20, SOFT, true)
	for p in c.staff:
		var car := c.car_by(p.car)
		var habit: Array = Career.HABITS[p.habit]
		var mood := "Happy" if p.mood > 65.0 else ("Fine" if p.mood > 40.0 else "Unhappy")
		var v := _card("%s, %s" % [p.name, p.role], "Skill %d of 5. %s: %s. %s" % [p.skill, habit[0], habit[1].to_lower(), "Works on %s." % c.title(car) if not car.is_empty() else ("Runs the whole fleet." if p.role == "manager" else ("At the driving school." if p.lessons > 0 else "Has no vehicle."))], mood, GOOD if p.mood > 40.0 else BAD)
		var r := _row(v)
		button(r, "-20", func() -> void: c.set_wage(p.uid, p.wage - 20))
		text(r, "%s a trip\n(asks %s)" % [ksh(p.wage), Career.cash(p.ask)], 20, Color.WHITE)
		button(r, "+20", func() -> void: c.set_wage(p.uid, p.wage + 20))
		if p.role != "manager" and p.lessons == 0:
			button(r, "Move", func() -> void: c.next_post(p.uid))
		var key := "go%d" % p.uid
		button(r, "Tap again" if _confirm == key else "Let go", func() -> void:
			if _confirm == key:
				_confirm = ""
				c.let_go(p.uid)
			else:
				_confirm = key
				_draw_page())
		EmpireUi.training(self, p, v)
	text(_list, "Looking for work", 26, YELLOW)
	var full: bool = c.full_crew()
	if full:
		text(_list, "You have a full crew for every vehicle.", 20, SOFT)
	for p in c.hopefuls:
		var habit: Array = Career.HABITS[p.habit]
		var v := _card("%s, %s" % [p.name, p.role], "Skill %d of 5. %s: %s." % [p.skill, habit[0], habit[1].to_lower()], "%s a trip" % ksh(p.ask))
		button(_row(v), "Hire", func() -> void: c.hire(p.uid), true).disabled = full


func _record() -> void:
	var c := career
	EmpireUi.skills(self)
	StandingUi.about(self)
	_card("Demerit points: %d" % c.points, "10 points suspend your licence for six months, 14 for a year and 20 for two. Here that means %d, %d or %d conductor shifts. Every clean trip takes one point off, and ten in a row wipe them all." % [Career.SUSPENSIONS[2][1], Career.SUSPENSIONS[1][1], Career.SUSPENSIONS[0][1]], "%d clean" % c.clean_trips, GOOD)
	_card("Trips driven: %d" % c.trips, "Best comfort %d%%. Hidden cars found: %d of %d." % [c.best_comfort, c.found.size(), CarData.CARS.values().filter(func(x: Dictionary) -> bool: return x.hidden).size()])
	if c.record.is_empty():
		_card("No offences", "Safi. Keep it that way.")
	for o: Array in c.record:
		_card(o[0], "", ksh(int(o[1])), BAD)


func _footer() -> void:
	if not career.can_drive() or TripSave.footer(self):
		return
	var worn := career.broken(career.active_car())
	var b := button(_foot, "Repair it before you drive" if worn else "Drive", _drive, true, 26)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = worn


# ---- The licence test

func start_quiz() -> void:
	_quiz = QUIZ.duplicate()
	_quiz.shuffle()
	_quiz = _quiz.slice(0, 5)
	_quiz_right = 0
	_note = ""
	_draw_page()


func _quiz_page() -> void:
	_title.text = "Licence test"
	_goal.text = "Four right answers out of five to pass. You only pay when you pass."
	if _note != "":
		text(_list, _note, 22, SOFT, true)
	var q: Array = _quiz[0]
	text(_list, "Question %d of 5" % (6 - _quiz.size()), 22, YELLOW)
	text(_list, q[0], 30, Color.WHITE, true)
	var answers: Array = q[1].duplicate()
	answers.shuffle()
	for a: String in answers:
		button(_list, a, func() -> void: answer(a), false, 26).custom_minimum_size = Vector2(0, 76)


func answer(a: String) -> void:
	var right: String = _quiz[0][1][0]
	_quiz_right += 1 if a == right else 0
	_note = "Correct." if a == right else "Not quite. The answer is: %s." % right
	_quiz.pop_front()
	if _quiz.is_empty():
		if _quiz_right >= 4 and career.pay_for_licence():
			open("lobby")
			lobby.say("You passed with %d of 5. Karibu, dereva!" % _quiz_right)
			return
		else:
			_note = "%d of 5. Not this time. Read the answers and try again, it's free." % _quiz_right
		tab = "work"
	_draw_page()
