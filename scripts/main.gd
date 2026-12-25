extends Node3D
## Ties the game together: menu, trip, camera, light and saved money.
## Test driver: godot -- --autodrive [--shots=DIR] drives a whole trip by itself.

enum { MENU, DRIVING, PAUSED, RESULT, CONDUCTING, TURNING, LOADING }

const SHIFT_END := 2         # the conductor's shift ends at this stage
const TESTER := "res://scripts/tester/tester.gd"   # left out of public builds, so never name its classes here

var state := MENU
var career: Career
var career_ui: CareerUi
var conductor: ConductorGame
var rules: Violations
var hidden: HiddenCars
var parts: PartHunt
var otis: AutoDriver
var route: Route
var world: WorldBuilder
var player: Player
var traffic: Traffic
var trip: Trip
var jams: Jams
var weather: Weather
var night: Night
var night_shift := false      # the next trip is a night shift
var town: TownRadio
var garage: WorkshopUi
var look := CarLook.new()
var hud: Hud
var mini: MiniMap
var area: AreaMap
var places: Places
var police: PoliceStop
var scare: CloseCall
var sfx: Sfx
var radio: Radio
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var cam_mode := 0
var _cam_yaw := 0.0
var _auto: AutoDriver
var _paused_from := MENU
var quality := Quality.new()
var take_turns := false       # the test driver takes every back road
var _crews := 0              # vehicles following in a convoy, 0 on other drives
var roam: Roam                # set while driving freely
var next_page := "lobby"      # the page the menu opens on after this drive
var _choice := -1
var _turning := false
var _shift_next := false      # as the conductor, while you may not drive
var _again := false           # the result screen offers one more trip
var opening: Opening          # set during the first minute of a new career
var help_ui: HelpUi
var controls_ui: ControlsUi
var coach: Coach
var menu: GameMenu            # behind the pause button
var _away := false            # the phone was put away while the road changed
var music_ui: MusicUi
var shop: ShopUi
var _day_over := false       # the trip just driven ended a working day
var menu_music: MenuMusic
var replay: Replay
var replay_ui: ReplayUi
var tester: CanvasLayer       # the tester menu, null in the public version
var _came_back := false       # the phone was put away since the crews last reported
var loading: Loading          # what covers the screen while a road is built. Tests play without one.
var is_started := false
var _gently := false
var _way := GivingWay.OFF     # what the other drivers did about the indicator a moment ago
var _drawn := 0
var _saved_stage := 0         # the trip was last written down on reaching this one


signal started                # the first screen is there


