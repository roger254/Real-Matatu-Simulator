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


func _ready() -> void:
	_load()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_opacity = 0.75
	add_child(sun)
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
	hud.panel("MATATU" if save.trips > 0 else "First day on the job", lines, "Start driving")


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
	_cam_yaw = player.yaw
	_light(route.reversed_trip)
	_camera(1.0)


## Trips out of town run in daylight, trips back in the golden evening.
func _light(evening: bool) -> void:
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sun.rotation_degrees = Vector3(-24, 118, 0) if evening else Vector3(-52, 140, 0)
	sun.light_color = Color("ffb876") if evening else Color("fff3dc")
	sun.light_energy = 1.0 if evening else 0.95
	env.ambient_light_color = Color("a58fb0") if evening else Color("b9cbe0")
	env.ambient_light_energy = 0.7 if evening else 0.55
	sky.sky_top_color = Color("5c5c97") if evening else Color("3f8fd6")
	sky.sky_horizon_color = Color("ffb37a") if evening else Color("cfe6f3")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("6d7a52")
	env.fog_light_color = sky.sky_horizon_color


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
