class_name FanRun
extends TripExtra
## Children by the road who wave for a hoot, and drivers who make way for a matatu they like.

const SPOTS := 7
const FAR := 45.0            # they wave from here
const HEARD := 32.0          # and hear the horn from here
const REST := 6.0            # drivers move aside once in this many seconds

var career: Career
var traffic: Traffic
var late := false            # children are in bed on night shifts
var hoots := 0               # fans won by hooting
var greeted := 0
var _uid := -1
var _groups: Array[Dictionary] = []
var _rest := 0.0
var _clock := 0.0


func setup(t: Trip) -> void:
	super(t)
	_uid = career.active_car().get("uid", -1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.trips, t.route.id])
	var last := t.last_stage if t.last_stage < Route.STAGE_S.size() else Route.STAGE_S.size() - 1
	var a: float = Route.STAGE_S[0] + 80.0
	var step: float = (Route.STAGE_S[last] - 60.0 - a) / SPOTS
	for i in (0 if late else SPOTS):
		for tries in 6:
			var s := a + step * (i + rng.randf_range(0.1, 0.9))
			if Route.near_stage(s, 25.0) or RoadSigns.near_crossing(s) or Route.on_back(s) or t.hailers.any(func(h: Dictionary) -> bool: return absf(h.get("s", -99.0) - s) < 20.0):
				continue
			_group(s, rng)
			break


func _group(s: float, rng: RandomNumberGenerator) -> void:
	var g := {"s": s, "kids": [], "sign": null, "done": false, "hop": 0.0}
	for j in rng.randi_range(2, 3):
		var kid := Vehicles.person(rng)
		kid.remove_from_group("people")       # they stay where they are
		kid.scale = Vector3.ONE * rng.randf_range(0.62, 0.74)
		kid.position = trip.route.point(s + j * 0.8 - 0.8, -12.75 - 0.2 * (j % 2), StreetSet.ground(trip.route, s))
		kid.rotation.y = trip.route.yaw_at(s) - PI / 2.0
		Vehicles.act(kid, "idle")
		add_child(kid)
		g.kids.append(kid)
	var l := Label3D.new()
	l.text = "Piga honi!"
	l.font_size = 64
	l.pixel_size = 0.011
	l.outline_size = 16
	l.modulate = CareerUi.YELLOW
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = g.kids[0].position + Vector3(0, 1.9, 0)
	l.visible = false
	add_child(l)
	g.sign = l
	_groups.append(g)


func step(dt: float, p: Player) -> void:
	super(dt, p)
	_rest = maxf(0.0, _rest - dt)
	_clock += dt
	for g in _groups:
		var ahead: float = g.s - p.s
		var near := ahead > -4.0 and ahead < FAR
		if near != g.sign.visible and not g.done:
			g.sign.visible = near
			for k: MeshInstance3D in g.kids:
				Vehicles.act(k, "hail" if near else "idle")
		if g.hop > 0.0:
			g.hop = maxf(0.0, g.hop - dt)
			for i in g.kids.size():
				var k: MeshInstance3D = g.kids[i]
				k.position.y = StreetSet.ground(trip.route, g.s) + (absf(sin(_clock * 8.0 + i)) * 0.28 if g.hop > 0.0 else 0.0)
			if g.hop == 0.0:
				for k: MeshInstance3D in g.kids:
					Vehicles.act(k, "idle")


## The horn. Says whether anyone cared.
func hoot(musical: bool) -> bool:
	if player == null:
		return false
	var cared := false
	for g in _groups:
		var ahead: float = g.s - player.s
		if g.done or ahead < -6.0 or ahead > HEARD:
			continue
		g.done = true
		g.hop = 2.6
		g.sign.visible = false
		var won: int = g.kids.size() * (2 if musical else 1)
		hoots += won
		greeted += 1
		trip.message.emit("The children cheer! + %d fans" % won, true)
		trip.sound.emit("coin")
		cared = true
	if traffic and _rest == 0.0 and career.fans.makes_way(_uid):
		for c in traffic.cars:
			var gap: float = c.s - player.s
			if c.dir != 1 or c.kind == "boda" or c.has("jam") or gap < 4.0 or gap > 38.0 or absf(c.d - player.d) > 1.8 or Route.on_back(c.s):
				continue
			var other := Route.LANE_INNER if c.lane == Route.LANE_OUTER else Route.LANE_OUTER
			if traffic._free_spot(c.s, other, c):
				c.lane = other
				_rest = REST
				trip.message.emit("They know this matatu. They let you pass.", true)
				cared = true
				break
	return cared


func result() -> Dictionary:
	return {"hoots": hoots}