func _ready() -> void:
	Board.begin()
	if loading:
		_gently = true
		await _part(0.0, "Waking the crew")
	var args := OS.get_cmdline_user_args()
	career = Career.new("user://autodrive.json" if "--autodrive" in args else Career.slot)
	if "--autodrive" in args:
		career.licensed = true
		career.stage = "driver"
	else:
		career.load_save()
		career.story.arrive(career, career.catch_up(int(Time.get_unix_time_from_system())))
	Help.load_all()
	if loading:
		await Warm.load_for(career, _part, 0.0, 0.7)
	Controls.load_all()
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
	cam = Camera3D.new()
	cam.far = 420.0
	add_child(cam)
	player = Player.new()
	add_child(player)
	traffic = Traffic.new()
	add_child(traffic)
	jams = Jams.new()
	add_child(jams)
	traffic.jams = jams
	sfx = Sfx.new()
	add_child(sfx)
	Board.tap = sfx.play.bind("tick")
	radio = Radio.new()
	add_child(radio)
	hud = Hud.new()
	add_child(hud)
	radio.station = career.station
	radio.message.connect(hud.say)
	hud.radio_pressed.connect(func() -> void:
		radio.next()
		career.station = radio.station)
	hud.counted.connect(func() -> void: sfx.play("tick"))
	hud.start_pressed.connect(_panel_pressed)
	hud.squeeze_pressed.connect(func() -> void: trip.squeeze(player))
	hud.turn_pressed.connect(func() -> void: _turning = not _turning)
	hud.choice_pressed.connect(func(i: int) -> void: _choice = i)
	hud.round_pressed.connect(_turn_round)
	hud.home_pressed.connect(_second_pressed)
	hud.horn_pressed.connect(_horn)
	hud.engine_pressed.connect(_engine)
	hud.camera_pressed.connect(func() -> void: cam_mode = (cam_mode + 1) % 4)
	hud.pause_pressed.connect(_pause)
	hud.signal_pressed.connect(_indicate)
	player.bumped.connect(func(power: float, why: String) -> void:
		sfx.play("crash" if why.contains("kerb") else "door")
		sfx.buzz(90 if why.contains("othole") else 60, power / 6.0)
		trip.jolt(power, why))
	player.hand_pulled.connect(func(kmh: float) -> void:
		if kmh > 15.0:
			sfx.play("skid")
			sfx.buzz(120, 0.8)
		else:
			sfx.play("ratchet")
		trip.hand_braked(kmh))
	traffic.crashed.connect(func(power: float) -> void:
		sfx.play("crash")
		sfx.buzz(200, 1.0)
		if police.state == PoliceStop.PULLING:
			return
		var why := "Ouch! Keep your distance"
		if traffic.cut_in:
			why = "Too close to stop! Wait for a gap" if player.signals.side != 0 else "Indicate before you move over"
		trip.jolt(power * 1.6, why)
		scare.hit(power))
	weather = Weather.new()
	add_child(weather)
	night = Night.new()
	add_child(night)
	hidden = HiddenCars.new()
	add_child(hidden)
	hidden.car_found.connect(func(id: String) -> void:
		sfx.play("win")
		hud.say(career.car_found(id), true))
	parts = PartHunt.new()
	add_child(parts)
	parts.picked.connect(func(uid: int, part: String) -> void:
		sfx.play("win")
		hud.say(career.part_found(uid, part), true))
	career_ui = CareerUi.new()
	add_child(career_ui)
	career_ui.setup(career)
	career_ui.work_pressed.connect(_wanted)
	career_ui.lobby = Lobby.new()
	career_ui.add_child(career_ui.lobby)
	career_ui.lobby.setup(self)
	conductor = ConductorGame.new()
	add_child(conductor)
	conductor.setup()
	conductor.sound.connect(sfx.play)
	otis = AutoDriver.new()
	otis.npc = true
	otis.main = self
	conductor.otis = otis
	add_child(otis)
	await _part(0.74, "Unfolding the map")
	MapData.roads()              # before the first trip: it borrows the numbers in Route
	mini = MiniMap.new()
	mini.tapped.connect(func() -> void: _open_map())
	mini.taken = func(p: Vector2) -> bool: return hud._pad_at(p) != ""
	hud._game.add_child(mini)
	area = AreaMap.new()
	add_child(area)
	area.setup(career, career_ui)
	area.closed.connect(_map_closed)
	garage = WorkshopUi.new()
	add_child(garage)
	garage.setup(self)
	police = PoliceStop.new()
	add_child(police)
	police.setup(self)
	scare = CloseCall.new()
	add_child(scare)
	scare.setup(self)
	places = Places.new()
	add_child(places)
	places.setup(self)
	area.places = places
	menu = GameMenu.new()
	add_child(menu)
	menu.setup(self)
	conductor.menu_pressed.connect(_pause)
	mini.guide = places.guide
	help_ui = HelpUi.new()
	add_child(help_ui)
	help_ui.setup(self)
	help_ui.changed.connect(_helped)
	controls_ui = ControlsUi.new()
	add_child(controls_ui)
	controls_ui.setup(self)
	menu_music = MenuMusic.new()
	add_child(menu_music)
	menu_music.setup(self)
	music_ui = MusicUi.new()
	add_child(music_ui)
	music_ui.setup(self)
	shop = ShopUi.new()
	add_child(shop)
	shop.setup(self)
	career_ui.shop = shop
	replay = Replay.new()
	replay.main = self
	add_child(replay)
	replay_ui = ReplayUi.new()
	add_child(replay_ui)
	replay_ui.setup(self)
	Reminder.back()
	hud.helped()
	career.changed.connect(_dress)
	career.empire.cities.moved.connect(_new_city)
	weather.setup(self)
	night.setup(self)
	quality.watch = not "--autodrive" in args
	add_child(quality)
	quality.setup(self)
	town = TownRadio.new()
	add_child(town)
	town.setup(self)
	coach = Coach.new()
	add_child(coach)
	coach.setup(self)
	await _part(0.78, "Building the street")
	var first := Opening.due(career) and not "--autodrive" in args
	if first:
		_ready_dream()
	await _new_trip()
	_gently = false
	if "--autodrive" in args:
		_auto = AutoDriver.new()
		_auto.main = self
		add_child(_auto)
		return
	if ResourceLoader.exists(TESTER):
		tester = load(TESTER).new()
		add_child(tester)
		tester.setup(self)
	if first:
		_start_dream()
	else:
		_menu()
	is_started = true
	started.emit()


## The crews worked on while the phone was away. They report when the menu is there to say so.
func _catch_up() -> void:
	if _came_back:
		_came_back = false
		career.story.arrive(career, career.catch_up(int(Time.get_unix_time_from_system())))


func _menu() -> void:
	_catch_up()
	places.menu()
	state = MENU
	hud.show_game(false)
	hud._panel.visible = false
	menu.close()
	career_ui.open(next_page)
	next_page = "lobby"


## Loading goes on in small steps, so the screen can show how far it is. Without a loading screen nothing waits.
func _part(done: float, words := "") -> void:
	if not _gently or loading == null:
		return
	loading.show_part(done, words)
	if Time.get_ticks_msec() - _drawn > 60:
		await get_tree().process_frame
		_drawn = Time.get_ticks_msec()


