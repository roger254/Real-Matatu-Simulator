class_name Weather
extends Node3D
## Rain. It wets the road, dims the light, takes some grip and fills the potholes with water.
## Hitting a full pothole too fast damages the car. main calls begin() for each trip; everything else happens here.

const CHANCE := 0.35
const FIRST_TRIPS := 2        # never on the very first trips
const GRIP := 0.82
const BRAKE := 0.88
const EXTRA_TIME := 1.1       # a wet timetable is kinder
const SAFE_KMH := 30.0        # slower than this, a pothole does no damage
const WORST := 8.0            # most wear from one hole, in points of 100
const LIMIT := 20.0           # and from one trip
const HARD_KMH := 48.0        # faster than this bends a wheel
const STREAKS := 450          # in each of two halves; slow phones draw one

static var force := -1        # tests: 0 dry, 1 rain

var main: Node
var raining := false
var damage := 0.0             # wear this trip has added, in points
var bent := false
var _clock := 0.0
var _route: Route
var _rain: Array[MeshInstance3D] = []
var _splash: MeshInstance3D
var _water: MeshInstance3D
var _sound: AudioStreamPlayer
var _drops := _shader("rain")
var _rings := _shader("splash")
var _pool := _shader("puddle")
var _last_eye := Vector3.ZERO
var _drive := Vector3.ZERO
var _rest := 0.0
var _dry_fog := 0.0

static var _skies := {}


static func _shader(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m


func setup(m: Node) -> void:
	main = m
	_dry_fog = main.env.fog_density
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 2:
		_rain.append(_cloud(rng, STREAKS, _drops, false))
	_splash = _cloud(rng, 160, _rings, true)
	main.player.bumped.connect(_on_bump)
	main.sfx._make("splash", 0.45, -7.0, func(t: float) -> float: return (randf() * 2.0 - 1.0) * exp(-t * 9.0) * 0.5 + sin(TAU * 58.0 * t) * exp(-t * 14.0) * 0.6)
	_show(false)


## Many tiny quads in one mesh. The normal carries a random place for the shader.
func _cloud(rng: RandomNumberGenerator, count: int, m: Material, flat: bool) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for i in count:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(c.x, 0, c.y * 2.0 - 1.0) if flat else Vector3(c.x, c.y, 0))
			n.append(at)
			uv.append(Vector2(c.x * 0.5 + 0.5, c.y))
		for j: int in [0, 1, 2, 0, 2, 3]:
			index.append(i * 4 + j)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	# Stored as custom floats would cost more; the normal is packed, which is fine for a random place.
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16000.0
	add_child(mi)
	return mi


## The same number of trips always gives the same sky, so the menu shows the weather you will drive in.
static func rolls_rain(trips: int, shifts: int) -> bool:
	if force >= 0:
		return force == 1
	if trips < FIRST_TRIPS:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(trips * 1009 + shifts * 31)
	return rng.randf() < CHANCE


## Call after the car, the trip and the light are set up.
func begin(dry := false) -> void:
	raining = not dry and rolls_rain(main.career.trips, main.career.shifts)
	damage = 0.0
	bent = false
	main.player.wet = raining
	_route = null
	_show(raining)
	_wet_paint()
	RenderingServer.global_shader_parameter_set("wet", 1.0 if raining else 0.0)
	main.env.fog_density = _dry_fog + 0.0037 if raining else _dry_fog
	main.sun.visible = not raining
	if not raining:
		return
	var evening: bool = main.is_evening()
	main.env.sky.sky_material.panorama = _grey_sky(evening)
	main.env.fog_light_color = Color("8d8985") if evening else Color("a3abb2")
	main.env.ambient_light_energy = 0.8 if evening else 0.95
	main.player.grip *= minf(GRIP * main.player.in_rain, 1.0)
	main.player.brake *= minf(BRAKE * main.player.in_rain, 1.0)
	for i in main.trip.due.size():
		main.trip.due[i] *= EXTRA_TIME


## Tar patches and road paint are laid over the street, and must shine with it.
func _wet_paint() -> void:
	for n: Node in main.world.get_children():
		if not n is MeshInstance3D or n.mesh == null:
			continue
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			if m is StandardMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				if not m.has_meta("dry"):
					m.set_meta("dry", m.roughness)
				m.roughness = 0.42 if raining else m.get_meta("dry")
				m.metallic_specular = 0.35 if raining else 0.5


func _show(on: bool) -> void:
	visible = on
	if _water:
		_water.queue_free()
		_water = null


static func _grey_sky(evening: bool) -> Texture2D:
	if _skies.has(evening):
		return _skies[evening]
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var clouds := noise.get_seamless_image(256, 128)
	var img := Image.create_empty(256, 128, true, Image.FORMAT_RGB8)
	var tint := Color(0.93, 0.87, 0.82) if evening else Color(0.93, 0.97, 1.0)
	for y in 128:
		# Brighter near the horizon, where the cloud is thin.
		var up := clampf((64.0 - y) / 64.0, 0.0, 1.0)
		for x in 256:
			var g := lerpf(0.74, 0.5, sqrt(up)) + (clouds.get_pixel(x, y).r - 0.5) * 0.34 * smoothstep(0.0, 0.25, up)
			if y > 64:
				g = 0.36
			img.set_pixel(x, y, Color(tint.r * g, tint.g * g, tint.b * g))
	img.generate_mipmaps()
	_skies[evening] = ImageTexture.create_from_image(img)
	return _skies[evening]


