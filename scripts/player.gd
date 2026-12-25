class_name Player
extends Node3D
## The matatu you drive. Arcade steering that is forgiving for a 10-year-old thumb.

signal bumped(strength: float, reason: String)
signal hand_pulled(kmh: float)

const WHEELBASE := 2.9
const TOP_SPEED := 27.8      # 100 km/h, the first matatu
const MIN_D := -11.6
const MAX_D := -1.5          # the median
# Dirt: how much grip and braking is left, and the speed above which it pulls you back.
const DIRT_GRIP := 0.72
const DIRT_BRAKE := 0.75
const DIRT_SPEED := 15.0
# The hand brake grips at once and harder than the pedal. Below HAND_FAST km/h nobody minds.
const HAND := 1.35
const HAND_FAST := 30.0
const UNFELT := 5.5          # braking that passengers do not complain about
const HAND_FELT := 8.5       # the shock itself is counted in Trip.hand_braked
# For each person too many.
const LOAD_BRAKE := 0.055
const LOAD_ACCEL := 0.04
const LOAD_GRIP := 0.045
const LOAD_SWAY := 0.007

# The car being driven. use_car() fills these from CarData.
var car_id := CarData.FIRST
var top_speed := TOP_SPEED
var accel := 4.2
var brake := 8.5
var grip := 1.0
var on_dirt := 1.0            # how well the tyres and springs take dirt, rain and holes
var in_rain := 1.0
var holes := 1.0
var length := 4.9
var width := 1.9
var _radius := 0.325

var route: Route
var speed := 0.0             # metres per second, negative in reverse
var yaw := 0.0
var s := 0.0
var d := Route.BAY_D
var track := 0.8              # from the middle of the car to its wheels
var steer := 0.0
var brake_time := 0.0
var brake_cap := INF          # the braking help keeps it gentle
var slowing := 0.0           # current braking force, m/s2
var side_force := 0.0
var locked := true

# Controls, set each frame by the HUD, the keyboard or the test driver.
var in_steer := 0.0
var in_gas := false
var in_brake := false
var signals := TurnSignal.new()
var in_hand := false

var running := true          # the engine
var hand := false            # the hand brake is holding the wheels
var _hand_from := 0.0        # km/h when it was pulled

var _body: Node3D
var _lamps: SignalLamps
var _wheels: Array[Node3D] = []
var _roll := 0.0
var _pitch := 0.0
var _hop := 0.0
var _hop_v := 0.0
var _last_s := 0.0
var load := 0                # people too many, set by main: slower to stop, to turn and to pull away
var _sway := 0.0
var wet := false             # set by the weather
var _dust: CPUParticles3D


## Picks the car for the next setup(). mods are upgrade multipliers: top_speed, accel, brake, grip.
func use_car(id: String, mods := {}) -> void:
	car_id = id if CarData.CARS.has(id) else CarData.FIRST
	var car := CarData.of(car_id)
	top_speed = car.top_speed * float(mods.get("top_speed", 1.0))
	accel = car.accel * float(mods.get("accel", 1.0))
	brake = car.brake * float(mods.get("brake", 1.0))
	grip = car.grip * float(mods.get("grip", 1.0))
	on_dirt = mods.get("dirt", 1.0)
	in_rain = mods.get("wet", 1.0)
	holes = mods.get("holes", 1.0)
	length = car.length
	width = car.width


func setup(r: Route, dest: String) -> void:
	route = r
	for c in get_children():
		c.queue_free()
	_wheels.clear()
	_body = Vehicles.car_body(car_id)
	add_child(_body)
	_lamps = null
	signals = TurnSignal.new()
	add_child(Vehicles.ground_shadow(length - 0.1, width - 0.1))
	var axles: Array = CarData.of(car_id).axles
	_radius = axles[3]
	track = axles[2]
	for z: float in [axles[0], axles[1]]:
		for sgn: float in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(sgn * axles[2], _radius, z)
			var w := Vehicles.wheel()
			w.scale = Vector3.ONE * (_radius / Vehicles.WHEEL_RADIUS)
			w.rotation.y = 0.0 if sgn > 0.0 else PI
			var hub := Node3D.new()
			hub.add_child(w)
			pivot.add_child(hub)
			add_child(pivot)
			_wheels.append(pivot)
	_dust = _make_dust()
	add_child(_dust)
	s = Route.STAGE_S[0]
	_last_s = s
	d = Route.BAY_D
	speed = 0.0
	steer = 0.0
	running = true
	hand = false
	yaw = route.yaw_at(s)
	position = route.point(s, d)
	rotation = Vector3(atan(route.slope_at(s)), yaw, 0.0)


func kmh() -> float:
	return absf(speed) * 3.6