func _new_trip(conducting := false) -> void:
	var road := Route.FIRST if conducting else career.route_now()
	route = Route.new(roam.back, roam.road, roam.side) if roam else Route.new(career.way_back(road), road)
	var convoy := career.empire.convoy
	convoy.on = false
	if _crews > 0:
		route = Route.new(false, convoy.road)
	if opening:
		route = Opening.road()
	if conducting:
		# The shift is short, so the police stand between its stages.
		Route.POLICE_S = lerpf(Route.STAGE_S[SHIFT_END - 1], Route.STAGE_S[SHIFT_END], 0.7)
	_saved_stage = 0
	_turning = false
	await _build_world()
	if trip:
		trip.queue_free()
	if rules:
		rules.queue_free()
	rules = Violations.new()
	add_child(rules)
	rules.setup(route, world.signs)
	rules.message.connect(hud.say)
	rules.sound.connect(sfx.play)
	rules.lanes.gentle = coach.calm() if coach else false
	rules.lanes.cars = traffic.cars
	rules.lanes.excused = _excused
	trip = Trip.new()
	add_child(trip)
	trip.rules = null if conducting or opening else rules
	trip.free_drive = opening != null
	var car := {} if conducting else career.active_car()
	if conducting:
		trip.last_stage = SHIFT_END
	elif not car.is_empty():
		var info := career.info(car)
		trip.target = 0
		trip.seats = int(info.seats)
		trip.more_waiting = career.level(car, "sound")
		trip.comfort_factor = career.comfort_factor(car)
		trip.free_drive = roam != null or _crews > 0 or not career.is_psv(car)
		if roam:
			trip.last_stage = 99
	if not conducting and not trip.free_drive:
		career.standing.fill(trip)
		career.story.fill(trip)
		career.empire.prepare(career, trip)
		if not coach.calm():
			trip.riders = Riders.new()
			trip.riders.hud = hud
			trip.riders.anyone = career.standing.anyone
			trip.extras = _trip_extras()
	var working := not conducting and not trip.free_drive
	trip.hustle = Hustle.new(career.hustle, Hustle.unit_for(career)) if working and career.hustle != "" else null
	if trip.hustle:
		trip.hustle.prepare(trip)
	trip.setup(route)
	trip.message.connect(hud.say)
	trip.sound.connect(func(id: String) -> void:
		sfx.play(id)
		if id == "slap":
			sfx.buzz(35, 0.5))
	trip.finished.connect(_on_finished)
	player.use_car(Opening.CAR if opening else (CarData.FIRST if car.is_empty() else car.id), career.mods(car))
	player.setup(route, route.stage_name(4))
	if trip.hustle:
		trip.hustle.start(trip, player)
	if opening:
		opening.start(trip, player)
	if roam and roam.at > 0.0:
		player.turn_into(route, roam.at)
		player.d = Route.LANE_INNER if Route.on_back(player.s) else Route.LANE_OUTER
		player.position = route.point(player.s, player.d)
		rules.reroute(route, world.signs, roam.at)
	_dress()
	jams.route = route
	jams.plan(conducting or night_shift or _crews > 0 or career.trips < 2, route.reversed_trip)
	_fill_road()
	_cam_yaw = player.yaw
	_light(is_evening())
	hud.show_roam(roam != null)
	places.begin(conducting or opening != null)
	weather.begin(places.tests.running >= 0)
	night.begin(night_shift)
	town.begin()
	police.begin(opening == null and _crews == 0 and places.tests.running < 0)
	scare.begin()
	quality.begin()
	_camera(1.0)


## Passenger features for a paid trip.
func _trip_extras() -> Array[TripExtra]:
	var fill := FillOrGo.new()
	fill.traffic = traffic
	var ask := Requests.new()
	ask.radio = radio
	ask.raining = Weather.rolls_rain(career.trips, career.shifts)
	var fares := FareRun.new()
	fares.board = career.fares
	var rush := FareBoard.rush(career.trips) and not night_shift
	fares.value = FareBoard.worth(rush, ask.raining)
	trip.more_waiting += (FareBoard.RUSH_CROWD if rush else 0) + (1 if career.fares.factor() < 1.0 else 0)
	var out: Array[TripExtra] = [fill, ask, fares]
	var car := career.active_car()
	if not car.is_empty():
		trip.more_waiting += career.fans.waiting(car.uid) + career.nganya.crowd(car.uid)
		var crowd := FanRun.new()
		crowd.career = career
		crowd.traffic = traffic
		crowd.late = night_shift
		out.append(crowd)
		if career.nganya.party(car.uid):
			var party := LaunchParty.new()
			party.colour = CarLook.colour(car.paint, party.colour)
			out.append(party)
	if night_shift:
		var dark := NightRun.new()
		dark.tired = career.night.tired(career.standing.days, career.home)
		out.append(dark)
	for x in out:
		x.hud = hud
	return out


func _build_world() -> void:
	replay.clear()
	if world:
		world.queue_free()
	world = WorldBuilder.new()
	add_child(world)
	if _gently:
		var from: float = loading.part
		await world.build(route, func(k: float) -> void: await _part(lerpf(from, 0.97, k)))
	else:
		world.build(route)
	Decorations.add(world, route, Story.today())
	if career.empire.turf.leads(route.id):
		Turf.add_bays(world, route, career.cars[0].name if not career.cars.is_empty() and career.cars[0].name != "" else "Reserved")
	await _part(0.97, "Calling the passengers")
	world.add_child(Walkers.new(route, player))
	await _part(0.99)
	world.add_child(Herds.new(route))
	quality.dress()
	hud.new_road()


## Convoys start again behind the player, so the road can be filled anew at any time.
func _fill_road() -> void:
	traffic.setup(route, player.s)
	traffic.signs = world.signs
	jams.place(route, traffic)
	_hide_cars()
	if _crews > 0:
		career.empire.convoy.begin(career, traffic, player, _crews, garage.shown)


