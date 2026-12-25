class_name Night
extends Node3D
## The dark of a night shift: a black sky, street lamps, lit windows, headlights and an emptier road.
## main calls begin() for each trip, after the weather. The street itself darkens in shaders/street.gdshader.

const LAMP_EVERY := 40.0
const LAMP_OUT := 2.6         # metres from the middle of the road
const LAMP_UP := 9.2
const NEAR_LAMPS := 4         # lamps that really light people and cars
const STREET_LAYER := 2       # the street has its own painted lamp light, so the real lamps skip it
const HAZE := Color("0d1119")
const SKIP := 2               # one vehicle in two stays at home

var main: Node
var on := false
var _route: Route
var _heads: SpotLight3D
var _own: Node3D
var _lamps: Array[OmniLight3D] = []
var _bulbs: MultiMeshInstance3D

static var _sky: Texture2D
static var _glow: Texture2D
static var _mats := {}


func setup(m: Node) -> void:
	main = m
	_heads = SpotLight3D.new()
	_heads.spot_range = 48.0
	_heads.spot_angle = 34.0
	_heads.spot_angle_attenuation = 0.7
	_heads.spot_attenuation = 0.9
	_heads.light_energy = 16.0
	_heads.light_color = Color("ffeccc")
	add_child(_heads)
	for i in NEAR_LAMPS:
		var l := OmniLight3D.new()
		l.omni_range = 24.0
		l.light_energy = 5.0
		l.light_color = Color("ffbd73")
		l.light_cull_mask = 1
		add_child(l)
		_lamps.append(l)
	visible = false


func begin(night: bool) -> void:
	on = night
	visible = on
	_route = null
	RenderingServer.global_shader_parameter_set("night", 1.0 if on else 0.0)
	Mats.plain("hills", 1.0).albedo_color = Color(0.05, 0.06, 0.09) if on else Color.WHITE
	main.sun.shadow_enabled = not on and main.quality.shadows()
	if not on:
		return
	main.env.sky.sky_material.panorama = _dark_sky()
	main.env.fog_light_color = HAZE
	main.env.ambient_light_energy = 4.5
	# The moon.
	main.sun.visible = not main.weather.raining
	main.sun.light_color = Color("a9bfe8")
	main.sun.light_energy = 0.2
	_dress()
	_follow()


## Runs again when the trip turns onto a back road, which builds a new street and new traffic.
func _dress() -> void:
	_route = main.route
	for street: Node in main.world.get_children():
		if street is StreetSet:
			street.dark_water()
			for mi: Node in street.find_children("*", "MeshInstance3D", true, false):
				mi.layers = STREET_LAYER
	var i := 0
	for c: Dictionary in main.traffic.cars:
		_lights_on(c.node, c.length, c.width, c.kind == "boda")
		if c.has("spare") or c.has("jam"):
			continue
		i += 1
		if i % SKIP == 0:
			c.spare = true
			c.s = -9999.0
			c.node.visible = false
	if _own:
		_own.queue_free()
	_own = Node3D.new()
	add_child(_own)
	_lights_on(_own, main.player.length, main.player.width, false, false)
	_hang_lamps()


static func lit(s: float) -> bool:
	var i := clampi(int((s - Route.START) / Route.TILE), 0, Route.LAYOUT.size() - 1)
	return not Route.LAYOUT[i].get_slice("_", 0) in ["back", "tea", "dry"]


func _hang_lamps() -> void:
	if _bulbs:
		_bulbs.queue_free()
	var at: Array[Vector3] = []
	var s := ceilf(Route.START / LAMP_EVERY) * LAMP_EVERY
	while s < Route.LENGTH + 160.0:
		if lit(s):
			for side: float in [-1.0, 1.0]:
				at.append(_route.point(s, side * LAMP_OUT, LAMP_UP))
		s += LAMP_EVERY
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	q.material = _halo(Color("ffb35c"), true)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i]))
	_bulbs = MultiMeshInstance3D.new()
	_bulbs.multimesh = mm
	_bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bulbs)


## Head and tail lamps, and the pool of light a vehicle pushes along the road. Drawn, not real lights: phones can't afford many.
func _lights_on(root: Node3D, length: float, width: float, bike: bool, pool := true) -> void:
	var st := {}
	var z := length * 0.5 + 0.04
	for x: float in [0.0] if bike else [-width * 0.36, width * 0.36]:
		_quad(st, "head", Vector3(x, 0.78, -z), Vector3(0.42, 0, 0), Vector3(0, 0.42, 0))
		_quad(st, "tail", Vector3(x, 0.88, z), Vector3(0.3, 0, 0), Vector3(0, 0.3, 0))
	if pool:
		_quad(st, "pool", Vector3(0, 0.09, -z - 5.5), Vector3(width * 0.9, 0, 0), Vector3(0, 0, 6.0))
	var mesh := ArrayMesh.new()
	for k: String in st:
		st[k].commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _quad(st: Dictionary, kind: String, at: Vector3, right: Vector3, up: Vector3) -> void:
	if not st.has(kind):
		st[kind] = SurfaceTool.new()
		st[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
		st[kind].set_material(_halo({"head": Color("fff0d0"), "tail": Color("ff2a18"), "pool": Color(0.32, 0.29, 0.22)}[kind], false))
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		st[kind].set_uv(c * 0.5 + Vector2(0.5, 0.5))
		st[kind].add_vertex(at + right * c.x + up * c.y)


static func _halo(col: Color, faces_you: bool) -> StandardMaterial3D:
	var key := col.to_html()
	if _mats.has(key):
		return _mats[key]
	if _glow == null:
		var g := GradientTexture2D.new()
		g.width = 64
		g.height = 64
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(0.5, 0.0)
		g.gradient = Gradient.new()
		g.gradient.offsets = [0.0, 0.22, 0.45, 1.0]
		g.gradient.colors = [Color.WHITE, Color(0.9, 0.9, 0.9), Color(0.22, 0.22, 0.22), Color.BLACK]
		_glow = g
	var m := StandardMaterial3D.new()
	m.albedo_texture = _glow
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	if faces_you:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mats[key] = m
	return m


## Dark above, with a few stars and the glow of the city along the horizon.
static func _dark_sky() -> Texture2D:
	if _sky:
		return _sky
	var img := Image.create_empty(512, 256, false, Image.FORMAT_RGB8)
	var low := Color(0.13, 0.1, 0.085)
	var high := Color(0.018, 0.026, 0.055)
	for y in 256:
		var up := clampf((128.0 - y) / 128.0, 0.0, 1.0)
		var c := low.lerp(high, pow(up, 0.35)) if y < 128 else Color(0.03, 0.03, 0.035)
		img.fill_rect(Rect2i(0, y, 512, 1), c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 260:
		var y := rng.randi_range(4, 108)
		var v := rng.randf_range(0.12, 0.6) * (1.0 - y / 130.0)
		img.set_pixel(rng.randi() % 512, y, Color(v, v, v * 1.1))
	_sky = ImageTexture.create_from_image(img)
	return _sky


func _follow() -> void:
	var p: Player = main.player
	_own.transform = p.transform
	_heads.transform = p.transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Vector3(0, 0.95, -p.length * 0.5 - 0.1))
	var first := roundf(p.s / LAMP_EVERY)
	for i in _lamps.size():
		var s: float = (first + i - 1) * LAMP_EVERY
		_lamps[i].visible = lit(s) and i < main.quality.look.lamps
		_lamps[i].position = _route.point(s, -LAMP_OUT, LAMP_UP)


func _process(_dt: float) -> void:
	if not on:
		return
	if main.route != _route:
		_dress()
	_follow()
