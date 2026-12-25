class_name YardUi
extends RefCounted
## The used-vehicle yard on the Buy page.

static var _said := {}       # offer -> the seller's last words
static var _voice: AudioStreamPlayer


static func show(ui: CareerUi) -> void:
	var c := ui.career
	var yard := c.yard
	yard.stock(c)
	CareerUi.text(ui._list, "Used-vehicle yard", 26, CareerUi.YELLOW)
	CareerUi.text(ui._list, "Cheaper, but look before you pay. Each check and each offer costs the seller some patience. New cars come in %d %s." % [yard.left, "trip" if yard.left == 1 else "trips"], 20, CareerUi.SOFT, true)
	for i in yard.offers.size():
		_offer(ui, yard.offers[i])
	if yard.offers.is_empty():
		CareerUi.text(ui._list, "The yard is empty today.", 20, CareerUi.SOFT)


static func _offer(ui: CareerUi, o: Dictionary) -> void:
	var c := ui.career
	var v := ui._card("%s, used" % CarData.CARS[o.id].name, "%s sells it. Before that: %s. %s km, wear %d%%." % [o.seller, ", ".join(o.owners), Career.cash(int(o.km)), o.wear], CareerUi.ksh(o.price))
	for how: String in o.seen:
		var bad: bool = o.fault != "" and UsedYard.FAULTS[o.fault][1] == how
		CareerUi.text(v, UsedYard.finding(o, how), 20, CareerUi.BAD if bad else CareerUi.GOOD, true)
	if UsedYard.found(o):
		CareerUi.text(v, "%s. Putting it right costs %s." % [UsedYard.FAULTS[o.fault][0], CareerUi.ksh(UsedYard.fix_cost(o.id, o.fault))], 20, CareerUi.BAD, true)
	var key := "%s%s%d" % [o.seller, o.id, int(o.km)]
	if _said.has(key):
		CareerUi.text(v, _said[key], 20, Color.WHITE, true)
	CareerUi.text(v, "The seller's patience: %d of %d" % [o.patience, UsedYard.PATIENCE] if o.patience > 0 else "The seller has had enough. Take it or leave it.", 20, CareerUi.SOFT, true)
	var r := ui._row(v)
	if o.patience > 0:
		for how: String in UsedYard.CHECKS:
			if how in o.seen:
				continue
			CareerUi.button(r, UsedYard.CHECKS[how][0], func() -> void:
				c.yard.check(o, how)
				if how == "listen":
					_listen(ui, o.fault)
				_redraw(ui), false, 20)
		CareerUi.button(r, "Bargain", func() -> void:
			_said[key] = c.yard.bargain(c, o)
			_redraw(ui), false, 20)
	var why := c.why_no_car()
	if why == "" and c.money < o.price:
		why = "You need %s more" % CareerUi.ksh(o.price - c.money)
	CareerUi.button(r, "Buy it", func() -> void:
		var name: String = CarData.CARS[o.id].name
		if c.buy_used(o):
			ui._note = "%s is yours. Hongera, and good luck." % name
			ui._draw_page(), true, 20).disabled = why != ""
	if why != "":
		CareerUi.text(v, why, 20, CareerUi.BAD, true)


static func _redraw(ui: CareerUi) -> void:
	ui.career.store()
	var at := ui._scroll.scroll_vertical
	ui._draw_page()
	ui._scroll.set_deferred("scroll_vertical", at)


static func _listen(ui: CareerUi, fault: String) -> void:
	if not is_instance_valid(_voice):
		_voice = AudioStreamPlayer.new()
		_voice.volume_db = -8.0
		ui.add_child(_voice)
	_voice.stream = engine(fault)
	_voice.play()


## Three seconds of the engine: a start, an idle and one rev. A bad one knocks, a worn gearbox whines.
static func engine(fault: String) -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 3
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var turn := 0.0
	var low := 0.0
	for i in n:
		var t := i / float(rate)
		var rev := smoothstep(1.3, 1.9, t) * (1.0 - smoothstep(2.2, 2.8, t))
		turn += (13.0 + 30.0 * rev) / rate
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.12)
		var x := 0.0
		for h: Array in [[2.0, 0.5], [4.0, 0.28], [6.0, 0.16], [1.0, 0.16]]:
			x += sin(TAU * turn * h[0]) * h[1]
		x += low * 0.5 * (0.6 + rev)
		if fault == "engine":
			var u := fmod(turn, 1.0)
			x += sin(TAU * 620.0 * u / (13.0 + 30.0 * rev)) * exp(-u * 9.0) * 0.9
		elif fault == "gears":
			x += sin(TAU * turn * 31.0) * (0.12 + 0.35 * rev)
			var k := t - 1.35
			if k > 0.0:
				x += rng.randf_range(-1.0, 1.0) * exp(-k * 45.0) * 1.2
		x *= minf(t * 6.0, 1.0) * clampf((3.0 - t) * 6.0, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(x * 0.5, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