func step(dt: float) -> void:
	var brake := self.brake * (1.0 - LOAD_BRAKE * load)
	var accel := self.accel * (1.0 - LOAD_ACCEL * load)
	var grip := self.grip * (1.0 - LOAD_GRIP * load)
	var gas := in_gas and running and not locked
	var brk := in_brake and not locked
	var pulled := in_hand and not locked
	if pulled and not hand:
		_hand_from = kmh()
		hand_pulled.emit(_hand_from)
	hand = pulled
	brake_time = brake_time + dt if brk else 0.0
	slowing = 0.0
	var dirt := Route.surface_at(s) == "dirt"
	var hold := minf(DIRT_GRIP * on_dirt, 1.0) if dirt else 1.0
	if hand:
		var bite := brake * HAND * (minf(DIRT_BRAKE * on_dirt, 1.0) if dirt else 1.0)
		if absf(speed) > 0.05:
			slowing = minf(bite, HAND_FELT if _hand_from >= HAND_FAST else UNFELT)
		speed = move_toward(speed, 0.0, bite * dt)
	elif brk and speed > 0.05:
		# Braking builds up while held: short presses are gentle, long ones throw passengers forward.
		slowing = lerpf(3.0, minf(brake, brake_cap), clampf(brake_time / 1.3, 0.0, 1.0)) * (minf(DIRT_BRAKE * on_dirt, 1.0) if dirt else 1.0)
		speed = maxf(0.0, speed - slowing * dt)
	elif brk and brake_time > 0.35 and running:
		speed = maxf(-3.5, speed - 2.5 * dt)
	elif gas:
		speed += (accel * (1.0 - pow(clampf(speed / top_speed, 0.0, 1.0), 1.6)) + (3.0 if speed < 0.0 else 0.0)) * dt
	else:
		speed = move_toward(speed, 0.0, (0.55 + 0.012 * absf(speed)) * dt)
	if (gas or absf(speed) > 0.5) and not hand:
		# Hills hold you back on the way up and push you on the way down.
		speed -= 9.8 * route.slope_at(s) * dt
	if locked:
		speed = move_toward(speed, 0.0, 9.0 * dt)
	if dirt:
		# Loose stones drag at speed, and washboard shakes the car.
		speed = move_toward(speed, 0.0, maxf(absf(speed) - DIRT_SPEED * on_dirt, 0.0) * 0.5 * dt)
		_hop_v += randf_range(-1.0, 1.0) * absf(speed) * 0.9 * dt
	_kick_dust(dirt)
	if (d < -Route.half_at(s) - 0.4) and not Route.near_stage(s, 14.0):
		speed = move_toward(speed, signf(speed) * minf(absf(speed), 7.0), 7.0 * dt)
		if absf(speed) > 4.0 and randf() < dt * 5.0:
			_hop_v += 0.5

	steer = move_toward(steer, in_steer, dt * (3.2 if in_steer != 0.0 else 5.0))
	var limit := minf(0.55, atan(WHEELBASE * 5.2 * grip * hold / maxf(speed * speed, 1.0)))
	var yaw_rate := -speed * tan(steer * limit) / WHEELBASE
	var road_yaw := route.yaw_at(s)
	if absf(in_steer) < 0.05 and speed > 1.0:
		# Hands off: ease back in line with the road.
		yaw = lerp_angle(yaw, road_yaw, clampf(dt * 1.9, 0.0, 1.0))
	if load > 0:
		# A full matatu leans and wanders, more with every person and with speed.
		_sway += dt * 1.5
		yaw_rate += sin(_sway) * LOAD_SWAY * load * clampf((speed - 9.0) / 10.0, 0.0, 1.3)
	yaw += yaw_rate * dt
	yaw = road_yaw + clampf(wrapf(yaw - road_yaw, -PI, PI), -0.75, 0.75)
	side_force = absf(speed * yaw_rate)

	position += Route.forward(yaw) * speed * dt
	_last_s = s
	var sd := route.locate(position, s)
	s = clampf(sd.x, 12.0, Route.LENGTH)
	d = sd.y
	if d > MAX_D or d < MIN_D:
		var hit := absf(speed) * absf(sin(wrapf(yaw - road_yaw, -PI, PI)))
		d = clampf(d, MIN_D, MAX_D)
		yaw = lerp_angle(yaw, road_yaw, 0.35)
		if hit > 1.0:
			speed *= 0.8
			bumped.emit(hit, "Careful, the kerb!")
	for b in Route.BUMPS:
		if (_last_s - b) * (s - b) < 0.0:
			_hop_v += clampf(absf(speed) * 0.22, 0.3, 3.2)
			if kmh() > 32.0:
				bumped.emit(kmh() / 12.0, "Slow down for bumps!")
	for h in Route.POTHOLES:
		# Wheels on either side of a hole miss it.
		if (_last_s - h.x) * (s - h.x) < 0.0 and minf(absf(d - track - h.y), absf(d + track - h.y)) < h.z:
			_hop_v += clampf(absf(speed) * 0.2, 0.3, 2.2)
			_roll += 0.03 * signf(d - h.y)
			if kmh() > 24.0:
				bumped.emit(kmh() / 14.0, "Pothole! Steer around them")
	position = route.point(s, d)
	rotation = Vector3(atan(route.slope_at(s)), yaw, 0.0)
	_animate(dt, yaw_rate)
	signals.step(dt, self)
	_blink()


