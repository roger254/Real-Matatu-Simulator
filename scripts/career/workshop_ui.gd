class_name WorkshopUi
extends CanvasLayer
## The workshop: try any part on your car, turn the car round, and pay only for what you keep.

const VIEWS := {      # how far the car is turned, camera height, distance as a share of the car's length, height looked at
	"side": [-0.6, 1.9, 2.0, 0.95], "front": [-1.1, 1.5, 1.8, 0.85], "back": [1.0, 1.8, 1.65, 0.95], "high": [-0.7, 4.0, 1.9, 1.4], "wheel": [-0.25, 0.8, 0.72, 0.45], "inside": [0.0, 1.5, 1.0, 0.9],
}
const WIDE := 600.0

var main: Node
var career: Career
var uid := -1
var group := "paint"
var trial := {}              # slot -> option being tried on
var _trouble := ""            # why a picture could not be used
var spin := 0.0
var tilt := 0.0
var _view := "side"
var _now := [-0.6, 1.9, 2.0, 0.95]
var _title: Label
var _money: Label
var _tabs: HFlowContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _foot: HBoxContainer
var _stats: PanelContainer
var _bars: VBoxContainer


func setup(m: Node) -> void:
	main = m
	career = m.career
	layer = 3
	visible = false
	var turn := Control.new()
	turn.set_anchors_preset(Control.PRESET_FULL_RECT)
	turn.gui_input.connect(_drag)
	add_child(turn)
	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	panel.offset_left = 20.0
	panel.offset_top = 16.0
	panel.offset_bottom = -16.0
	panel.offset_right = 20.0 + WIDE
	var st := Board.page(16.0)
	panel.add_theme_stylebox_override("panel", st)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_title = CareerUi.text(top, "", 32, Color.WHITE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_money = CareerUi.text(top, "", 30, CareerUi.YELLOW)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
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
	_foot.add_theme_constant_override("separation", 8)
	v.add_child(_foot)
	_stats = PanelContainer.new()
	_stats.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_stats.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_stats.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stats.offset_right = -20.0
	_stats.offset_bottom = -16.0
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st2 := CareerUi.box(Color(CareerUi.INK, 0.85), 10)
	st2.set_content_margin_all(14)
	_stats.add_theme_stylebox_override("panel", st2)
	add_child(_stats)
	_bars = VBoxContainer.new()
	_bars.add_theme_constant_override("separation", 3)
	_stats.add_child(_bars)
	main.career_ui.workshop_pressed.connect(open)


var from_lobby := false       # closing goes back to where it was opened


func open(car_uid: int) -> void:
	var car := career.car_by(car_uid)
	if car.is_empty():
		return
	uid = car_uid
	trial.clear()
	spin = 0.0
	tilt = 0.0
	main.career_ui.close()
	main.traffic.visible = false
	visible = true
	_show_car()
	_pick_group("paint")


func close() -> void:
	trial.clear()
	visible = false
	main.traffic.visible = true
	main.cam.v_offset = 0.0
	main.look.inside(main.player, false)
	_show_car()
	main.career_ui.open("lobby" if from_lobby else "garage")
	from_lobby = false


## Puts the car on the road in front of the camera. When the workshop closes, the car you drive comes back.
func _show_car() -> void:
	var car := career.car_by(uid) if visible else career.active_car()
	var id: String = CarData.FIRST if car.is_empty() else car.id
	var p: Player = main.player
	if p.car_id != id or visible or career.car_by(uid) != car:
		p.use_car(id, career.mods(car))
		p.setup(main.route, main.route.stage_name(4))
	if not car.is_empty():
		main.look.dress(p, car, shown(car))


## What to draw on a car: what is fitted, and in the workshop also what is being tried on.
func shown(car: Dictionary) -> Dictionary:
	var out := career.workshop.fit(car)
	out["build"] = career.nganya.levels(car.uid)
	out["picture"] = career.picture.shown(car.uid)
	# A hidden car stands in brown primer until all its parts are back, unless you paint it yourself.
	if not career.restoring.whole(car.uid) and out.paint == "original" and out.graphic == "factory":
		out.merge({"paint": "brown", "graphic": "plain", "finish": "matte"}, true)
	if visible and car.uid == uid:
		out.merge(trial, true)
	return out


func try_on(slot: String, id: String) -> void:
	var car := career.car_by(uid)
	if not Workshop.fits(slot, id, car.id):
		return
	if career.workshop.fit(car)[slot] == id:
		trial.erase(slot)
	else:
		trial[slot] = id
	var place: Array = Workshop.COLOUR_SLOTS.get(slot, Workshop.SLOTS.get(slot))
	_look_from(place[2])
	if slot == "horn":
		Horns.play(main.sfx, id)
	main.look.dress(main.player, car, shown(car))
	_draw_page()


func buy() -> bool:
	if not career.fit_parts(uid, trial.duplicate()):
		return false
	trial.clear()
	main.sfx.play("coin")
	_show_car()
	_draw_page()
	return true


func _look_from(view: String) -> void:
	if view != _view:
		_view = view
		spin = 0.0
		tilt = 0.0


func _drag(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		spin = wrapf(spin + e.relative.x * 0.008, -PI, PI)
		tilt = clampf(tilt + e.relative.y * 0.008, -1.0, 3.0)


## Called by main each frame instead of its own camera. The car turns, and the camera stays on the road side.
func place(cam: Camera3D, p: Player) -> void:
	for i in 4:
		_now[i] = lerpf(_now[i], VIEWS[_view][i], 0.12)
	p.rotation = Vector3(0, p.yaw + _now[0] + spin, 0)
	var size := get_viewport().get_visible_rect().size
	var sitting: bool = _view == "inside" and main.look.inside(p, true)
	if sitting:
		cam.fov = 66.0
		p.rotation = Vector3(0, p.yaw, 0)
		p.get_node("cockpit").look_across(cam, -spin, -tilt)
		cam.v_offset = 0.0
		cam.h_offset = -0.42
		return
	main.look.inside(p, false)
	cam.fov = 45.0
	var far: float = maxf(p.length, 4.2) * _now[2]
	var side := Route.right(p.yaw)
	var aim := p.position + Vector3(0, _now[3], 0)
	if _view == "wheel":
		# Come close to the front wheel.
		aim += p.basis * Vector3(0, 0, CarData.of(p.car_id).axles[0] * 0.9)
		aim.y = p.position.y + _now[3]
	cam.position = aim + side * far
	cam.position.y = p.position.y + maxf(0.3, _now[1] + tilt)
	cam.look_at(aim)
	# Keep the car in the middle of what the panel leaves free.
	cam.h_offset = -(WIDE + 20.0) / size.x * 0.5 * 2.0 * far * tan(deg_to_rad(22.5)) * size.x / size.y
	# The figures sit under the car, so it moves up to make room.
	cam.v_offset = lerpf(cam.v_offset, -far * 0.14 if _stats.visible else 0.0, 0.12)


# ---- Drawing the page

func _pick_group(g: String) -> void:
	group = g
	var first := "side" if g == "share" else ""
	for all: Dictionary in [Workshop.COLOUR_SLOTS, Workshop.SLOTS]:
		for slot: String in all:
			if all[slot][0] == g and first == "":
				first = all[slot][2]
	_look_from(first)
	_scroll.scroll_vertical = 0
	_draw_page()


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _draw_page() -> void:
	var car := career.car_by(uid)
	var at := _scroll.scroll_vertical
	_clear(_tabs)
	_clear(_list)
	_clear(_foot)
	_title.text = career.title(car)
	_money.text = CareerUi.ksh(career.money)
	for g: Array in Workshop.GROUPS:
		CareerUi.button(_tabs, g[1], _pick_group.bind(g[0]), g[0] == group, 20).custom_minimum_size = Vector2(0, 52)
	for slot: String in Workshop.COLOUR_SLOTS:
		if Workshop.COLOUR_SLOTS[slot][0] == group and _matters(slot, shown(car)):
			_colours(car, slot)
	for slot: String in Workshop.SLOTS:
		if Workshop.SLOTS[slot][0] == group:
			_options(car, slot)
	if group == "share":
		_share(car)
	if group == "graphics" and OwnFiles.can_pick():
		_picture(car)
	var sum := career.workshop.total(car, trial)
	var wants := ""
	for slot: String in trial:
		if career.workshop.locked(slot, trial[slot]) != "":
			wants = career.workshop.locked(slot, trial[slot])
	if trial.is_empty():
		CareerUi.button(_foot, "Done", close, true, 24).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var b := CareerUi.button(_foot, "Fit it all, %s" % (CareerUi.ksh(sum) if sum > 0 else "free"), func() -> void:
			if wants == "":
				buy()
			else:
				main.shop.open("You are trying something from: %s." % Shop.GOODS[wants][0]), true, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if wants != "":
			b.text = "See it in the shop"
		elif career.money < sum:
			b.disabled = true
			b.text = "%s, you need %s more" % [CareerUi.ksh(sum), CareerUi.ksh(sum - career.money)]
		CareerUi.button(_foot, "Undo", func() -> void:
			trial.clear()
			main.look.dress(main.player, car, shown(car))
			_draw_page(), false, 24)
	_draw_stats(car)
	_scroll.set_deferred("scroll_vertical", at)


## A colour nobody can see is not offered.
func _matters(slot: String, on: Dictionary) -> bool:
	match slot:
		"accent":
			return not on.graphic in ["factory", "plain"] or on.finish == "pearl" or on.front == "lip" or on.rear in ["lip", "wing"] or on.skirts == "match"
		"word_colour":
			return on.slogan != "none"
		"third":
			return not on.graphic in ["factory", "plain", "zebra"]
	return true


func _head(words: String, about := "") -> HFlowContainer:
	CareerUi.text(_list, words, 23, Color.WHITE)
	if about != "":
		CareerUi.text(_list, about, 19, CareerUi.SOFT, true)
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 7)
	r.add_theme_constant_override("v_separation", 7)
	_list.add_child(r)
	return r


func _colours(car: Dictionary, slot: String) -> void:
	var s: Array = Workshop.COLOUR_SLOTS[slot]
	var on: String = shown(car)[slot]
	var label: String = "as it came" if on == "original" else Workshop.COLOURS[on][0].to_lower()
	var r := _head("%s: %s" % [s[1], label], "%s for each new colour" % CareerUi.ksh(s[3]))
	if slot == "paint":
		CareerUi.button(r, "As it came", try_on.bind(slot, "original"), on == "original", 20).custom_minimum_size = Vector2(0, 54)
	for id: String in Workshop.COLOURS:
		if not career.workshop.open_colour(id):
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 54)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.tooltip_text = Workshop.COLOURS[id][0]
		for state: String in ["normal", "hover", "pressed"]:
			var st := CareerUi.box(Workshop.COLOURS[id][1], 8)
			st.set_border_width_all(4 if on == id else 1)
			st.border_color = CareerUi.YELLOW if on == id else Color(1, 1, 1, 0.25)
			b.add_theme_stylebox_override(state, st)
		b.pressed.connect(try_on.bind(slot, id))
		r.add_child(b)


func _options(car: Dictionary, slot: String) -> void:
	var on: String = shown(car)[slot]
	var r := _head(Workshop.SLOTS[slot][1], Workshop.describe(slot, on))
	for id: String in Workshop.SLOTS[slot][3]:
		var good := career.workshop.locked(slot, id)
		if not Workshop.fits(slot, id, car.id) or (good == "" and not career.workshop.may_use(car.uid, slot, id)) or (good != "" and not main.shop.on()):
			continue
		var words: String = Workshop.option(slot, id)[0]
		var cost := career.workshop.cost(car, slot, id)
		if good != "":
			words += "\nIn the shop"
		elif cost > 0:
			words += "\n" + CareerUi.ksh(cost)
		elif career.workshop.fit(car)[slot] == id:
			words += "\nFitted"
		else:
			words += "\nYours"
		CareerUi.button(r, words, try_on.bind(slot, id), on == id, 19).custom_minimum_size = Vector2(0, 66)


## The player's own picture. It costs nothing and is on the car at once.
func _picture(car: Dictionary) -> void:
	var own := career.picture
	var r := _head("Your own picture", "It stays on this phone. A design code never holds it.")
	CareerUi.button(r, "Another picture" if own.has(uid) else "Choose a picture", func() -> void: OwnFiles.pick(OwnFiles.PICTURES, false, use_picture), false, 20)
	if own.has(uid):
		for where: String in OwnPicture.PLACES:
			CareerUi.button(r, OwnPicture.PLACES[where], func() -> void:
				own.move(uid, where)
				_look_from("back" if where == "back" else "side")
				_pictured(car), where == own.place(uid), 20)
		CareerUi.button(r, "Take it off", func() -> void:
			own.forget(uid)
			_pictured(car), false, 20)
	if _trouble != "":
		CareerUi.text(_list, _trouble, 20, CareerUi.BAD, true)


func _pictured(car: Dictionary, trouble := "") -> void:
	_trouble = trouble
	career.store()
	main.look.dress(main.player, car, shown(car))
	_draw_page()
	_trouble = ""


func use_picture(addresses: PackedStringArray) -> void:
	var car := career.car_by(uid)
	if not visible or car.is_empty() or addresses.is_empty():
		return
	var wrong := career.picture.put(uid, addresses[0])
	if wrong == "":
		_look_from("back" if career.picture.place(uid) == "back" else "side")
	_pictured(car, wrong)


## The design as a code, and a place for a friend's code.
func _share(car: Dictionary) -> void:
	var code := LiveryCode.write(shown(car))
	CareerUi.text(_list, "The code of this design", 23, Color.WHITE)
	CareerUi.text(_list, code, 25, CareerUi.YELLOW, true)
	var copy := CareerUi.button(_list, "Copy the code", func() -> void: pass, false, 21)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(code)
		copy.text = "Copied")
	CareerUi.text(_list, "Got a code from a friend?", 23, Color.WHITE)
	var line := LineEdit.new()
	line.placeholder_text = "Type or paste it here"
	line.max_length = 60
	line.custom_minimum_size = Vector2(0, 56)
	line.add_theme_font_size_override("font_size", 22)
	_list.add_child(line)
	var note := CareerUi.text(_list, "You see it on your car first. You only pay for what you don't have yet.", 20, CareerUi.SOFT, true)
	var go := func(_t := "") -> void:
		if not use_code(line.text):
			note.text = "That is not a design code. Check each letter."
			note.add_theme_color_override("font_color", CareerUi.BAD)
	line.text_submitted.connect(go)
	CareerUi.button(_list, "Try it on", go, true, 22)