## Offers the back road between a stage and its turning, and takes it when asked.
func _junction() -> void:
	if _crews > 0 or places.tests.running >= 0 or coach.calm():
		return
	if roam and _ways_on():
		return
	var from := trip.next_stage - 1
	var back := route.back_road(from) if route.detour < 0 and from < Route.STAGE_S.size() - 1 else []
	if back.is_empty() or player.s > Route.turn_off(from) or player.s < Route.STAGE_S[from] - 12.0:
		_turning = false
		hud.offer("")
		return
	if take_turns:
		_turning = true
	if roam:
		hud.offer("You can turn off here.", "Turning into %s" % back[0] if _turning else "Take %s" % back[0], _turning)
	elif route.is_panya(from):
		hud.offer("%s is %s ahead. You know a short cut here." % [Route.ALL[route.id].road, jams.report(from)], "Turning into %s" % back[0] if _turning else "Take %s" % back[0], _turning)
	else:
		hud.offer("%s is %s ahead. %s is longer and rough%s." % [Route.ALL[route.id].road, jams.report(from), back[0], "" if jams.report(from) == "moving well" else ", but it may be quicker"],
			"Turning into %s" % back[0] if _turning else "Take %s" % back[0], _turning)
	if _turning and player.s > Route.turn_off(from) - 2.0:
		_take_back_road(from, back[0])


## Free roam: asks where to go at the end of the road, and goes there. True while it asks.
func _ways_on() -> bool:
	var end := Route.STAGE_S[-1]
	if player.s < end - Roam.WARN:
		_choice = -1
		return false
	var ways := Roam.ways(route)
	if _choice < 0:
		_choice = places.guide.pick(ways)
	hud.choose("You are reaching %s. Where to?" % route.stage_name(Route.STAGE_S.size() - 1), ways.map(func(w: Dictionary) -> String: return w.text), _choice)
	if _choice >= 0 and player.s > end + 20.0 or player.s > end + 60.0:
		roam.take(ways[maxi(_choice, 0)])
		_next_road("%s, to %s" % [Route.ALL[roam.road].road, Route.ALL[roam.road].names[0 if roam.back else -1]])
	return true


func _turn_round() -> void:
	if state != DRIVING or roam == null:
		return
	if player.kmh() > 25.0:
		hud.say("Slow down to turn round", false)
		return
	roam.turn_round(route, player.s)
	_next_road("Turning round")


func _next_road(label: String) -> void:
	state = TURNING
	sfx.engine(false)
	hud.offer("")
	roam.note(trip, weather.damage)
	await hud.fade(true, label)
	var speed := clampf(player.speed, 0.0, 8.0)
	_choice = -1
	_new_trip()
	player.locked = false
	player.speed = speed
	await get_tree().process_frame
	_turned()
	hud.fade(false)


## Ends a free roam and pays for it.
func _go_home() -> void:
	if roam == null:
		return
	if places.tests.running >= 0:
		places.tests._end(0)
		return
	state = RESULT
	player.locked = true
	roam.note(trip, weather.damage)
	var bill := career.finish_roam(roam)
	roam = null
	hud.panel("Home again", [["Distance", "%.1f km" % bill.km], ["Fuel", "- KSh " + Career.cash(bill.fuel)], ["Fines", "- KSh " + Career.cash(bill.fines)],
		["You spent", "KSh " + Career.cash(bill.fuel + bill.fines), true], ["Your savings", CareerUi.ksh(career.money)]], "Carry on")
	replay_ui.offer()


func _take_back_road(from: int, label: String) -> void:
	state = TURNING
	sfx.engine(false)
	hud.offer("")
	await hud.fade(true, label)
	route = Route.new(route.reversed_trip, route.id, from)
	_build_world()
	player.turn_into(route, Route.BACK[0] + 8.0)
	rules.reroute(route, world.signs, player.s)
	trip.reroute(route)
	_fill_road()
	places.begin(false, false)
	_cam_yaw = player.yaw
	_camera(1.0)
	await get_tree().process_frame
	_turned()
	hud.fade(false)


func is_evening() -> bool:
	if opening:
		return true
	return roam.is_evening() if roam else route.reversed_trip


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


## Paint and name of the player's own car.
func _dress() -> void:
	if player == null or player.get_child_count() == 0:
		return
	var car := career.active_car()
	if conductor.visible or car.is_empty() or car.id != player.car_id:
		return
	look.dress(player, car, garage.shown(car))


## Hidden cars only show up when their model is in the game.
func _hide_cars() -> void:
	var skip: Array = career.found + career.held
	for id in CarData.hidden_ids():
		if not ResourceLoader.exists("res://assets/models/%s.glb" % CarData.CARS[id].model) or not (ResourceLoader.exists("res://assets/tex/%s.jpg" % CarData.CARS[id].paint) or ResourceLoader.exists("res://assets/tex/%s.png" % CarData.CARS[id].paint)):
			skip.append(id)
	hidden.setup(route, career.trips, skip)
	parts.setup(route, career.restoring.on_road(career, route.id, route.reversed_trip), hidden.placed.values())


## The lower button of the panel: home after a trip, and out of a drive that is paused.
func _second_pressed() -> void:
	if state == RESULT:
		_panel_pressed(true)
	elif opening:
		menu.close()
		_wake_up()
	elif roam:
		menu.close()
		_go_home()
	else:
		# The trip was written down when the game paused.
		stop_drive()


func _ready_dream() -> void:
	career.opened = true
	career.store()
	opening = Opening.new()


func _start_dream() -> void:
	_on_start()
	player.speed = Opening.START_SPEED


