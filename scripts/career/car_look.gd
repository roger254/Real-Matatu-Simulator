class_name CarLook
extends RefCounted
## Puts paint, wheels, lights and body parts from the Workshop on the player's car.
## Parts find their own place by feeling for the bodywork, so they fit every model.

const DESIGNS := ["factory", "plain", "stripes", "band", "sweep", "twotone", "flames", "zebra", "beads", "checks", "bolt", "splash", "skyline", "rays", "tiger", "leso", "kitenge", "speakers", "crown", "legend"]
# roughness, metal, clear coat, flakes, pearl
const FINISHES := {"gloss": [0.3, 0.12, 0.7, 0.0, 0.0], "satin": [0.5, 0.1, 0.15, 0.0, 0.0], "matte": [0.85, 0.0, 0.0, 0.0, 0.0],
	"metallic": [0.34, 0.6, 0.8, 0.5, 0.0], "pearl": [0.25, 0.35, 1.0, 0.15, 0.85], "mirror": [0.06, 1.0, 0.6, 0.0, 0.0]}
## Height of the words on the windscreen and on the back window of each model.
const GLASS := {"matatu": [1.77, 1.34], "nyota": [2.12, 2.02], "sungura": [1.24, 1.22], "mzee": [1.24, 1.24], "shamba": [1.45, 1.36], "kifaru": [1.72, 1.45], "umeme": [1.08, 1.02]}
const GLOW := {"white": Color("dfe8ff"), "blue": Color("1d5cff"), "green": Color("19ff5a"), "red": Color("ff2114"), "purple": Color("a326ff"), "amber": Color("ff9a1a"), "ice": Color("9cc4ff"),
	"aqua": Color("12f0d8"), "pink": Color("ff3aa0")}

static var _feel := {}       # model -> TriangleMesh
static var _lamp_boxes := {} # model -> [left AABB, right AABB]
static var _soft: GradientTexture2D

var _done_for := ""


## Dresses the car the player is driving. set_up comes from Workshop.fit().
func dress(p: Player, car: Dictionary, set_up: Dictionary) -> void:
	var sign_of := "%d %s %s %s" % [p._body.get_instance_id(), car.id, car.name, set_up]
	if sign_of == _done_for:
		return
	_done_for = sign_of
	var info := CarData.of(car.id)
	for old: Node in [p._body.get_node_or_null("parts"), p.get_node_or_null("glow")]:
		if old:
			old.get_parent().remove_child(old)
			old.queue_free()
	var shell: MeshInstance3D = p._body.get_child(0)
	var ride: float = Workshop.effects(set_up).get("ride", 0.0)
	shell.position.y = ride
	for i in shell.mesh.get_surface_count():
		if shell.mesh.surface_get_material(i).resource_name.begins_with("paint"):
			shell.set_surface_override_material(i, paint(info, set_up, shell.mesh))
	var parts := Node3D.new()
	parts.name = "parts"
	parts.position.y = ride
	p._body.add_child(parts)
	_body_parts(parts, info, set_up)
	_name(p._body, car, info, ride)
	_wheels(p, set_up)
	_words(parts, info, set_up)
	OwnPicture.draw(parts, info, set_up, colour(set_up.accent, Color.WHITE))
	var pit: Cockpit = p.get_node_or_null("cockpit")
	var inside := pit != null and pit.visible
	if pit:
		p.remove_child(pit)
		pit.queue_free()
	pit = Cockpit.new()
	pit.name = "cockpit"
	pit.build(p, info, set_up, colour(set_up.paint, info.tint))
	pit.visible = inside
	p.add_child(pit)
	if set_up.under != "none":
		var g := glow_sheet(GLOW[set_up.under], Vector2(info.width * 2.1, info.length * 1.35), 0.75)
		g.name = "glow"
		g.position.y = 0.05
		p.add_child(g)


## Shows the car from the driver's seat, or from outside again. Says whether there is an inside to show.
func inside(p: Player, on: bool) -> bool:
	var pit: Cockpit = p.get_node_or_null("cockpit")
	if pit == null:
		return false
	if pit.visible != on:
		pit.visible = on
		p._body.visible = not on
		for w in p._wheels:
			w.visible = not on
	return true


## The words on the back window and across the top of the windscreen.
func _words(root: Node3D, info: Dictionary, f: Dictionary) -> void:
	if f.slogan == "none" or not GLASS.has(info.model):
		return
	var words: String = Workshop.option("slogan", f.slogan)[0]
	var id: String = info.model
	for front: bool in [false, true]:
		var y: float = GLASS[id][0 if front else 1]
		var a: float = nose(id, 0.0, y - 0.04) if front else tail(id, 0.0, y - 0.04)
		var b: float = nose(id, 0.0, y + 0.04) if front else tail(id, 0.0, y + 0.04)
		var l := Label3D.new()
		l.text = words
		l.font_size = 72
		l.outline_size = 10
		l.outline_modulate = Color(0, 0, 0, 0.85)
		l.modulate = colour(f.word_colour, Color.WHITE)
		l.pixel_size = 0.0016
		var wide := l.font.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, 72).x if l.font else ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, 72).x
		l.pixel_size = minf(0.0021 if front else 0.0027, info.width * (0.62 if front else 0.68) / wide)
		var up := Vector3(0, 0.08, b - a).normalized()
		var out := (Vector3.LEFT if front else Vector3.RIGHT).cross(up).normalized()
		l.transform = Transform3D(Basis(up.cross(out), up, out), Vector3(0, y, (a + b) * 0.5) + out * 0.02)
		root.add_child(l)


