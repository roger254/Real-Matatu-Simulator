extends Node3D
## Ties the game together: menu, trip, camera, light and saved money.
## Test driver: godot -- --autodrive [--shots=DIR] drives a whole trip by itself.

const SAVE := "user://save.json"

enum { MENU, DRIVING, PAUSED, RESULT }

var state := MENU
var save := {"money": 0, "trips": 0, "best_comfort": 0}
var route: Route
var world: WorldBuilder
var player: Player
var traffic: Traffic
var trip: Trip
var hud: Hud
var sfx: Sfx
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var cam_mode := 0
var _cam_yaw := 0.0
var _auto: AutoDriver
var _slow_time := 0.0
var _detail := 2


func _ready() -> void:
	_load()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = PanoramaSkyMaterial.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 95.0
	sun.shadow_opacity = 0.92
	add_child(sun)
	if OS.has_feature("mobile") or OS.has_feature("web"):
		get_viewport().mesh_lod_threshold = 3.0
	cam = Camera3D.new()
	cam.far = 420.0
	add_child(cam)
	player = Player.new()
	add_child(player)
	traffic = Traffic.new()
	add_child(traffic)
	sfx = Sfx.new()
	add_child(sfx)
	hud = Hud.new()
	add_child(hud)
	hud.start_pressed.connect(_on_start)
	hud.horn_pressed.connect(_horn)
	hud.camera_pressed.connect(func() -> void: cam_mode = (cam_mode + 1) % 3)
	hud.pause_pressed.connect(_pause)
	player.bumped.connect(func(power: float, why: String) -> void:
		sfx.play("crash" if why.contains("kerb") else "door")
		trip.jolt(power, why))
	traffic.crashed.connect(func(power: float) -> void:
		sfx.play("crash")
		trip.jolt(power * 1.6, "Ouch! Keep your distance"))
	_new_trip()
	var args := OS.get_cmdline_user_args()
	if "--autodrive" in args:
		_auto = AutoDriver.new()
		_auto.main = self
		add_child(_auto)
	else:
		_menu()


func _menu() -> void:
	state = MENU
	var story := "Your friend Otis has found you a job. Drive the owner's matatu from %s to %s, stop at the stages, and bring home the target of KSh %d. Whatever is left is yours." % [route.stage_name(0), route.stage_name(4), Trip.TARGET]
	var how := "Arrows steer, green drives, red brakes. Stop inside the yellow-lined bay on the left at each stage."
	if not OS.has_feature("mobile") and not DisplayServer.is_touchscreen_available():
		how = "Drive with the arrow keys. H is the horn, C changes the camera. Stop inside the yellow-lined bay on the left at each stage."
	var lines: Array = [story, how]
	if save.trips > 0:
		lines = ["Karibu tena! The matatu is waiting at the stage.", ["Your savings", "KSh %d" % save.money], ["Trips driven", str(save.trips)], how]
	hud.panel("REAL MATATU SIMULATOR" if save.trips > 0 else "First day on the job", lines, "Start driving")


func _new_trip() -> void:
	route = Route.new(int(save.trips) % 2 == 1)
	if world:
		world.queue_free()
	world = WorldBuilder.new()
	add_child(world)
	world.build(route)
	if trip:
		trip.queue_free()
	trip = Trip.new()
	add_child(trip)
	trip.setup(route)
	trip.message.connect(hud.say)
	trip.sound.connect(sfx.play)
	trip.finished.connect(_on_finished)
	player.setup(route, route.stage_name(4))
	traffic.setup(route, player.s)
	traffic.signs = world.signs
	_cam_yaw = player.yaw
	_light(route.reversed_trip)
	_camera(1.0)


## Trips out of town run in daylight, trips back in the golden evening.
func _light(evening: bool) -> void:
	var sky: PanoramaSkyMaterial = env.sky.sky_material
	sky.panorama = Mats.tex("sky_eve" if evening else "sky_day")
	# The light comes from where the sun stands in the sky picture.
	var around := TAU * (0.6 if evening else 0.592)
	var up := deg_to_rad(13.0 if evening else 50.0)
	var to_sun := Vector3(sin(around) * cos(up), sin(up), -cos(around) * cos(up))
	sun.look_at_from_position(Vector3.ZERO, -to_sun)
	sun.light_color = Color("ffc48a") if evening else Color("fff1dd")
	sun.light_energy = 1.05
	env.ambient_light_energy = 0.95
	env.fog_light_color = Color("c9a184") if evening else Color("b9c6d1")