func _wake_up() -> void:
	state = TURNING
	player.locked = true
	sfx.engine(false)
	hud.show_game(false)
	hud._panel.visible = false
	sfx.play("tick")
	await hud.fade(true, "Wake up! It was only a dream.")
	opening = null
	_new_trip()
	await get_tree().create_timer(1.6).timeout
	_menu()
	hud.fade(false)


func _helped() -> void:
	hud.helped()
	conductor.helped()
	world.signs.recolour()
	if career_ui.visible:
		career_ui._draw_page()


## Writes the trip down, so it can be carried on with after a call or a closed app.
func _save_trip() -> void:
	if _auto == null and state != CONDUCTING:
		TripSave.put(self)


func _panel_pressed(home := false) -> void:
	if state == RESULT:
		night_shift = false
		career.hustle = ""
		var again := _again and not home
		_new_trip()
		_menu()
		if _day_over and not (again and _shift_next):
			shop.day_break(career.standing.days)
		_day_over = false
		if again and _shift_next:
			_on_work("conduct")
		elif again:
			career_ui.open_offers()
	elif state == PAUSED:
		menu.close()
		state = _paused_from
		hud.show_game(state == DRIVING)
		conductor.visible = state == CONDUCTING and not police.busy()
	else:
		_on_start()


## Work picked on the menu. Another trip would end the one that waits, so the player is asked first.
func _wanted(kind: String) -> void:
	var saved := TripSave.peek(career) if kind in ["drive", "night"] else {}
	if not TripSave.keeps(career, saved):
		start_work(kind)
		return
	var fine := TripSave.fines(saved)
	menu.ask("Your trip to %s is still waiting" % saved.to, "Starting another one ends it. Nobody pays for it%s." % (", and the fines of %s stay" % CareerUi.ksh(fine) if fine > 0 else ""),
		"End that trip", start_work.bind(kind), "Keep it", func() -> void:
			menu.close()
			career_ui.open("lobby"))


## Ends whatever is being driven and stands at the menu. A trip is kept, see TripSave.
func stop_drive() -> void:
	menu.close()
	if opening:
		opening = null
	elif conductor.trip == trip and _paused_from == CONDUCTING:
		conductor.stop()
	elif roam:
		_go_home()
		_panel_pressed(true)
		return
	_crews = 0
	night_shift = false
	career.hustle = ""
	_new_trip()
	_menu()


## The way to work from the menu, behind a loading screen that names the road.
func start_work(kind: String) -> void:
	if loading == null:
		_on_work(kind)
		return
	if state == LOADING:
		return
	state = LOADING
	var tree := get_tree()
	loading.open(career, kind)
	tree.paused = true                          # nothing may look at a road that is half there
	get_viewport().disable_3d = true
	_gently = true
	_drawn = 0
	await _part(0.02, "")
	await Warm.load_for(career, _part, 0.02, 0.3, kind)
	await _on_work(kind)
	_gently = false
	get_viewport().disable_3d = false
	loading.show_part(1.0)
	# The first pictures of a new road take longest, so they are drawn behind the screen.
	for i in 2:
		await tree.process_frame
	tree.paused = false
	loading.close()


func _on_work(kind: String) -> void:
	career_ui.close()
	roam = Roam.new() if kind == "roam" else null
	places.guide.look()
	if roam and places.guide.way.has("legs"):
		var leg: Dictionary = places.guide.way.legs[0]      # start on the road the map shows
		roam.road = leg.road
		roam.back = leg.to < leg.from
	_crews = int(kind.trim_prefix("convoy")) if kind.begins_with("convoy") else 0
	night_shift = kind == "night"
	var saved := TripSave.peek(career) if kind == "resume" else {}
	if night_shift:
		career.hustle = ""
	elif saved.get("night", false):
		night_shift = true
	if kind == "resume":
		career.hustle = saved.get("hustle", "")
	elif kind in ["drive", "night"]:
		TripSave.give_up(career)
	# The garage may hold another car than the one standing at the stage.
	await _new_trip(kind == "conduct")
	if not saved.is_empty():
		TripSave.restore(self, saved)
		_saved_stage = trip.next_stage
	if kind == "conduct":
		state = CONDUCTING
		player.locked = false
		hud.show_game(false)
		hud._panel.visible = false
		conductor.start(trip, player)
	else:
		state = MENU
		_on_start()
		if _crews > 0:
			hud.say(Convoy.EVENTS[career.empire.convoy.kind()][3], true)


func _on_start() -> void:
	if state == RESULT:
		_new_trip()
	player.locked = false
	state = DRIVING
	hud.show_game(true)


## The new road is there. If the phone was put away meanwhile, the game waits for its player.
func _turned() -> void:
	if state == TURNING:
		state = DRIVING
		if _away:
			_pause()
	_away = false


func _pause() -> void:
	if state == TURNING:
		_save_trip()
		_away = opening == null
		return
	if state == DRIVING or state == CONDUCTING:
		_save_trip()
		_paused_from = state
		state = PAUSED
		conductor.visible = false
		sfx.engine(false)
		hud.show_game(false)
		hud._panel.visible = false
		menu.open()


## Opens the area map, on one of its pages if you name it. Also from the pause menu of a drive.
func _open_map(tab := "") -> void:
	if opening or places.tests.running >= 0:
		return
	if tab != "":
		area.tab = tab
	if state == DRIVING or state == PAUSED and _paused_from == DRIVING:
		_paused_from = DRIVING
		state = PAUSED
		sfx.engine(false)
		hud.show_game(false)
		hud._panel.visible = false
		area.open(route, player, jams)
	elif state == MENU:
		area.open()