func use_code(text: String) -> bool:
	var design := LiveryCode.read(text)
	if design.is_empty():
		return false
	var car := career.car_by(uid)
	trial = LiveryCode.for_car(design, car, career.workshop)
	_look_from("side")
	main.look.dress(main.player, car, shown(car))
	_draw_page()
	return true


## How the car drives, with the change that the tried parts would make.
func _draw_stats(car: Dictionary) -> void:
	_clear(_bars)
	_stats.visible = group in ["engine", "chassis"] and _view != "inside"
	if not _stats.visible:
		return
	var rows := []
	for on: Dictionary in [career.workshop.fit(car), shown(car)]:
		rows.append(stats(car, on))
	for i in rows[0].size():
		var was: Array = rows[0][i]
		var now: Array = rows[1][i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_bars.add_child(row)
		CareerUi.text(row, was[0], 19, CareerUi.SOFT).custom_minimum_size = Vector2(150, 0)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.max_value = was[3]
		bar.step = 0.001
		bar.value = now[1]
		var less: bool = was[4]
		var change: float = now[1] - was[1]
		var col := CareerUi.YELLOW if absf(change) < 0.0001 else CareerUi.GOOD if (change < 0.0) == less else CareerUi.BAD
		bar.add_theme_stylebox_override("fill", CareerUi.box(col, 4))
		bar.add_theme_stylebox_override("background", CareerUi.box(Color(1, 1, 1, 0.15), 4))
		row.add_child(bar)
		CareerUi.text(row, now[2], 19, Color.WHITE if col == CareerUi.YELLOW else col).custom_minimum_size = Vector2(96, 0)


## [name, value, words, longest bar, less is better]
func stats(car: Dictionary, on: Dictionary) -> Array:
	var info := career.info(car)
	var m := career.mods(car, on)
	var fuel := career.fuel_cost(car, on)
	var share := func(x: float) -> String: return "%d%%" % roundi(x * 100.0)
	var dirt: float = minf(Player.DIRT_GRIP * m.dirt, 1.0) * info.grip * m.grip
	var wet: float = minf(Weather.GRIP * m.wet, 1.0) * info.grip * m.grip
	var ease := career.comfort_factor(car, on)
	return [
		["Top speed", info.top_speed * m.top_speed, "%d km/h" % roundi(info.top_speed * m.top_speed * 3.6), 55.0, false],
		["Pull", info.accel * m.accel, "%.1f" % (info.accel * m.accel), 11.0, false],
		["Braking", info.brake * m.brake, "%.1f" % (info.brake * m.brake), 16.0, false],
		["Grip", info.grip * m.grip, share.call(info.grip * m.grip), 2.0, false],
		["Grip in rain", wet, share.call(wet), 2.0, false],
		["Grip on dirt", dirt, share.call(dirt), 2.0, false],
		["Comfort", ease, share.call(ease), 2.6, false],
		["Pothole damage", m.holes, share.call(m.holes), 2.0, true],
		["Fuel a trip", float(fuel), CareerUi.ksh(fuel), 800.0, true],
	]
