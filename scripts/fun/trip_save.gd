class_name TripSave
## Stop and carry on: a trip is written down at every stage and whenever the game is paused, so a phone call or a
## closed app costs nothing. There is one saved trip at most, in a file beside the career.
## Conductor shifts, convoys and free roam are not saved: a shift is short, and a roam has nothing to lose.

const KEPT := ["fares", "tips", "carried", "comfort", "time", "knocks", "next_stage", "punctual", "stages_on_time", "music_tips", "due"]


static func path(c: Career) -> String:
	return c.path.trim_suffix(".json") + "_trip.dat"


## The trip only fits the career it was driven in.
static func _stamp(c: Career) -> Array:
	return [c.trips, c.route_now(), c.active]


static func put(main: Node) -> void:
	var t: Trip = main.trip
	var p: Player = main.player
	if t.done or main.roam != null or main._crews > 0 or main.opening != null:
		return
	var data := {"stamp": _stamp(main.career), "detour": t.route.detour, "s": p.s, "d": p.d, "damage": main.weather.damage, "bent": main.weather.bent,
		"streak": [t.streak.steps, t.streak.best, t.streak.extra], "to": t.route.stage_name(t.last_stage), "near": t.route.stage_name(mini(t.next_stage, t.last_stage)),
		"hustle": t.hustle.id if t.hustle else "", "lost": t.hustle != null and t.hustle.lost, "night": main.night_shift, "boosted": t.boosted}
	for k: String in KEPT:
		data[k] = t.get(k)
	data["aboard"] = t.aboard.map(_plain)
	data["waiting"] = t.waiting.map(func(list: Array) -> Array: return list.map(func(w: Dictionary) -> int: return w.dest))
	if t.riders:
		data["riders"] = [t.riders.wrong, t.riders.passed, t.riders.waiting.map(func(l: Array) -> int: return l.size())]
	data["extras"] = t.extras.map(func(x: TripExtra) -> Dictionary:
		var own := {}
		for k: String in x.kept():
			own[k] = x.get(k)
		return own)
	data["load"] = [t.standing, t.standing_fares, t.strain, t.scares]
	data["fuel"] = main.places.fuel.kept()
	if t.rules:
		data["rules"] = [t.rules.caught.duplicate(true), t.rules._police_done, t.rules._cameras.duplicate()]
	# In the form that FileAccess.get_var() reads: the length first.
	var bytes := var_to_bytes(data)
	var whole := PackedByteArray()
	whole.resize(4)
	whole.encode_u32(0, bytes.size())
	whole.append_array(bytes)
	SafeFile.put(path(main.career), whole)