func _map_closed() -> void:
	if state == PAUSED:
		_panel_pressed()


func _horn() -> void:
	var car := career.active_car() if state != CONDUCTING else {}
	var tune: String = career.workshop.fit(car).horn if not car.is_empty() else "stock"
	Horns.play(sfx, tune)
	for x in trip.extras:
		if x is FanRun and state == DRIVING:
			x.hoot(tune != "stock")


## The engine button. An engine that is off burns nothing, but it only goes off once the car stands.
func _engine() -> void:
	if state != DRIVING or police.busy() or places.fuel.pump.busy():
		return
	if player.running:
		if player.kmh() > 3.0:
			hud.say("Stop first, then switch the engine off", false)
			return
		player.running = false
		sfx.play("engine_off")
	elif places.fuel.counts() and places.fuel.share() <= 0.0:
		hud.say("The tank is empty", false)
	else:
		player.running = true
		sfx.play("starter")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			# Android may close the game any time after this.
			if hud and state in [DRIVING, CONDUCTING, TURNING]:
				_pause()
			elif hud and state == PAUSED and _paused_from == DRIVING:
				_save_trip()
			quality.driving(false)
			if hud:
				Reminder.leave(career)
		NOTIFICATION_APPLICATION_RESUMED:
			Reminder.back()
			_came_back = true
			if hud and state == MENU:
				_catch_up()
				if career_ui.visible:
					career_ui._draw_page()
		NOTIFICATION_OS_MEMORY_WARNING:
			WorldBuilder.forget()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if hud:
				_back()


## The back button of the phone closes whatever is open, and leaves the game only from the menu.
func _back() -> void:
	if tester and tester.is_open():
		tester.close()
	elif shop.is_open():
		shop.close()
	elif replay_ui.is_open():
		replay_ui.close()
	elif controls_ui.is_open():
		controls_ui.close()
	elif help_ui.is_open():
		help_ui.close()
	elif area.is_open():
		area.close()
	elif state in [DRIVING, CONDUCTING]:
		_pause()
	elif state == PAUSED:
		# Without the panel something else is on top, such as a repair, and that has to be finished.
		if menu.is_open():
			_panel_pressed()
	elif state == RESULT:
		_panel_pressed(true)
	elif state == MENU and menu.is_open():
		menu.close()
	elif state == MENU and garage.visible:
		garage.close()
	elif state == LOADING:
		pass
	elif state == MENU and not career_ui.in_lobby():
		career_ui.open("lobby")
	elif state == MENU:
		quality.driving(false)
		get_tree().quit()


func _on_finished(r: Dictionary) -> void:
	if state == CONDUCTING:
		_end_shift()
		return
	state = RESULT
	player.locked = true
	sfx.engine(false)
	sfx.play("win")
	if trip.riders:
		r.merge(trip.riders.result())
	for x in trip.extras:
		r.merge(x.result())
	r["damage"] = weather.damage
	r["boosted"] = trip.boosted
	if _crews > 0:
		_convoy_over(r)
		return
	places.finish(r)
	TripSave.drop(career)
	var days := career.standing.days
	var done := career.finish_trip(r)
	_day_over = career.standing.days > days
	var lines: Array = [["Passengers carried", str(r.carried)], ["Safety and comfort", "%d%%" % r.comfort]]
	for b: Array in done.bill:
		if b[1] != 0 or b[0] == "Fares collected":
			lines.append([b[0], ("- " if b[1] < 0 else "") + "KSh " + Career.cash(absi(b[1]))])
	lines.append(["You keep" if done.net >= 0 else "You lose", "KSh " + Career.cash(absi(done.net)), true])
	lines.append(career.standing.line(done.standing))
	if done.standing.xp > 0:
		lines.append(career.standing.xp_line(done.standing))
	if done.standing.note != "":
		lines.append(done.standing.note)
	lines.append_array(career.story.summary())
	if career.fans.said != null:
		lines.append(career.fans.said)
	if not done.comment.is_empty():
		lines.append(Comments.line(done.comment))
	if not done.lost.is_empty():
		lines.append(done.lost.line)
		if done.lost.money > 0:
			lines.append(["With thanks", "+ " + CareerUi.ksh(done.lost.money)])
	lines.append(["Your savings", CareerUi.ksh(career.money)])
	if career.suspended > 0:
		lines.append("Your licence is suspended. See your record.")
	elif r.target > 0 and r.fares < r.target:
		lines.append("The target was not met. Fill more seats and drive gently for tips.")
	_result("Umefika! You made it", lines)
	shop.offer(done.net, r.fines)


## Another city means other roads, another map and an empty garage, so the whole game is set up afresh.
func _new_city() -> void:
	state = TURNING
	await hud.fade(true, "Karibu %s" % Route.CITIES[career.city][0])
	if get_tree().current_scene == self:
		get_tree().reload_current_scene()


## Leading the crews to a wedding or a final has its own pay, and leaves the working day as it was.
func _convoy_over(r: Dictionary) -> void:
	var done := career.empire.convoy.finish(career, r)
	_crews = 0
	_again = false
	hud.panel(done.title, [["Time spent together", "%d%%" % done.share], ["Paid by the hosts", "KSh " + Career.cash(done.pay)], ["Fuel for everyone", "- KSh " + Career.cash(done.fuel)],
		["Fines", "- KSh " + Career.cash(done.fines)], ["You keep" if done.net >= 0 else "You lose", "KSh " + Career.cash(absi(done.net)), true], ["Your savings", CareerUi.ksh(career.money)]], "Carry on")
	replay_ui.offer()


