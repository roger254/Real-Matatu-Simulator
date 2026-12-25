class_name StageUpgrades
extends Place
## Things you add to a stage. They stay there on every trip, and each one brings more people to wait.

# id -> [name, price, about]
const THINGS := {
	"shade": ["Umbrellas", 1500, "One more person waits here"],
	"lights": ["Lights", 2500, "One more person waits here"],
	"toilet": ["Toilet", 4000, "One more person waits here"],
	"kiosk": ["Kiosk", 6000, "Earns KSh 60 each time you stop here"],
}
const KIOSK_PAY := 60

var built := {}              # stage name -> list of things
var _kiosks := {}            # stages with a kiosk that this trip has stopped at


func restore(data: Variant) -> void:
	if not data is Dictionary:
		return
	for n: Variant in data:
		if data[n] is Array:
			built[str(n)] = data[n].filter(func(t: Variant) -> bool: return THINGS.has(t))


func save() -> Variant:
	return built


func has(stage: String, thing: String) -> bool:
	return thing in built.get(stage, [])


func buy(stage: String, thing: String) -> void:
	if has(stage, thing) or not hub.career._spend(THINGS[thing][1]):
		return
	if not built.has(stage):
		built[stage] = []
	built[stage].append(thing)
	hub.save()


func begin(fresh: bool) -> void:
	var r: Route = hub.main.route
	var t: Trip = hub.main.trip
	if fresh:
		_kiosks.clear()
	for i in Route.STAGE_S.size():
		var things: Array = built.get(r.stage_name(i), [])
		if things.is_empty():
			continue
		_build(i, things)
		if fresh and hub.playing and not t.free_drive and i < t.last_stage:
			for thing: String in things:
				if thing != "kiosk":
					var p := Vehicles.person(t.rng)
					t._stand(p, i, t.waiting[i].size())
					t.add_child(p)
					t.waiting[i].append({"node": p, "dest": t.rng.randi_range(i + 1, Route.STAGE_S.size() - 1)})


func step(_dt: float) -> void:
	var t: Trip = hub.main.trip
	if t.at_stage >= 0 and hub.main.player.kmh() < 1.5 and has(hub.main.route.stage_name(t.at_stage), "kiosk"):
		_kiosks[t.at_stage] = true


func finish(r: Dictionary) -> void:
	if not _kiosks.is_empty():
		r.extra.append(["Your stage kiosks", KIOSK_PAY * _kiosks.size()])


func _build(i: int, things: Array) -> void:
	var r: Route = hub.main.route
	var s := Route.STAGE_S[i]
	var b := Basis(Vector3.UP, r.yaw_at(s))
	var c := r.point(s, -14.6, 0.16)      # x is away from the road when negative, z is back along it
	var k := Kit.new()
	var paint := Mats.plain("place_paint", 0.6)
	var steel := Mats.plain("place_steel", 0.4, 0.6)
	if "shade" in things:
		for n in 3:
			var p := c + b * Vector3(0.3 + (n % 2) * 0.5, 0, 7.2 + n * 2.7)
			k.cyl(steel, p, p + Vector3(0, 2.35, 0), 0.03, 0.03, 6, Color("d8d4c8"))
			for part in 8:
				k.tri(paint, [p + Vector3(0, 2.75, 0), p + Basis(Vector3.UP, part * TAU / 8.0) * Vector3(1.35, 2.2, 0), p + Basis(Vector3.UP, (part + 1) * TAU / 8.0) * Vector3(1.35, 2.2, 0)],
					[Vector2.ZERO, Vector2.RIGHT, Vector2.ONE], Vector3.UP, _same([Color("c8402f"), Color("e9b52c"), Color("2f7d55")][n] if part % 2 == 0 else Color("f1ede1")))
	if "lights" in things:
		var bulbs := Mats.plain("place_glow", 1.0)
		bulbs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var last := Vector3.ZERO
		for n in 5:
			var p := c + b * Vector3(1.75, 0, -14.0 + n * 7.0)
			var top := p + Vector3(0, 3.9, 0)
			k.cyl(steel, p, top, 0.05, 0.04, 7, Color("4c5157"))
			if n > 0:
				for j in 6:
					var a := last.lerp(top, j / 6.0) - Vector3(0, 1.6 * (j / 6.0) * (1.0 - j / 6.0), 0)
					var e := last.lerp(top, (j + 1) / 6.0) - Vector3(0, 1.6 * ((j + 1) / 6.0) * (1.0 - (j + 1) / 6.0), 0)
					k.cyl(steel, a, e, 0.012, 0.012, 3, Color("1b1c1e"), 0.5, false)
					k.box(bulbs, a - Vector3(0, 0.09, 0), Vector3(0.09, 0.13, 0.09), b, 0.5, Color("ffe3a0"), false)
			last = top
	if "toilet" in things:
		var p := c + b * Vector3(-1.4, 0, 15.6)
		k.box(paint, p + Vector3(0, 1.15, 0), Vector3(1.5, 2.3, 1.5), b, 0.5, Color("2f74b5"), false)
		k.box(paint, p + Vector3(0, 2.36, 0), Vector3(1.7, 0.1, 1.7), b, 0.5, Color("e9e6dc"), false)
		k.box(paint, p + b * Vector3(0.76, 1.05, 0), Vector3(0.04, 1.9, 0.85), b, 0.5, Color("e9e6dc"), false)
	if "kiosk" in things:
		var p := c + b * Vector3(-1.1, 0, -8.6)
		var red := Color("b8302a")
		k.box(paint, p + Vector3(0, 0.55, 0), Vector3(1.8, 1.1, 2.8), b, 0.5, red, false)
		k.box(paint, p + b * Vector3(-0.8, 1.7, 0), Vector3(0.2, 1.3, 2.8), b, 0.5, Color("6b1f1b"), false)
		for z: float in [-1.35, 1.35]:
			k.box(paint, p + b * Vector3(0, 1.7, z), Vector3(1.8, 1.3, 0.1), b, 0.5, red, false)
		k.box(paint, p + b * Vector3(0.95, 1.12, 0), Vector3(0.4, 0.06, 2.8), b, 0.5, Color("caa26a"), false)
		k.box(paint, p + b * Vector3(0.35, 2.42, 0), Vector3(2.7, 0.09, 3.1), b * Basis(Vector3.BACK, -0.1), 0.5, Color("e9e6dc"), false)
		for n in 14:
			k.box(paint, p + b * Vector3(-0.55, 1.28 + (n / 7) * 0.45, -1.1 + (n % 7) * 0.36), Vector3(0.2, 0.28, 0.2), b, 0.5, Color(Stickers.PAPER[n * 5 % 6]), false)
		var name_board := Label3D.new()
		name_board.text = "DUKA\nSODA  AIRTIME"
		name_board.font_size = 56
		name_board.pixel_size = 0.0036
		name_board.outline_size = 0
		name_board.shaded = true
		name_board.modulate = Color("f6e7b8")
		name_board.visibility_range_end = 60.0
		name_board.transform = Transform3D(b, p + b * Vector3(0, 1.45, 1.42))
		hub.props.add_child(name_board)
	hub.props.add_child(k.node())


static func _same(c: Color) -> Array:
	return [c, c, c]
