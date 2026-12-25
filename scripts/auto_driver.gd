class_name AutoDriver
extends Node
## Plays whole trips without a person, to test the rules. In the normal game it only drives during conductor shifts.
## --style=rude speeds, brakes late and skips one stage.

var main: Node
var rude := false
var hurry := false           # the conductor asked Otis to step on it
const HURRY := 14.0           # km/h over the limit then
var npc := false             # drives for the conductor job in the normal game, without the test logging
var log_every := 0.0
var trips := 0
var want_trips := 2
var crashes := 0
var shots := ""
var _shot_at: Array[float] = [2.0, 9.0, 24.0, 45.0, 80.0, 120.0, 165.0]


func _ready() -> void:
	if npc:
		return
	for a in OS.get_cmdline_user_args():
		if a == "--style=rude":
			rude = true
		if a == "--detour":
			main.take_turns = true
		if a == "--rain":
			Weather.force = 1
		if a == "--police":
			PoliceStop.always = 1
		if a.begins_with("--route="):
			main.career.any_route = true
			main.career.route = a.get_slice("=", 1)
			main._new_trip()
		if a == "--night":
			main.night_shift = true
			main._new_trip()
		if a.begins_with("--trips="):
			want_trips = int(a.get_slice("=", 1))
		if a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
			RenderingServer.render_loop_enabled = false
	main.traffic.crashed.connect(func(p: float) -> void:
		crashes += 1
		print("hit %.1f at s=%d d=%.1f after %d s" % [p, main.player.s, main.player.d, main.trip.time]))
	main._on_start()


func _clear(lane: float, p: Player) -> bool:
	for c in main.traffic.cars:
		if c.dir == 1 and (absf(c.d - p.d) > 0.9 or absf(c.lane - p.d) > 0.9) and signf(c.d - p.d) == signf(lane - p.d) and (absf(c.lane - lane) < 3.4 or absf(c.d - p.d) < absf(lane - p.d) + 1.9):
			var ahead: float = c.s - p.s
			if ahead < (c.length + p.length) * 0.5 + 2.0 + maxf(0.0, p.speed - c.v) * 1.5 and ahead > -(c.length + p.length) * 0.5 - 2.0 - maxf(0.0, c.v - p.speed) * 2.5:
				return false
	return true