## The bill, the nearest reward, and one more trip a tap away.
func _result(title: String, lines: Array) -> void:
	var goal := Goals.nearest(career)
	if not goal.is_empty():
		lines.append(goal)
	_shift_next = not career.can_drive()
	_again = not goal.get("now", false) and (_shift_next or not career.broken(career.active_car()))
	if _again:
		hud.panel(title, lines, "One more shift" if _shift_next else "One more trip", "Home")
	else:
		hud.panel(title, lines, "Carry on")
	replay_ui.offer()


## The time of day follows the way along the road.
func _music(riders: int) -> void:
	var part := (player.s - Route.STAGE_S[0]) / (Route.STAGE_S[-1] - Route.STAGE_S[0])
	radio.step(lerpf(22.0, 23.9, clampf(part, 0.0, 1.0)) if night_shift else Radio.clock(part, is_evening()), riders)
	trip.music_fits = radio.fits() and not trip.free_drive
	radio.auto = state == CONDUCTING
	hud.show_radio(radio.label(), radio.fits())


func _physics_process(dt: float) -> void:
	radio.on_air(state in [DRIVING, CONDUCTING, TURNING])
	if coach.holding():
		return
	if state == CONDUCTING:
		_conduct(dt)
	if state == DRIVING:
		if _auto:
			_auto.drive()
		else:
			hud.read_controls()
			player.in_steer = hud.steer * (1.0 if hud.tilting else Help.turn())     # tilting has its own strength
			player.in_gas = hud.gas
			player.in_brake = hud.brake
			player.in_hand = hud.hand
			Help.assist(player, traffic, world.signs)
		if police.step(dt):
			traffic.step(dt, player)
			_camera(dt)
			return
		if places.fuel.pump.step(dt):
			trip.time += dt
			traffic.step(dt, player)
			_camera(dt)
			return
		var close := scare.step(dt)
		player.load = trip.overload()
		player.step(dt)
		_rules_of_the_road()
		jams.step(player)
		traffic.step(dt, player)
		hidden.step(dt, player)
		parts.step(dt, player)
		_music(trip.aboard.size())
		if not close:
			trip.step(dt, player)
		if state == DRIVING:
			if opening == null and _auto == null:
				replay.step(dt)
			sfx.engine(player.running, absf(player.speed), player.in_gas)
			_boost(dt)
			hud.refresh(dt, trip, player)
			hud.show_engine(player.running)
			hud.show_fuel(places.fuel.share() if places.fuel.counts() else -1.0, places.fuel.low())
			_way_in()
			if roam:
				roam.step(dt, player)
				hud.refresh_roam(roam, roam.fines + trip.fines())
			mini.show_drive(route, player, traffic, jams, trip)
			if opening:
				opening.refresh(hud)
				if opening.step(dt, hud, player):
					_wake_up()
			else:
				if places.playing and _auto == null:
					places.step(dt)
				if _crews > 0:
					var shout := career.empire.convoy.step(dt, player, traffic)
					if shout != "":
						hud.say(shout, not shout.begins_with("The line"))
					hud.refresh_convoy(career.empire.convoy.line(player), career.empire.convoy.together(player), Convoy.full_pay(_crews))
				_junction()
				town.step(dt)
			if trip.next_stage != _saved_stage and trip.at_stage >= 0:
				_saved_stage = trip.next_stage
				_save_trip()
	_camera(dt)
	if state != MENU and not replay.playing:
		traffic.clear_view(dt, cam.position, player)


## Reasons to leave the lane that are nobody's fault, or that the game itself gives.
func _excused() -> bool:
	if police.state not in [PoliceStop.OFF, PoliceStop.WATCHING] or places.card.is_visible_in_tree() or places.tests.running >= 0:
		return true
	var beside: Array = hidden.placed.values() + parts.placed.map(func(x: Dictionary) -> float: return x.s)
	return beside.any(func(s: float) -> bool: return absf(s - player.s) < 60.0)


func _indicate(side: int) -> void:
	if state == DRIVING:
		player.signals.press(side, player)


## The click of the indicator, and what the others do about it.
func _way_in() -> void:
	var on := player.signals
	if on.changed:
		sfx.play("blink")
	var way := traffic.manners.way
	hud.show_signals(on.side, on.lit(), way)
	if way == _way or on.side == 0:
		_way = way
		return
	if way == GivingWay.GIVEN:
		hud.say("They are letting you in", true)
	_way = way


## Double XP runs only while a paid trip or a shift is on the road.
func _boost(dt: float) -> void:
	var b := career.story.boost
	var on := b.on() and (state == CONDUCTING or not trip.free_drive)
	if on:
		trip.boosted = true
		if b.step(dt):
			if state == CONDUCTING:
				conductor._tell("Double XP has run out. This shift still counts double", true)
			else:
				hud.say("Double XP has run out. This trip still counts double", true)
	var clock := b.clock() if on else ""
	hud.show_boost(clock)
	conductor.double = clock