func _name(body: Node3D, car: Dictionary, info: Dictionary, ride: float) -> void:
	var plate: Label3D = body.get_node_or_null("name")
	if plate == null:
		plate = Label3D.new()
		plate.name = "name"
		plate.font_size = 96
		plate.outline_size = 14
		plate.pixel_size = 0.0022
		plate.modulate = Color("ffe9a8")
		body.add_child(plate)
	plate.position = Vector3(0, 1.52 + ride, info.length * 0.5 - 0.02)
	plate.text = car.name if info.kind == "psv" else ""


# ---- Paint

static func colour(id: String, plain: Color) -> Color:
	return Workshop.COLOURS[id][1] if Workshop.COLOURS.has(id) else plain


static func paint(info: Dictionary, set_up: Dictionary, mesh: Mesh) -> Material:
	var old: bool = info.model == "matatu"
	if set_up.paint == "original" and set_up.graphic == "factory" and set_up.finish == "gloss":
		return Mats.paint(info.paint, info.tint) if old else Vehicles.body_paint(info.paint, info.tint)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/career/body_look.gdshader")
	m.set_shader_parameter("pic", Mats.tex(info.paint))
	if not old:
		m.set_shader_parameter("bumps", Mats.tex(info.paint + "_n"))
		m.set_shader_parameter("has_bumps", true)
	var fresh: bool = set_up.paint != "original"
	m.set_shader_parameter("matatu", old)
	m.set_shader_parameter("art", 1 if info.paint == "livery_player" else 0)
	m.set_shader_parameter("blank", old or info.paint == "pan_nyota")
	m.set_shader_parameter("repaint", fresh)
	var own: Color = info.tint
	if set_up.graphic != "factory" and not fresh:
		own = {"livery_player": Color("8f0b0d"), "livery_dhahabu": Color("141416"), "pan_nyota": Color("e8e8e2")}.get(info.paint, info.tint)
	m.set_shader_parameter("main_c", colour(set_up.paint, own))
	m.set_shader_parameter("accent", colour(set_up.accent, Color.WHITE))
	m.set_shader_parameter("third", colour(set_up.third, Color.WHITE))
	m.set_shader_parameter("design", DESIGNS.find(set_up.graphic))
	var box := mesh.get_aabb()
	m.set_shader_parameter("low", box.position)
	m.set_shader_parameter("span", box.size)
	m.set_shader_parameter("gain", 0.8 if old else 0.72)
	var f: Array = FINISHES[set_up.finish]
	for i in 5:
		m.set_shader_parameter(["rough", "metal", "coat", "flake", "pearl"][i], f[i])
	return m


# ---- Feeling for the bodywork

static func _touch(model: String, from: Vector3, way: Vector3) -> Variant:
	if not _feel.has(model):
		_feel[model] = Vehicles.mesh(model).generate_triangle_mesh()
	var hit: Dictionary = _feel[model].intersect_ray(from, way)
	return hit.position if not hit.is_empty() else null


static func top(model: String, x: float, z: float) -> float:
	var p: Variant = _touch(model, Vector3(x, 5.0, z), Vector3.DOWN)
	return p.y if p != null else 0.0


static func nose(model: String, x: float, y: float) -> float:
	var p: Variant = _touch(model, Vector3(x, y, -8.0), Vector3.BACK)
	return p.z if p != null else INF


## The rearmost point. Where the car is open that low, it feels higher up.
static func tail(model: String, x: float, y: float) -> float:
	for i in 8:
		var p: Variant = _touch(model, Vector3(x, y + i * 0.08, 8.0), Vector3.FORWARD)
		if p != null:
			return p.z
	return Vehicles.mesh(model).get_aabb().end.z


static func flank(model: String, z: float, y: float) -> float:
	# A look that slips through a seam between two panels ends on the far side, so it tries again just beside it.
	for aside: float in [0.0, 0.013, -0.013]:
		var p: Variant = _touch(model, Vector3(4.0, y + aside, z + aside), Vector3.LEFT)
		if p != null and p.x > 0.2:
			return p.x
	return 0.0


## Where the roof starts and ends, front to back.
static func roof(model: String) -> Vector2:
	var box := Vehicles.mesh(model).get_aabb()
	var high := top(model, 0.0, box.get_center().z)
	for i in 20:
		high = maxf(high, top(model, 0.0, lerpf(box.position.z, box.end.z, i / 19.0)))
	var out := Vector2(INF, -INF)
	for i in 80:
		var z := lerpf(box.position.z, box.end.z, i / 79.0)
		if top(model, 0.0, z) > high - 0.1:
			out = Vector2(minf(out.x, z), maxf(out.y, z))
	return out