func drive() -> void:
	var p: Player = main.player
	var t: Trip = main.trip
	var goal := t.next_stage
	if rude and goal == 2:
		goal = 3
	var stop_s := Route.STAGE_S[mini(goal, t.last_stage)]
	var busy := false
	if t.at_stage >= 0 and p.kmh() < 1.5:
		var drop := t.aboard.any(func(a: Dictionary) -> bool: return a.dest <= t.at_stage)
		busy = t.at_stage >= t.last_stage or drop or (not t.waiting[t.at_stage].is_empty() and t.aboard.size() < t.seats + mini(t.let_stand, Trip.STANDING)) or t.next_stage <= t.at_stage
	var dist := stop_s - p.s
	var lane := Route.LANE_OUTER
	for c in main.traffic.cars:
		if c.dir == 1 and c.d < -4.0 and c.s > p.s - 6.0 and c.s - p.s < 32.0 and c.v < p.speed + 3.0 and dist > 170.0:
			lane = Route.LANE_INNER
	if dist < 62.0:
		lane = Route.BAY_D
	if Route.on_back(p.s):
		lane = Route.LANE_INNER
	var wait := false
	var held := false
	# Shows where it wants to go, so that others can make a place.
	p.signals.put(0 if absf(lane - p.d) < 1.2 or busy or rude or Route.on_back(p.s) else int(signf(lane - p.d)), p)
	if not rude and absf(lane - p.d) > 0.5 and not _clear(lane, p) and (dist > 30.0 or p.d < -8.8):
		# Never cut in: stay put until there is a gap.
		held = true
		wait = p.d < -8.8 and p.kmh() < 8.0
		lane = Route.BAY_D
		if p.d > -8.8:
			lane = Route.LANE_INNER if p.d > -4.5 else Route.LANE_OUTER
	var top := 26.5 if rude else 17.0
	if not rude:
		top = minf(25.0 if hurry else 17.0, (Route.limit_at(p.s) + (HURRY if hurry else -2.0)) / 3.6)
		var stop: float = main.world.signs.stop_in(p.s + p.length * 0.5, 1, p.speed)
		if stop < INF:
			top = minf(top, sqrt(4.8 * maxf(0.0, stop - 1.0)))
		for b in Route.BUMPS:
			if b > p.s and b - p.s < 45.0:
				top = 7.5
	if Route.on_back(p.s):
		top = minf(top, 10.5)
	top = minf(top, sqrt(maxf(0.0, 2.0 * (6.5 if rude else 2.4) * (dist - 1.0))))
	if p.d > -8.3 and dist < 30.0:
		top = maxf(top, 3.0)      # a stopped car cannot steer into the bay
	for c in main.traffic.cars:
		# Whoever is in front, also in the lane it is moving to.
		if c.dir == 1 and (absf(c.d - p.d) < 1.9 or not rude and absf(lane - p.d) > 0.5 and absf(c.d - lane) < 1.6):
			var gap: float = c.s - p.s - (c.length + p.length) * 0.5
			if gap > 0.0 and gap < (12.0 if rude else 40.0):
				top = minf(top, maxf(0.0, c.v + (gap - 6.0) * 0.5))
	if held and dist < 90.0 and p.d > -8.8:
		top = minf(top, 5.0)      # let them go by, or the bay is behind before there is a gap
	if busy or wait:
		top = 0.0
	var aim := clampf((lane - p.d) * 0.09, -0.3, 0.3) - wrapf(main.route.yaw_at(p.s) - p.yaw, -PI, PI)
	p.in_steer = clampf(aim * 4.0, -1.0, 1.0)
	p.in_brake = p.speed > top + 0.6 or (top == 0.0 and p.speed > 0.05)
	p.in_gas = not p.in_brake and p.speed < top
	if npc:
		return
	log_every -= main.get_physics_process_delta_time()
	if log_every <= 0.0:
		log_every = 20.0
		print("t=%d s=%d d=%.1f kmh=%d aboard=%d fares=%d comfort=%d next=%d" % [t.time, p.s, p.d, p.kmh(), t.aboard.size(), t.fares, t.comfort, t.next_stage])
	if t.time > 900.0:
		print("FAIL: trip took too long, " + str(main.traffic.cars.filter(func(c: Dictionary) -> bool: return absf(c.s - p.s) < 30.0).map(func(c: Dictionary) -> String: return "%s %.0f %.1f v%.1f %s" % [c.kind, c.s - p.s, c.d, c.v, c.has("jam")])))
		get_tree().quit(1)


## Drawing is off between pictures, so a picture run is fast without a graphics card.
func _snap(id: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, id], 0.9)


func _process(_dt: float) -> void:
	if npc:
		return
	if shots != "" and main.state == 1 and not _shot_at.is_empty() and main.trip.time >= _shot_at[0]:
		main.cam_mode = 1 if _shot_at.size() == 4 else (2 if _shot_at.size() == 2 else 0)
		main._camera(0.0)
		main.cam.force_update_transform()
		main.player.force_update_transform()
		_snap("trip%d_%03d" % [trips + 1, _shot_at.pop_front()])
		main.cam_mode = 0
	if main.state == 3:
		var t: Trip = main.trip
		print("DONE trip %d: carried=%d fares=%d tips=%d fines=%d comfort=%d time=%d crashes=%d savings=%d on_time=%d/%d" % [trips + 1, t.carried, t.fares, t.tips, t.fines(), t.comfort, t.time, crashes, main.career.money, t.stages_on_time, t.last_stage])
		if shots != "":
			_snap("result%d" % (trips + 1))
			_shot_at = [2.0, 60.0, 100.0, 140.0]
		trips += 1
		crashes = 0
		if trips >= want_trips:
			get_tree().quit(0)
		else:
			main._on_start()
