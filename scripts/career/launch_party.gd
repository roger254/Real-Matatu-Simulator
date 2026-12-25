class_name LaunchParty
extends TripExtra
## Launch day of a new nganya: a crowd, coloured smoke, paper in the air and a beat at the first stage, and better fares all day.

const PEOPLE := 26
const GONE := 90.0           # the party is over once the matatu is this far away
const BEAT := 0.46           # seconds between drums

var colour := Color("a326ff")
var _s := 0.0
var _dancers: Array[Node3D] = []
var _bits: Array[Node] = []
var _drum: AudioStreamPlayer
var _t := 0.0
var _over := false


func setup(t: Trip) -> void:
	super(t)
	_s = Route.STAGE_S[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in PEOPLE:
		var p := Vehicles.person(rng)
		p.remove_from_group("people")
		# Most stand on the pavement round the nose of the matatu, some behind it.
		var along := rng.randf_range(-13.0, 15.0)
		var d := rng.randf_range(-16.2, -13.0)
		p.position = t.route.point(_s + along, d, StreetSet.ground(t.route, _s))
		var to := t.route.point(_s, Route.BAY_D) - p.position
		p.rotation.y = atan2(-to.x, -to.z)
		Vehicles.act(p, "hail" if rng.randf() < 0.7 else "talk")
		add_child(p)
		_dancers.append(p)
	for i in 4:
		_smoke(_s + [-7.0, 6.0, 9.0, -9.0][i], [-12.9, -13.1, -8.4, -8.6][i], [colour, Color("ff9a1a"), Color("19c4ff"), Color("ff3d7f")][i])
	_paper()
	var l := Label3D.new()
	l.text = "LAUNCH DAY"
	l.font_size = 160
	l.pixel_size = 0.011
	l.outline_size = 34
	l.modulate = CareerUi.YELLOW
	l.outline_modulate = colour.darkened(0.6)
	l.position = t.route.point(_s + 24.0, -2.0, 4.4)
	l.rotation.y = t.route.yaw_at(_s + 24.0)
	add_child(l)
	_bits.append(l)
	_drum = AudioStreamPlayer.new()
	_drum.stream = _beat()
	_drum.volume_db = -12.0
	add_child(_drum)
	_drum.play()
	t.message.emit("Launch day! The whole street came to see it.", true)


func _soft() -> GradientTexture2D:
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.colors = [Color(1, 1, 1, 1), Color(1, 1, 1, 0)]
	return g


func _smoke(s: float, d: float, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.position = trip.route.point(s, d, 0.2)
	p.direction = Vector3.UP
	p.spread = 16.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.25, 0.1, 0.1)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.scale_amount_curve = Curve.new()
	p.scale_amount_curve.max_value = 2.0
	p.scale_amount_curve.add_point(Vector2(0, 0.3))
	p.scale_amount_curve.add_point(Vector2(1, 1.8))
	p.color_ramp = Gradient.new()
	p.color_ramp.offsets = [0.0, 0.15, 1.0]
	p.color_ramp.colors = [Color(col, 0.0), Color(col, 0.42), Color(col.lerp(Color.WHITE, 0.3), 0.0)]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _soft()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(1.9, 1.9)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_bits.append(p)


func _paper() -> void:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.position = trip.route.point(_s + 2.0, -10.0, 6.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(5.0, 0.4, 10.0)
	p.direction = Vector3.DOWN
	p.spread = 60.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0, -0.45, 0)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.color_initial_ramp = Gradient.new()
	p.color_initial_ramp.offsets = [0.0, 0.33, 0.66, 1.0]
	p.color_initial_ramp.colors = [Color("ffc02e"), Color("e8392b"), Color("2fae57"), Color("3f86e0")]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.05)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_bits.append(p)


## Two bars of drums and a bass line of our own.
static func _beat() -> AudioStreamWAV:
	var rate := 22050
	var n := int(BEAT * 8.0 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var bass := [0, 0, 7, 5, 0, 0, 10, 7]
	for i in n:
		var t := i / float(rate)
		var u := fmod(t, BEAT)
		var b := int(t / BEAT) % 8
		var h := fmod(t, BEAT * 0.5)
		var x := sin(TAU * (48.0 * u + 9.0 * (1.0 - exp(-u * 30.0)))) * exp(-u * 9.0) * 0.8
		x += rng.randf_range(-1.0, 1.0) * exp(-h * 70.0) * 0.12
		if b % 2 == 1:
			x += rng.randf_range(-1.0, 1.0) * exp(-u * 22.0) * 0.3
		x += sin(TAU * 55.0 * pow(2.0, bass[b] / 12.0) * t) * 0.3 * minf(1.0, u * 40.0) * clampf((BEAT - u) * 40.0, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(x * 0.7, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w


func step(dt: float, p: Player) -> void:
	super(dt, p)
	if _over:
		return
	_t += dt
	var far := absf(p.s - _s)
	_drum.volume_db = -12.0 - far * 0.3
	for i in _dancers.size():
		var g := StreetSet.ground(trip.route, _s)
		_dancers[i].position.y = g + absf(sin((_t / BEAT + (i % 3) * 0.08) * PI)) * (0.13 if i % 4 else 0.24)
	if far > GONE:
		_over = true
		_drum.stop()
		for n: Node in _dancers + _bits:
			n.queue_free()
		_dancers.clear()
		_bits.clear()


func fare(paid: int) -> int:
	return int(ceilf(paid * NganyaBuild.LAUNCH_FARE / 10.0)) * 10