## The headlamps, found by the picture they carry.
static func lamp_boxes(model: String) -> Array:
	if _lamp_boxes.has(model):
		return _lamp_boxes[model]
	var mesh := Vehicles.mesh(model)
	var out := [null, null]
	for i in mesh.get_surface_count():
		var slot := mesh.surface_get_material(i).resource_name
		if not slot.begins_with("trim"):
			continue
		var a := mesh.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for j in v.size():
			var cell := int(uv[j].x * 4.0) + 4 * int(uv[j].y * 4.0)
			if v[j].z < 0.0 and (cell in [3, 15] if slot.begins_with("trim2") else cell == 3):
				var side := 0 if v[j].x < 0.0 else 1
				out[side] = AABB(v[j], Vector3.ZERO) if out[side] == null else out[side].expand(v[j])
	_lamp_boxes[model] = out
	return out


# ---- Body parts

static func _bar(k: Kit, m: Material, a: Vector3, b: Vector3, high: float, deep: float, col: Color) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	k.box(m, (a + b) * 0.5, Vector3(a.distance_to(b) + 0.004, high, deep), Basis(along, side.cross(along).normalized(), side), 0.5, col, false)


static func _tube(k: Kit, m: Material, points: Array, r: float, col: Color) -> void:
	for i in points.size() - 1:
		k.cyl(m, points[i], points[i + 1], r, r, 8, col)