func _on_start() -> void:
	if state == RESULT:
		_new_trip()
	player.locked = false
	state = DRIVING
	hud.show_game(true)


func _pause() -> void:
	if state == DRIVING:
		state = PAUSED
		sfx.engine(false)
		hud.panel("Paused", ["Steer with the arrows on the left. The green button drives, the red one brakes, and holding red when stopped reverses.",
			"Pull into the marked bay on the left at each stage to load passengers."], "Carry on")


func _horn() -> void:
	sfx.play("horn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud:
			_pause()


func _on_finished(r: Dictionary) -> void:
	state = RESULT
	player.locked = true
	sfx.engine(false)
	sfx.play("win")
	save.money += r.keep
	save.trips += 1
	save.best_comfort = maxi(save.best_comfort, int(r.comfort))
	_store()
	var lines: Array = [["Passengers carried", str(r.carried)], ["Fares collected", "KSh %d" % r.fares], ["Owner's target", "- KSh %d" % r.target], ["Tips", "+ KSh %d" % r.tips]]
	if r.fines > 0:
		lines.append(["Fines", "- KSh %d" % r.fines])
	lines.append_array([["Comfort", "%d%%" % r.comfort], ["You keep", "KSh %d" % r.keep, true], ["Your savings", "KSh %d" % save.money]])
	if r.keep == 0:
		lines.append("The target was not met. Fill more seats and drive gently for tips.")
	hud.panel("Umefika! You made it", lines, "Drive back")


func _physics_process(dt: float) -> void:
	if state == DRIVING:
		if _auto:
			_auto.drive()
		else:
			hud.read_controls()
			player.in_steer = hud.steer
			player.in_gas = hud.gas
			player.in_brake = hud.brake
		player.step(dt)
		traffic.step(dt, player)
		trip.step(dt, player)
		if state == DRIVING:
			sfx.engine(true, absf(player.speed), player.in_gas)
			hud.refresh(dt, trip, player)
	_camera(dt)


## Weaker phones get a slightly softer picture, then no moving shadows, instead of a jerky drive.
func _process(dt: float) -> void:
	if state != DRIVING or _auto or _detail == 0:
		return
	_slow_time = maxf(0.0, _slow_time + (dt if dt > 1.0 / 38.0 else -dt * 2.0))
	if _slow_time > 3.0:
		_slow_time = 0.0
		_detail -= 1
		get_viewport().scaling_3d_scale = 0.75 if _detail == 1 else 0.6
		sun.shadow_enabled = _detail > 0


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo():
		match e.keycode:
			KEY_H: _horn()
			KEY_C: cam_mode = (cam_mode + 1) % 3
			KEY_ESCAPE: _pause()


func _camera(dt: float) -> void:
	_cam_yaw = lerp_angle(_cam_yaw, player.yaw, clampf(dt * 4.5, 0.0, 1.0))
	var f := Route.forward(_cam_yaw)
	var fast := clampf(player.speed / Player.TOP_SPEED, 0.0, 1.0)
	cam.fov = 62.0 + 10.0 * fast
	match cam_mode:
		0:
			cam.position = player.position - f * (7.6 + fast * 1.4) + Vector3(0, 3.7, 0)
			cam.look_at(player.position + f * 7.0 + Vector3(0, 1.0, 0))
		1:
			cam.position = player.position - f * 15.0 + Vector3(0, 9.0, 0)
			cam.look_at(player.position + f * 9.0)
		2:
			f = Route.forward(player.yaw)
			cam.position = player.position + f * 2.5 + Vector3(0, 1.55, 0)
			cam.look_at(cam.position + f * 10.0 + Vector3(0, -0.6, 0))


func _load() -> void:
	if FileAccess.file_exists(SAVE):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if data is Dictionary:
			for key: String in save:
				if data.get(key) is float:
					save[key] = maxi(0, int(data[key]))


func _store() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))