func _blink() -> void:
	if _lamps == null and signals.side != 0:
		_lamps = SignalLamps.on(_body, CarData.of(car_id).model, length, width)
	if _lamps:
		_lamps.show_side(signals.side, signals.lit())


## Dust behind the back wheels. Rain lays it.
func _kick_dust(dirt: bool) -> void:
	if _dust == null:
		return
	_dust.emitting = dirt and not wet and absf(speed) > 3.0
	# The car drags its dust along for a moment, so it hangs behind it.
	_dust.initial_velocity_min = absf(speed) * 0.45
	_dust.initial_velocity_max = absf(speed) * 0.75


func _make_dust() -> CPUParticles3D:
	var out := CPUParticles3D.new()
	out.amount = 30
	out.lifetime = 1.4
	out.emitting = false
	out.local_coords = false
	out.position = Vector3(0, 0.3, length * 0.5)
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	out.emission_box_extents = Vector3(width * 0.5, 0.05, 0.2)
	out.direction = Vector3(0, 0.12, -1)
	out.spread = 9.0
	out.gravity = Vector3(0, 0.3, 0)
	out.scale_amount_min = 0.8
	out.scale_amount_max = 1.5
	out.scale_amount_curve = Curve.new()
	out.scale_amount_curve.add_point(Vector2(0, 0.35))
	out.scale_amount_curve.add_point(Vector2(1, 1.0))
	out.color_ramp = Gradient.new()
	out.color_ramp.offsets = [0.0, 0.12, 1.0]
	out.color_ramp.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)]
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.gradient = Gradient.new()
	puff.gradient.colors = [Color(1, 1, 1, 1), Color(1, 1, 1, 0)]
	var m := StandardMaterial3D.new()
	m.albedo_texture = puff
	m.albedo_color = Color(0.86, 0.62, 0.44)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2)
	q.material = m
	out.mesh = q
	return out


func _animate(dt: float, yaw_rate: float) -> void:
	_hop_v -= (_hop * 120.0 + _hop_v * 7.0) * dt
	_hop = clampf(_hop + _hop_v * dt, -0.12, 0.3)
	var idle := sin(Time.get_ticks_msec() * 0.03) * 0.004 if running else 0.0
	_roll = lerpf(_roll, clampf(speed * yaw_rate * -0.011 * (1.0 + 0.3 * load), -0.07 - 0.008 * load, 0.07 + 0.008 * load), clampf(dt * 6.0, 0, 1))
	var push := -slowing if slowing > 0.0 else (2.2 if in_gas and running and speed < 20.0 else 0.0)
	_pitch = lerpf(_pitch, push * 0.006, clampf(dt * 5.0, 0, 1))
	_body.position.y = _hop + idle
	_body.rotation = Vector3(_pitch, 0, _roll)
	for i in _wheels.size():
		if i < 2:
			_wheels[i].rotation.y = -steer * 0.42
		if i < 2 or not hand:      # it locks the back wheels
			_wheels[i].get_child(0).rotation.x -= speed * dt / _radius


## Rolls along by itself, at a place somebody else works out.
func glide(new_s: float, new_d: float, v: float, dt: float) -> void:
	speed = v
	steer = 0.0
	slowing = 0.0
	side_force = 0.0
	shove(new_s, new_d)
	yaw = route.yaw_at(s)
	rotation = Vector3(atan(route.slope_at(s)), yaw, 0.0)
	_animate(dt, 0.0)


## Comes out on the back road after a turn.
func turn_into(r: Route, at: float) -> void:
	route = r
	s = at
	_last_s = at
	d = Route.LANE_INNER
	speed = minf(speed, 5.0)
	steer = 0.0
	yaw = route.yaw_at(s)
	position = route.point(s, d)
	rotation = Vector3(atan(route.slope_at(s)), yaw, 0.0)


## Pushes the matatu to a new place on the road after touching another vehicle.
func shove(new_s: float, new_d: float) -> void:
	s = clampf(new_s, 12.0, Route.LENGTH)
	d = clampf(new_d, MIN_D, MAX_D)
	position = route.point(s, d)