## Water in every hole, and shallow puddles that do no harm. A real hole keeps its broken rim round the water.
func _fill_holes() -> void:
	_route = main.route
	if _water:
		_water.queue_free()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = Route.POTHOLES.size() + int(_route.reversed_trip)
	for h in Route.POTHOLES:
		_puddle(st, rng, h.x, h.y, h.z * 1.12, h.z * 1.3, 1.0)
		if Route.on_back(h.x):
			_puddle(st, rng, h.x + 4.5, -h.y, h.z * 1.12, h.z * 1.3, 1.0)
	var s := 90.0
	while s < Route.LENGTH - 40.0:
		var d := rng.randf_range(-4.6, -1.0) if Route.on_back(s) else rng.randf_range(-7.4, -1.8)
		if rng.randf() < 0.25 and not Route.on_back(s):
			d = -d
		if not Route.POTHOLES.any(func(h: Vector3) -> bool: return absf(h.x - s) < 5.0) and not RoadSigns.near_crossing(s):
			_puddle(st, rng, s, d, rng.randf_range(0.5, 1.1), rng.randf_range(0.8, 2.2), 0.0)
		s += rng.randf_range(14.0, 46.0)
	_water = MeshInstance3D.new()
	_water.mesh = st.commit()
	_water.material_override = _pool
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)


func _puddle(st: SurfaceTool, rng: RandomNumberGenerator, s: float, d: float, wide: float, long: float, deep: float) -> void:
	var col := Color(rng.randf(), rng.randf(), 0.0, deep)
	var up := Vector3(0, 1, 0)
	var c: Array[Vector3] = []
	for k: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		c.append(_route.point(s + k.x * long, d + k.y * wide, 0.021))
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(col)
		st.set_normal(up)
		st.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
		st.set_uv2(Vector2(c[i].x, c[i].z))
		st.add_vertex(c[i])


func _process(dt: float) -> void:
	if not raining or main == null:
		return
	if main.route != _route:
		_fill_holes()
		_wet_paint()
	var cam: Camera3D = main.cam
	var paused: bool = main.state == 2
	if not paused:
		_clock += dt
	if dt > 0.0:
		var v := (cam.global_position - _last_eye) / dt
		_drive = _drive.lerp(v if v.length() < 60.0 else Vector3.ZERO, clampf(dt * 6.0, 0.0, 1.0))
	_last_eye = cam.global_position
	# Showers come and go, but it never quite stops.
	var amount := 0.75 + 0.25 * sin(_clock * 0.11)
	var inside: bool = main.conductor.inside()
	for m: ShaderMaterial in [_drops, _rings, _pool]:
		m.set_shader_parameter("clock", _clock)
	_drops.set_shader_parameter("drive", _drive)
	_drops.set_shader_parameter("clear", 6.5 if inside else 1.2)
	_drops.set_shader_parameter("amount", amount)
	var p: Player = main.player
	var ahead := Route.forward(p.yaw)
	_rings.set_shader_parameter("middle", main.route.point(p.s + 6.0, p.d))
	_rings.set_shader_parameter("rise", ahead * main.route.slope_at(p.s))
	_rings.set_shader_parameter("amount", amount)
	_splash.visible = not inside
	# The game has already lowered the picture size on a slow phone: draw half the rain there.
	_rain[1].visible = get_viewport().scaling_3d_scale > 0.99
	_listen(paused, inside)


func _listen(paused: bool, inside: bool) -> void:
	if _sound == null:
		_sound = AudioStreamPlayer.new()
		var low := [0.0]
		_sound.stream = main.sfx._wav(1.5, func(_t: float) -> float:
			var hiss := randf() * 2.0 - 1.0
			low[0] = lerpf(low[0], hiss, 0.28)
			return low[0] * 0.5 + hiss * 0.08, true)
		add_child(_sound)
	var on: bool = not paused and not main.career_ui.visible
	_sound.volume_db = -15.0 if inside else -19.0
	if on != _sound.playing:
		_sound.playing = on


func _physics_process(dt: float) -> void:
	_rest = maxf(0.0, _rest - dt)
	if not raining and _sound and _sound.playing:
		_sound.stop()


## A bent wheel, until the trip is over.
func bend() -> void:
	bent = true
	main.player.top_speed *= 0.85
	main.player.grip *= 0.9


func _on_bump(_power: float, why: String) -> void:
	if not raining or not why.begins_with("Pothole"):
		return
	main.sfx.play("splash")
	# Otis pays for his own mistakes on a conductor's shift.
	if main.state != 1 or _rest > 0.0:
		return
	_rest = 0.7
	var kmh: float = main.player.kmh()
	if kmh < SAFE_KMH:
		main.hud.say("Lucky! Slow is safe when water hides the holes", true)
		return
	var hurt: float = clampf(2.0 + (kmh - SAFE_KMH) * 0.2, 2.0, WORST) / main.trip.comfort_factor
	hurt = minf(hurt * main.player.holes, LIMIT - damage)
	if hurt > 0.0:
		damage += hurt
	if kmh > HARD_KMH and not bent:
		bend()
		main.hud.say("A deep hole under the water! A wheel is bent", false)
	else:
		main.hud.say("Pothole under the water! The car is damaged", false)