static func light(col: Color, power := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col * power
	return m


## A soft patch of light, added to whatever is behind it.
static func glow_sheet(col: Color, size: Vector2, power: float, upright := false) -> MeshInstance3D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.width = 64
		_soft.height = 64
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.gradient = Gradient.new()
		_soft.gradient.offsets = [0.0, 0.45, 1.0]
		_soft.gradient.colors = [Color.WHITE, Color(0.45, 0.45, 0.45), Color.BLACK]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soft
	m.albedo_color = Color(col.r * power, col.g * power, col.b * power)
	m.disable_fog = true
	if upright:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var q := QuadMesh.new()
	q.size = size
	if not upright:
		q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _body_parts(root: Node3D, info: Dictionary, f: Dictionary) -> void:
	var id: String = info.model
	var box := Vehicles.mesh(id).get_aabb()
	var w: float = info.width * 0.5
	var k := Kit.new()
	var black := Mats.plain("part_black", 0.55)
	var chrome := Mats.plain("part_chrome", 0.16, 0.95)
	var gloss := Mats.plain("part_gloss", 0.3, 0.1)
	var dark := Color("15161a")
	var bright := Color("cfd2d6")
	var second := colour(f.accent, Color.WHITE)
	var front := box.position.z
	match f.front:
		"lip":
			var pts: Array[Vector3] = []
			for i in 9:
				var x := lerpf(-w * 0.86, w * 0.86, i / 8.0)
				pts.append(Vector3(x, 0.27, minf(nose(id, x, 0.36), front + 0.5) - 0.03))
			for i in 8:
				_bar(k, black, pts[i], pts[i + 1], 0.09, 0.14, dark)
				_bar(k, gloss, pts[i] + Vector3(0, -0.05, -0.05), pts[i + 1] + Vector3(0, -0.05, -0.05), 0.02, 0.1, second)
		"bull", "nudge":
			var tall: bool = f.front == "bull"
			var z := front - 0.1
			var up := 0.98 if tall else 0.62
			for sg: float in [-1.0, 1.0]:
				_tube(k, chrome, [Vector3(sg * w * 0.42, 0.3, front + 0.12), Vector3(sg * w * 0.42, 0.36, z), Vector3(sg * w * 0.4, up, z - 0.02)], 0.032, bright)
				if tall:
					_tube(k, chrome, [Vector3(sg * w * 0.41, 0.5, z), Vector3(sg * w * 0.84, 0.52, z + 0.05), Vector3(sg * w * 0.84, 0.86, z + 0.05), Vector3(sg * w * 0.4, 0.92, z)], 0.024, bright)
			for y: float in ([0.5, 0.74, up] if tall else [0.42, up]):
				_tube(k, chrome, [Vector3(-w * 0.41, y, z), Vector3(w * 0.41, y, z)], 0.026, bright)
			if not tall:
				for sg: float in [-1.0, 1.0]:
					_spot(k, Vector3(sg * w * 0.24, 0.74, z - 0.02), 0.1)
	var end := box.end.z
	var ledge := roof(id)
	var van: bool = info.kind == "psv" or id == "kifaru"
	match f.rear:
		"lip", "wing":
			# Tall cars carry it on the roof, low ones on the boot.
			var z := ledge.y - 0.12 if van else end - 0.3
			var y := top(id, 0.0, z)
			var big: bool = f.rear == "wing"
			var lift := (0.3 if van else 0.28) if big else 0.05
			var half := w * (0.9 if big else 0.78)
			if id == "shamba":
				y = top(id, 0.0, ledge.y - 0.12)
				z = ledge.y - 0.12
			_bar(k, gloss, Vector3(-half, y + lift, z), Vector3(half, y + lift, z), 0.045 if big else 0.06, 0.34 if big else 0.2, second)
			if big:
				for sg: float in [-1.0, 1.0]:
					k.box(black, Vector3(sg * half * 0.62, y + lift * 0.5, z), Vector3(0.04, lift + 0.06, 0.2), Basis.IDENTITY, 0.5, dark, false)
					k.box(black, Vector3(sg * half, y + lift + 0.03, z), Vector3(0.025, 0.17, 0.4), Basis.IDENTITY, 0.5, dark, false)
		"ladder":
			var x0 := w * 0.42
			var x1 := w * 0.74
			var up := top(id, x0, ledge.y - 0.15)
			var z := tail(id, x0, 0.9) + 0.07
			for x: float in [x0, x1]:
				_tube(k, chrome, [Vector3(x, 0.55, z), Vector3(x, up - 0.05, z), Vector3(x, up + 0.07, z - 0.12), Vector3(x, up + 0.05, z - 0.4)], 0.018, bright)
			for i in 6:
				var y := lerpf(0.65, up - 0.1, i / 5.0)
				_tube(k, chrome, [Vector3(x0, y, z), Vector3(x1, y, z)], 0.014, bright)
	_on_the_roof(k, id, w, ledge, f, black, chrome, gloss)
	if f.graphic == "legend":
		_legend(k, id, w, ledge, chrome)
	var axles: Array = info.axles
	if f.skirts != "none":
		var m := chrome if f.skirts == "chrome" else gloss if f.skirts == "match" else black
		var col := bright if f.skirts == "chrome" else second if f.skirts == "match" else dark
		var z0: float = axles[0] + axles[3] + 0.12
		var z1: float = axles[1] - axles[3] - 0.12
		var x := maxf(flank(id, lerpf(z0, z1, 0.3), 0.42), flank(id, lerpf(z0, z1, 0.7), 0.42)) + 0.015
		for sg: float in [-1.0, 1.0]:
			_bar(k, m, Vector3(sg * x, 0.3, z0), Vector3(sg * x, 0.3, z1), 0.13, 0.05, col)
			_bar(k, m, Vector3(sg * (x + 0.02), 0.24, z0), Vector3(sg * (x + 0.02), 0.24, z1), 0.02, 0.12, col)
	if f.flaps != "none":
		var col: Color = {"black": dark, "red": Color("a3100f"), "white": Color("e4e4e0")}[f.flaps]
		for z: float in [axles[0], axles[1]]:
			for sg: float in [-1.0, 1.0]:
				k.box(black, Vector3(sg * axles[2], axles[3] * 0.82, z + axles[3] + 0.09), Vector3(0.24, axles[3] * 1.05, 0.015), Basis(Vector3.RIGHT, -0.1), 0.5, col, false)
	match f.exhaust:
		"sport":
			_pipe(k, chrome, Vector3(w * 0.5, 0.29, tail(id, w * 0.5, 0.36)), Vector3(0, 0, 1), 0.055)
		"twin":
			for x: float in [w * 0.42, w * 0.58, -w * 0.42, -w * 0.58]:
				_pipe(k, chrome, Vector3(x, 0.29, tail(id, x, 0.36)), Vector3(0, 0, 1), 0.045)
		"side":
			for sg: float in [-1.0, 1.0]:
				var z: float = axles[1] - axles[3] - 0.3
				_pipe(k, chrome, Vector3(sg * (flank(id, z, 0.42) - 0.02), 0.27, z), Vector3(sg, 0, 0.35).normalized(), 0.045)
	var built: Dictionary = f.get("build", {})
	if not built.is_empty():
		_nganya(k, id, w, ledge, built, axles, gloss, black, chrome, second)
	if f.strips != "none":
		var m := light(GLOW[f.strips])
		var y := top(id, 0.0, (ledge.x + ledge.y) * 0.5) - 0.17
		if not van:
			y = 0.33
		var n := 10
		var a: float = ledge.x + 0.1 if van else axles[0] + axles[3] + 0.15
		var b: float = ledge.y - 0.1 if van else axles[1] - axles[3] - 0.15
		for sg: float in [-1.0, 1.0]:
			var last := Vector3.INF
			for i in n + 1:
				var z := lerpf(a, b, i / float(n))
				var p := Vector3(sg * (flank(id, z, y) + 0.012), y, z)
				if last != Vector3.INF and absf(last.x) > 0.1 and absf(p.x) > 0.1:
					_bar(k, m, last, p, 0.028, 0.02, Color.WHITE)
				last = p
	if not k._st.is_empty():
		root.add_child(k.node())
	if f.lamps != "stock":
		for l: Variant in lamp_boxes(id):
			if l != null:
				var c: Vector3 = l.get_center()
				var size: float = clampf(maxf(l.size.x, l.size.y), 0.15, 0.5)
				var g := glow_sheet(GLOW[f.lamps], Vector2.ONE * size * 2.6, 1.0, true)
				g.position = Vector3(c.x, c.y, l.position.z - 0.1)
				root.add_child(g)


## Chrome for the Legend edition: a peaked visor, a rail round the roof, and a line along each side.
func _legend(k: Kit, id: String, w: float, ledge: Vector2, chrome: Material) -> void:
	var bright := Color("dfe2e5")
	var y := top(id, 0.0, (ledge.x + ledge.y) * 0.5)
	for i in 8:
		var a := lerpf(-1.0, 1.0, i / 8.0)
		var b := lerpf(-1.0, 1.0, (i + 1) / 8.0)
		var at := func(x: float) -> Vector3: return Vector3(x * w * 0.76, y + 0.03 - 0.05 * x * x, ledge.x - 0.16 + 0.1 * x * x)
		_bar(k, chrome, at.call(a), at.call(b), 0.02, 0.24, bright)
	var x0 := w * 0.6
	var z0 := ledge.x + 0.35
	var z1 := ledge.y - 0.2
	var rail := [Vector3(-x0, y + 0.12, z0), Vector3(-x0, y + 0.12, z1), Vector3(x0, y + 0.12, z1), Vector3(x0, y + 0.12, z0)]
	_tube(k, chrome, rail, 0.018, bright)
	for sg: float in [-1.0, 1.0]:
		for i in 6:
			var z := lerpf(z0, z1, i / 5.0)
			_tube(k, chrome, [Vector3(sg * x0, top(id, sg * x0, z) - 0.01, z), Vector3(sg * x0, y + 0.12, z)], 0.014, bright)
		var last := Vector3.INF
		for i in 13:
			var z := lerpf(ledge.x + 0.1, ledge.y - 0.05, i / 12.0)
			var p := Vector3(sg * (flank(id, z, 0.86) + 0.008), 0.86, z)
			if last != Vector3.INF and absf(p.x) > w * 0.7 and absf(last.x) > w * 0.7:
				_bar(k, chrome, last, p, 0.03, 0.016, bright)
			last = p


static var _chaser: ShaderMaterial

## What the artisans built. Better work adds more.
func _nganya(k: Kit, id: String, w: float, ledge: Vector2, q: Dictionary, axles: Array, gloss: Material, black: Material, chrome: Material, col: Color) -> void:
	var dark := Color("15161a")
	var body: int = q.get("body", 0)
	var roof_y := top(id, 0.0, (ledge.x + ledge.y) * 0.5)
	var last: float = flank(id, axles[1], 0.8)
	if body > 0:
		# A visor over the windscreen, three slats deep.
		for i in 3:
			_bar(k, gloss, Vector3(-w * 0.72, roof_y + 0.05 + i * 0.035, ledge.x - 0.02 - i * 0.07), Vector3(w * 0.72, roof_y + 0.05 + i * 0.035, ledge.x - 0.02 - i * 0.07), 0.02, 0.13, col if i != 1 else dark)
		for sg: float in [-1.0, 1.0]:
			k.box(black, Vector3(sg * w * 0.72, roof_y + 0.05, ledge.x - 0.04), Vector3(0.03, 0.14, 0.28), Basis.IDENTITY, 0.5, dark, false)
	if body >= 4:
		# Flares over the wheels.
		for z: float in [axles[0], axles[1]]:
			for sg: float in [-1.0, 1.0]:
				var prev := Vector3.INF
				for i in 11:
					var a := lerpf(-0.1, PI + 0.1, i / 10.0)
					var y: float = axles[3] + sin(a) * (axles[3] + 0.09)
					var p := Vector3(sg * (flank(id, z, 0.8) + 0.02), y, z + cos(a) * (axles[3] + 0.09))
					if prev != Vector3.INF:
						_bar(k, gloss, prev, p, 0.07, 0.07, col)
					prev = p
	if body >= 7:
		# Tall fins at the back corners of the roof.
		for sg: float in [-1.0, 1.0]:
			var x := sg * w * 0.62
			var y := top(id, x, ledge.y - 0.25) - 0.02
			var pts := [Vector3(x, y, ledge.y - 1.05), Vector3(x, y, ledge.y - 0.05), Vector3(x + sg * 0.05, y + 0.34, ledge.y + 0.1)]
			for side: float in [-1.0, 1.0]:
				k.tri(gloss, pts.map(func(v: Vector3) -> Vector3: return v + Vector3(side * 0.018, 0, 0)), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3(side, 0, 0), [col, col, col])
	var sound: int = q.get("sound", 0)
	if sound > 0:
		# Horn speakers on the roof, and from there on cones let into the sides behind the back wheel.
		for i in (1 if sound < 4 else 2):
			for sg: float in [-1.0, 1.0]:
				var c := Vector3(sg * w * (0.28 + i * 0.26), roof_y + 0.22, ledge.x + 0.42)
				k.cyl(gloss, c + Vector3(0, 0, 0.16), c + Vector3(0, 0, -0.14), 0.035, 0.115, 14, Color("d9d6cc"), 0.5, false)
				k.cyl(black, c + Vector3(0, 0, -0.10), c + Vector3(0, 0, -0.105), 0.1, 0.1, 14, dark)
				k.box(black, c + Vector3(0, -0.12, 0.05), Vector3(0.03, 0.16, 0.05), Basis.IDENTITY, 0.5, dark, false)
		var n := clampi((sound - 1) / 2, 0, 3)
		for i in n:
			for sg: float in [-1.0, 1.0]:
				var z: float = axles[1] - axles[3] - 0.42 - i * 0.36
				var c := Vector3(sg * flank(id, z, 0.72), 0.72, z)
				var out := Vector3(sg, 0, 0)
				k.cyl(chrome, c - out * 0.02, c + out * 0.025, 0.155, 0.15, 20, Color("cfd2d6"))
				k.cyl(black, c + out * 0.026, c + out * 0.028, 0.132, 0.132, 20, Color("0b0b0d"))
				k.cyl(gloss, c + out * 0.028, c + out * 0.045, 0.075, 0.03, 16, col)
	if q.get("lights", 0) > 0:
		if _chaser == null:
			_chaser = ShaderMaterial.new()
			_chaser.shader = load("res://scripts/career/chaser.gdshader")
			_chaser.resource_name = "chaser"
		var rows := [roof_y - 0.12]
		if q.lights >= 4:
			rows.append(0.92 if id == "matatu" else 1.2)
		if q.lights >= 7:
			rows.append(0.36)
		for y: float in rows:
			for sg: float in [-1.0, 1.0]:
				var prev := Vector3.INF
				var a: float = ledge.x + 0.05 if y > 1.0 or y > roof_y - 0.2 else axles[0] + axles[3] + 0.14
				var b: float = ledge.y - 0.04 if y > 0.5 else axles[1] - axles[3] - 0.14
				for i in 13:
					var z := lerpf(a, b, i / 12.0)
					var p := Vector3(sg * (flank(id, z, y) + 0.014), y, z)
					if prev != Vector3.INF and absf(p.x) > last * 0.7 and absf(prev.x) > last * 0.7:
						_bar(k, _chaser, prev, p, 0.024, 0.02, Color.WHITE)
					prev = p
		_bar(k, _chaser, Vector3(-w * 0.6, roof_y - 0.1, tail(id, 0.0, roof_y - 0.12) + 0.02), Vector3(w * 0.6, roof_y - 0.1, tail(id, 0.0, roof_y - 0.12) + 0.02), 0.026, 0.02, Color.WHITE)


func _on_the_roof(k: Kit, id: String, w: float, ledge: Vector2, f: Dictionary, black: Material, chrome: Material, gloss: Material) -> void:
	var dark := Color("15161a")
	var a := ledge.x + 0.15
	var b := ledge.y - 0.12
	var half := w * 0.68
	match f.roof:
		"rack", "luggage":
			var y := func(z: float) -> float: return top(id, 0.0, z) + 0.11
			for sg: float in [-1.0, 1.0]:
				_tube(k, black, [Vector3(sg * half, y.call(a), a), Vector3(sg * half, y.call(b), b)], 0.02, dark)
				_tube(k, black, [Vector3(sg * half, y.call(a) + 0.09, a), Vector3(sg * half, y.call(b) + 0.09, b)], 0.016, dark)
			var n := maxi(3, int((b - a) / 0.42))
			for i in n + 1:
				var z := lerpf(a, b, i / float(n))
				_tube(k, black, [Vector3(-half, y.call(z), z), Vector3(half, y.call(z), z)], 0.014, dark)
				for sg: float in [-1.0, 1.0]:
					_tube(k, black, [Vector3(sg * half, y.call(z) - 0.13, z), Vector3(sg * half, y.call(z) + 0.09, z)], 0.014, dark)
			if f.roof == "luggage":
				var cloth := Mats.plain("part_cloth", 0.9)
				var bags := [[-0.45, 0.12, 0.7, 0.24, 0.42, "6b3a24"], [0.35, 0.1, 0.62, 0.3, 0.46, "2b3f63"], [-0.3, 0.42, 0.8, 0.26, 0.5, "b9a06a"], [0.45, 0.45, 0.5, 0.34, 0.5, "7a2a2c"], [0.0, 0.76, 0.9, 0.22, 0.44, "3d5a3a"]]
				for g: Array in bags:
					var z := lerpf(a + 0.25, b - 0.25, g[1] + 0.05)
					k.box(cloth, Vector3(g[0] * half, y.call(z) + 0.02 + g[3] * 0.5, z), Vector3(g[2] * half, g[3], g[4]), Basis(Vector3.UP, g[0] * 0.25), 0.5, Color(g[5]))
					k.box(black, Vector3(g[0] * half, y.call(z) + 0.03 + g[3], z), Vector3(g[2] * half * 0.12, 0.012, g[4] * 1.02), Basis(Vector3.UP, g[0] * 0.25), 0.5, dark)
		"fins":
			for i in 5:
				var z := lerpf(a + 0.2, b, i / 4.0)
				var y := top(id, 0.0, z) - 0.01
				var tip := Vector3(0, y + 0.15, z + 0.12)
				for sg: float in [-1.0, 1.0]:
					k.tri(gloss, [Vector3(sg * 0.035, y, z - 0.12), Vector3(sg * 0.035, y, z + 0.13), tip], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3(sg, 0.2, 0).normalized(), [dark, dark, dark])
		"bar":
			var y := top(id, 0.0, a) + 0.1
			k.box(black, Vector3(0, y, a), Vector3(half * 1.8, 0.05, 0.09), Basis.IDENTITY, 0.5, dark, false)
			for sg: float in [-1.0, 1.0]:
				k.box(black, Vector3(sg * half * 0.8, y - 0.07, a), Vector3(0.05, 0.14, 0.07), Basis.IDENTITY, 0.5, dark, false)
			for i in 6:
				_spot(k, Vector3(lerpf(-half * 0.8, half * 0.8, i / 5.0), y + 0.1, a - 0.02), 0.085)


## A round lamp that faces the road.
func _spot(k: Kit, at: Vector3, r: float) -> void:
	k.cyl(Mats.plain("part_black", 0.55), at + Vector3(0, 0, 0.07), at, r * 0.7, r, 12, Color("15161a"))
	k.cyl(Mats.plain("part_chrome", 0.16, 0.95), at, at - Vector3(0, 0, 0.015), r, r, 12, Color("cfd2d6"))
	k.cyl(_lit(), at - Vector3(0, 0, 0.015), at - Vector3(0, 0, 0.022), r * 0.84, r * 0.8, 12, Color("fff4d8"))


static func _lit() -> Material:
	var m := Mats.plain("part_lit", 0.2)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _pipe(k: Kit, m: Material, at: Vector3, way: Vector3, r: float) -> void:
	k.cyl(m, at - way * 0.12, at + way * 0.09, r, r * 1.1, 12, Color("c9ccd0"), 0.5, false)
	k.cyl(Mats.plain("part_black", 0.55), at + way * 0.05, at + way * 0.055, r * 1.02, r * 1.02, 12, Color("050506"))


# ---- Wheels

static var _rims := {}

func _wheels(p: Player, f: Dictionary) -> void:
	for i in p._wheels.size():
		var pivot := p._wheels[i]
		var w: MeshInstance3D = pivot.get_child(0).get_child(0)
		var right := pivot.position.x > 0.0
		if f.rims == "stock" and f.rim_colour == "silver":
			w.mesh = Vehicles.mesh("wheel")
			w.material_override = Mats.trim()
		else:
			w.mesh = rim("five" if f.rims == "stock" else f.rims, f.rim_colour, f.tread == "trail" or f.rims == "trail")
			w.material_override = null
		var old := pivot.get_node_or_null("calliper")
		if old:
			pivot.remove_child(old)
			old.queue_free()
		if f.rims != "stock":
			var k := Kit.new()
			var out := 1.0 if right else -1.0
			var size := p._radius / Vehicles.WHEEL_RADIUS
			k.cyl(Mats.plain("part_disc", 0.35, 0.8), Vector3(-0.005 * out, 0, 0), Vector3(0.012 * out, 0, 0), 0.155 * size, 0.155 * size, 18, Color("7c7f82"))
			var col: Color = {"none": Color("3a3c3f"), "red": Color("c01810"), "yellow": Color("eab308"), "blue": Color("1b4fa8"), "green": Color("179548")}[f.callipers]
			k.box(Mats.plain("part_gloss", 0.3, 0.1), Vector3(0.01 * out, 0.06 * size, 0.12 * size), Vector3(0.06, 0.15, 0.07) * size, Basis(Vector3.RIGHT, 0.45), 0.5, col, false)
			var mi := k.node(false)
			mi.name = "calliper"
			pivot.add_child(mi)


## A wheel of the same size as the stock one: axis along x, outer face at +x.
static func rim(style: String, tint: String, knobs: bool) -> ArrayMesh:
	var key := "%s %s %s" % [style, tint, knobs]
	if _rims.has(key):
		return _rims[key]
	var k := Kit.new()
	var rubber := Mats.plain("part_rubber", 0.92)
	var metal := Mats.plain("part_rim", 0.28, 0.75)
	var shine := Mats.plain("part_chrome", 0.16, 0.95)
	var col: Color = Color("1b1c1e") if style == "steel" and tint == "silver" else colour(tint, Color("b9bcc0"))
	var tyre := Color("1c1c1d")
	var r := Vehicles.WHEEL_RADIUS
	var w := 0.105
	var hole := 0.218 if style != "trail" else 0.195
	_lathe(k, rubber, [[-w, hole], [-w, r * 0.93], [-w * 0.7, r], [w * 0.7, r], [w, r * 0.94], [w + 0.004, r * 0.84], [w - 0.012, hole]], 24, tyre)
	if knobs:
		for i in 18:
			for sg: float in [-1.0, 1.0]:
				var a := TAU * (i + (0.5 if sg > 0.0 else 0.0)) / 18.0
				k.box(rubber, Vector3(sg * w * 0.62, cos(a) * r, sin(a) * r), Vector3(w * 0.75, 0.022, 0.06), Basis(Vector3.RIGHT, a), 0.5, tyre, false)
	var deep := style == "dish"
	_lathe(k, shine if deep else metal, [[w - 0.012, hole + 0.002], [w - 0.002, hole - 0.004], [w - 0.02, hole - 0.016], [-0.03 if deep else 0.0, hole - 0.024], [-w, hole - 0.024]], 24, Color("d4d6d9") if deep else col)
	var face := 0.02 if deep else 0.075
	var hub := 0.05
	match style:
		"steel":
			_lathe(k, metal, [[0.045, hole - 0.02], [0.06, hole * 0.8], [0.035, hole * 0.55], [0.055, hole * 0.4], [0.06, 0.001]], 24, col)
			for i in 10:
				var a := TAU * i / 10.0
				var c := Vector3(0.058, cos(a) * hole * 0.76, sin(a) * hole * 0.76)
				k.cyl(rubber, c - Vector3(0.012, 0, 0), c + Vector3(0.003, 0, 0), 0.017, 0.017, 8, Color("050506"))
		"mesh":
			for i in 14:
				var a := TAU * i / 14.0
				for turn: float in [-0.42, 0.42]:
					_spoke(k, metal, a, a + turn, hub * 0.8, hole - 0.012, face, 0.016, 0.013, col)
		"turbine":
			for i in 14:
				var a := TAU * i / 14.0
				_spoke(k, metal, a, a + 0.5, hub, hole - 0.012, face, 0.014, 0.05, col)
		_:
			var n: int = {"five": 5, "ten": 10, "dish": 7, "trail": 6}[style]
			var wide: float = {"five": 0.05, "ten": 0.02, "dish": 0.032, "trail": 0.062}[style]
			for i in n:
				var a := TAU * i / n
				_spoke(k, metal, a, a, hub * 0.7, hole - 0.012, face, wide * 0.8, wide * (1.15 if style != "ten" else 0.9), col)
	if style != "steel":
		k.cyl(metal, Vector3(-0.02, 0, 0), Vector3(face + 0.012, 0, 0), hub, hub * 0.92, 14, col)
		k.cyl(shine, Vector3(face + 0.01, 0, 0), Vector3(face + 0.02, 0, 0), hub * 0.55, hub * 0.45, 12, Color("cfd2d6"))
		for i in 5:
			var a := TAU * (i + 0.5) / 5.0
			var c := Vector3(face + 0.012, cos(a) * hub * 0.75, sin(a) * hub * 0.75)
			k.cyl(shine, c, c + Vector3(0.008, 0, 0), 0.007, 0.006, 6, Color("8d9094"))
	var mi := k.node()
	_rims[key] = mi.mesh
	mi.free()
	return _rims[key]


## One spoke from the hub to the rim: a tapered bar, raised in the middle.
static func _spoke(k: Kit, m: Material, a0: float, a1: float, r0: float, r1: float, x: float, wide0: float, wide1: float, col: Color) -> void:
	var p0 := Vector3(0, cos(a0), sin(a0)) * r0
	var p1 := Vector3(0, cos(a1), sin(a1)) * r1
	var side := (p1 - p0).normalized().cross(Vector3.RIGHT).normalized()
	var low := x - 0.035
	var top_x := [x + 0.004, x - 0.008]
	var a: Array[Vector3] = [p0 - side * wide0 * 0.5, p0 + side * wide0 * 0.5, p1 + side * wide1 * 0.5, p1 - side * wide1 * 0.5]
	var up: Array[Vector3] = []
	var down: Array[Vector3] = []
	for i in 4:
		var h: float = top_x[0] if i < 2 else top_x[1]
		var inward: Vector3 = (((p0 if i < 2 else p1) - a[i]) * 0.3)
		up.append(a[i] + inward + Vector3(h, 0, 0))
		down.append(a[i] + Vector3(low, 0, 0))
	var none := Rect2(0, 0, 0, 0)
	k.quad(m, up[0], up[1], up[2], up[3], Vector3.RIGHT, none, col)
	k.quad(m, down[0], up[0], up[3], down[3], (-side + Vector3.RIGHT * 0.5).normalized(), none, col.darkened(0.15))
	k.quad(m, down[1], up[1], up[2], down[2], (side + Vector3.RIGHT * 0.5).normalized(), none, col.darkened(0.15))


## Turns a profile of [x, radius] points round the x axis.
static func _lathe(k: Kit, m: Material, points: Array, sides: int, col: Color) -> void:
	for j in points.size() - 1:
		var a: Array = points[j]
		var b: Array = points[j + 1]
		var n := Vector2(a[1] - b[1], b[0] - a[0]).normalized()      # along the axis and away from it
		for i in sides:
			var t0 := TAU * i / sides
			var t1 := TAU * (i + 1) / sides
			var u0 := Vector3(0, cos(t0), sin(t0))
			var u1 := Vector3(0, cos(t1), sin(t1))
			var v: Array[Vector3] = [Vector3(a[0], 0, 0) + u0 * a[1], Vector3(a[0], 0, 0) + u1 * a[1], Vector3(b[0], 0, 0) + u1 * b[1], Vector3(b[0], 0, 0) + u0 * b[1]]
			var nn: Array[Vector3] = []
			for u: Vector3 in [u0, u1, u1, u0]:
				nn.append(Vector3(n.x, 0, 0) + u * n.y)
			var s := k._tool(m)
			var flip := (v[1] - v[0]).cross(v[2] - v[0]).dot(nn[0] + nn[1]) > 0.0
			for q: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
				k._v(s, v[q], Vector2.ZERO, nn[q], col)