func _rules_of_the_road() -> void:
	trip.traffic_ahead = false
	for c in traffic.cars:
		if c.dir == 1 and absf(c.d - player.d) < 2.0 and c.s > player.s and c.s - player.s < 16.0:
			trip.traffic_ahead = true


func _conduct(dt: float) -> void:
	otis.drive()
	if police.step(dt):
		traffic.step(dt, player)
		return
	player.load = trip.overload()
	player.step(dt)
	_rules_of_the_road()
	traffic.step(dt, player)
	_music(0)
	if not conductor.holding():
		trip.step(dt, player)
	if state == CONDUCTING:
		sfx.engine(true, absf(player.speed), player.in_gas)
		conductor.patient = coach.patient()
		_boost(dt)
		conductor.step(dt)


func _end_shift() -> void:
	state = RESULT
	player.locked = true
	sfx.engine(false)
	sfx.play("win")
	var good := conductor.accuracy()
	var hard := conductor.hard_pay()
	var pay := career.finish_shift(good, conductor.bonus + conductor.pocket + hard - conductor.fines, conductor.right, conductor.fines > 0, trip.boosted)
	var lines: Array = [["Passengers served", "%d of %d right" % [conductor.right, conductor.asked]], ["Shift pay", "KSh %d" % Career.CONDUCTOR_PAY]]
	if conductor.bonus > 0:
		lines.append(["Calling passengers", "+ KSh %d" % conductor.bonus])
	if conductor.pocket > 0:
		lines.append(["From those who stood, and for hurrying", "+ KSh %d" % conductor.pocket])
	if conductor.fines > 0:
		lines.append(["Police fines", "- KSh %d" % conductor.fines])
	lines.append(["Accurate change", "+ KSh %d" % (pay - Career.CONDUCTOR_PAY - conductor.bonus - conductor.pocket - hard + conductor.fines)])
	if hard > 0:
		lines.append(["Every sum worked out yourself", "+ KSh %d" % hard])
	lines.append(["You earned", "KSh %d" % pay, true])
	lines.append(career.standing.line(career.last_shift))
	lines.append(career.standing.xp_line(career.last_shift))
	if career.last_shift.note != "":
		lines.append(career.last_shift.note)
	lines.append_array(career.story.summary())
	lines.append(["Your savings", CareerUi.ksh(career.money)])
	conductor.stop()
	_result("Shift done", lines)
	shop.offer(pay)


## Keys and controller buttons that do something once. Steering and the pedals are read in Hud.read_controls.
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion) or e.is_echo():
		return
	if not (e.is_pressed() or e is InputEventJoypadMotion):
		return
	match Controls.action_of(e):
		"horn": _horn()
		"engine":
			if state == DRIVING:
				_engine()
		"camera": cam_mode = (cam_mode + 1) % 4
		"map": area.close() if area.is_open() else _open_map()
		"radio":
			if state == DRIVING:
				hud.radio_pressed.emit()
		"more":
			if state == DRIVING and hud._pads["round"].visible:
				hud.round_pressed.emit()
			elif state == DRIVING and hud._pads["more"].visible:
				hud.squeeze_pressed.emit()
		"signal_l": _indicate(-1)
		"signal_r": _indicate(1)
		"pause":
			if state == PAUSED:
				_back()
			else:
				_pause()


func _camera(dt: float) -> void:
	_cam_yaw = lerp_angle(_cam_yaw, player.yaw, clampf(dt * 4.5, 0.0, 1.0))
	cam.h_offset = 0.0
	if replay.playing:
		look.inside(player, false)
		return
	if police.film(cam) or scare.film(cam) or places.fuel.pump.film(cam):
		return
	if conductor.inside():
		conductor.cabin.place(cam, player._body)
		return
	var rise := route.slope_at(player.s)
	if garage.visible:
		garage.place(cam, player)
		return
	var sitting := look.inside(player, cam_mode == 3 and not career_ui.visible)
	hud.sit(sitting and cam_mode == 3)
	if career_ui.in_lobby():
		cam.h_offset = 0.0
		career_ui.lobby.place(cam, player)
		return
	if career_ui.visible:
		# Your car stands to the right of the menu.
		cam.fov = 50.0
		var side := Route.right(player.yaw)
		cam.position = player.position + Route.forward(player.yaw) * 8.6 + side * 6.2 + Vector3(0, 1.9, 0)
		cam.look_at(player.position + Vector3(0, 1.0, 0))
		cam.h_offset = -4.1
		return
	var f := Route.forward(_cam_yaw)
	var fast := clampf(player.speed / Player.TOP_SPEED, 0.0, 1.0)
	cam.fov = 62.0 + 10.0 * fast
	if sitting and cam_mode == 3:
		player.get_node("cockpit").look_out(cam, rise)
		return
	match cam_mode:
		0:
			cam.position = player.position - f * (7.6 + fast * 1.4) + Vector3(0, 3.7 - rise * 6.0, 0)
			cam.look_at(player.position + f * 7.0 + Vector3(0, 1.0 + rise * 7.0, 0))
		1:
			cam.position = player.position - f * 15.0 + Vector3(0, 9.0, 0)
			cam.look_at(player.position + f * 9.0)
		_:
			f = Route.forward(player.yaw)
			cam.position = player.position + f * 2.5 + Vector3(0, 1.55, 0)
			cam.position.y += rise * 2.5
			cam.look_at(cam.position + f * 10.0 + Vector3(0, -0.6 + rise * 10.0, 0))