## Everything about a passenger except how they look.
static func _plain(a: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in a:
		if not a[k] is Object:
			out[k] = a[k]
	return out


## The saved trip, or nothing.
static func peek(c: Career) -> Dictionary:
	for file in SafeFile.copies(path(c)):
		var f := FileAccess.open(file, FileAccess.READ)
		var data: Variant = f.get_var() if f and f.get_length() > 8 else null
		if data is Dictionary and _whole(data):
			return data
	if FileAccess.file_exists(path(c)):
		drop(c)
	return {}


## Says whether every part is there and of the right kind, so that a damaged file, or one from another version of the
## game, can't stop a trip from being put back halfway.
static func _whole(data: Dictionary) -> bool:
	for k: String in KEPT + ["detour", "s", "d", "damage"]:
		if k != "due" and not _number(data.get(k)):
			return false
	var stamp: Variant = data.get("stamp")
	if not (stamp is Array and stamp.size() == 3 and _number(stamp[0]) and stamp[1] is String and Route.ALL.has(stamp[1]) and _number(stamp[2])):
		return false
	var stages: int = Route.ALL[stamp[1]].stages.size()
	if data.next_stage < 1 or data.next_stage > stages or data.detour < -1 or data.detour >= stages - 1:
		return false
	if not (_list(data.get("due"), _number) and data.due.size() in [0, stages] and _list(data.get("streak"), _number) and data.streak.size() == 3):
		return false
	var stop := func(x: Variant) -> bool: return x is int and x >= 0 and x < stages
	if not (_list(data.get("waiting"), _list.bind(stop)) and _list(data.get("aboard"), func(a: Variant) -> bool:
			return a is Dictionary and stop.call(a.get("dest")) and a.get("late") is bool and a.get("seat") is int and _number(a.get("paid", 0)))):
		return false
	for k: String in ["hustle", "to", "near"]:
		if not data.get(k) is String:
			return false
	if not (data.hustle == "" or Hustle.ALL.has(data.hustle)) or not data.get("lost") is bool or not data.get("bent") is bool or not data.get("night", false) is bool or not data.get("boosted", false) is bool:
		return false
	var riders: Variant = data.get("riders", [0, 0, []])
	if not (riders is Array and riders.size() == 3 and _number(riders[0]) and _number(riders[1]) and _list(riders[2], _number)):
		return false
	if not _list(data.get("extras", []), func(x: Variant) -> bool: return x is Dictionary and x.values().all(_number)):
		return false
	var load: Variant = data.get("load", [0, 0, 0.0, 0])
	if not (_list(load, _number) and load.size() == 4):
		return false
	var fuel: Variant = data.get("fuel", [0, 0, 1.0])
	if not (_list(fuel, _number) and fuel.size() == 3):
		return false
	var rules: Variant = data.get("rules", [[], false, {}])
	return rules is Array and rules.size() == 3 and rules[1] is bool and rules[2] is Dictionary \
		and _list(rules[0], func(o: Variant) -> bool: return o is Dictionary and _number(o.get("fine")) and _number(o.get("points")) and o.get("label") is String)


static func _number(x: Variant) -> bool:
	return x is int or (x is float and is_finite(x))


static func _list(x: Variant, good: Callable) -> bool:
	return x is Array and x.all(good)


static func fits(c: Career, data: Dictionary) -> bool:
	return not data.is_empty() and data.stamp == _stamp(c) and c.can_drive()


## Says whether the trip can still be driven, if need be after going back to the vehicle and road it was driven with.
static func keeps(c: Career, data: Dictionary) -> bool:
	if data.is_empty() or data.stamp[0] != c.trips or not c.can_drive():
		return false
	var uid: int = data.stamp[2]
	if fits(c, data) or (uid == -1 and data.stamp[1] == Route.FIRST):
		return true
	return not c.car_by(uid).is_empty() and c.restoring.whole(uid) and c.route_open(data.stamp[1])


static func go_back(c: Career, data: Dictionary) -> void:
	if not fits(c, data):
		c.route = data.stamp[1]
		c.drive_car(data.stamp[2])


static func drop(c: Career) -> void:
	SafeFile.drop(path(c))


static func fines(data: Dictionary) -> int:
	var n := 0
	for o: Dictionary in data.get("rules", [[]])[0]:
		n += int(o.fine)
	return n


## The passengers go home on their own and nobody pays, but the police and the potholes do not forget.
static func give_up(c: Career) -> void:
	var data := peek(c)
	drop(c)
	if data.is_empty():
		return
	var fine := fines(data)
	c.leave_trip(data.get("rules", [[]])[0], fine, data.knocks * 2.0 + data.damage, data.stamp[2], int(data.get("fuel", [0])[0]))


## Puts a new trip where the saved one stopped. main has just made it, with the same side job.
static func restore(main: Node, data: Dictionary) -> void:
	var t: Trip = main.trip
	var p: Player = main.player
	if data.detour >= 0:
		main.route = Route.new(main.route.reversed_trip, main.route.id, data.detour)
		main._build_world()
		main.rules.reroute(main.route, main.world.signs, data.s)
		t.reroute(main.route)
	p.turn_into(main.route, data.s)
	p.shove(data.s, data.d)
	if t.rules:
		t.rules._last_s = p.s
	main._fill_road()
	for i in mini(t.waiting.size(), data.waiting.size()):
		for w: Dictionary in t.waiting[i]:
			w.node.queue_free()
		t.waiting[i].clear()
		for dest: int in data.waiting[i]:
			t.add_waiting(i)
			t.waiting[i][-1].dest = dest
	if t.riders and data.has("riders"):
		t.riders.wrong = data.riders[0]
		t.riders.passed = data.riders[1]
		for i in mini(t.riders.waiting.size(), data.riders[2].size()):
			while t.riders.waiting[i].size() > data.riders[2][i]:
				t.riders.waiting[i].pop_back().node.queue_free()
		t.riders.stand()
	var extras: Array = data.get("extras", [])
	for i in mini(t.extras.size(), extras.size()):
		for k: String in t.extras[i].kept():
			if extras[i].has(k):
				t.extras[i].set(k, extras[i][k])
	# Nobody waves behind the car.
	for h: Dictionary in t.hailers.duplicate():
		if h.s < p.s:
			h.node.queue_free()
			t.hailers.erase(h)
	t.aboard.clear()
	for a: Dictionary in data.aboard:
		var who := Vehicles.person(t.rng)
		a["look"] = who.mesh
		a["size"] = who.scale.x
		who.free()
		t.aboard.append(a)
	for k: String in KEPT:
		if k != "due":
			t.set(k, data[k])
	t.due.assign(data.due)
	t.streak.steps = data.streak[0]
	t.streak.best = data.streak[1]
	t.streak.extra = data.streak[2]
	t.streak._knocks = t.knocks
	if t.hustle:
		t.hustle.lost = data.lost
		t.hustle._said = data.lost
	if t.rules and data.has("rules"):
		t.rules.caught.assign(data.rules[0])
		t.rules._police_done = data.rules[1]
		t.rules._cameras = data.rules[2]
		t.streak._fines = t.rules.caught.size()
	if data.has("load"):
		t.standing = data.load[0]
		t.standing_fares = data.load[1]
		t.strain = data.load[2]
		t.scares = data.load[3]
	t.boosted = data.get("boosted", false)
	if data.has("fuel"):
		main.places.fuel.carry_on(data.fuel)
	main.weather.damage = data.damage
	if data.bent:
		main.weather.bend()
	main._cam_yaw = p.yaw
	main._camera(1.0)


# ---- On the menu

static func card(ui: CareerUi) -> void:
	var c := ui.career
	var data := peek(c)
	if data.is_empty():
		return
	if not keeps(c, data):
		give_up(c)
		return
	var other: String = "" if data.stamp[2] == c.active else " It waits in %s." % ("the owner's matatu" if data.stamp[2] == -1 else c.title(c.car_by(data.stamp[2])))
	var v := ui._card("Your trip to %s" % data.to, "You stopped on the way to %s, with %d on board. Everything is as you left it.%s" % [data.near, data.aboard.size(), other] if data.next_stage > 1 or data.carried > 0
		else "You had only just begun." + other, CareerUi.ksh(data.fares + data.tips), CareerUi.GOOD)
	var r := ui._row(v)
	CareerUi.button(r, "Carry on", func() -> void:
		go_back(c, data)
		ui.work_pressed.emit("resume"), true)
	var fine := fines(data)
	CareerUi.button(r, "Tap again: no pay%s" % (", and %s in fines" % CareerUi.ksh(fine) if fine > 0 else "") if ui._confirm == "leave" else "Leave this trip", func() -> void:
		if ui._confirm == "leave":
			ui._confirm = ""
			give_up(c)
		else:
			ui._confirm = "leave"
			ui._draw_page())


## True when there is a trip to go on with, which takes the place of the button for a new one.
static func footer(ui: CareerUi) -> bool:
	var data := peek(ui.career)
	if not keeps(ui.career, data):
		return false
	CareerUi.button(ui._foot, "Carry on to %s" % data.to, func() -> void:
		go_back(ui.career, data)
		ui.work_pressed.emit("resume"), true, 26).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return true
