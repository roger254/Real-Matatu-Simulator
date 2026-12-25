class_name RoadFeel
extends RefCounted
## How the other vehicles take speed bumps and potholes: they slow down in time, steer round a hole when
## there is room, and rock over whatever they cannot miss. Traffic calls these; `c` is one of its cars.

const LOOK := 60.0             # metres ahead a driver looks
const EASY := 2.3              # braking for a bump, m/s2
const BUMP_HALF := 0.9
const BUMP_HIGH := 0.085
const HOLE_DEEP := 0.07
const ASIDE := 0.95            # furthest a car moves over inside its lane
## Speed over a bump, m/s. Matatus are in a hurry; lorries and buses are not.
const OVER := {"lorry": 2.4, "bus": 2.6, "matatu": 5.4, "nganya": 5.8, "boda": 5.0, "suv": 5.2}


## The holes on this car's side. A back road has a second set for the oncoming lane.
static func _hole(h: Vector3, dir: int) -> Vector2:
	return Vector2(h.x, h.y) if dir > 0 else Vector2(h.x + 4.5, -h.y)


## Finds the next bump and the next hole in the way. The lists change during a trip, so it looks again every few steps.
static func _look(c: Dictionary) -> void:
	var back: float = c.length * 0.5 + BUMP_HALF
	c.bump = INF
	for b in Route.BUMPS:
		var far: float = (b - c.s) * c.dir
		if far > -back and far < c.bump and far < LOOK:
			c.bump = far
	c.hole = INF
	c.aside = 0.0
	var line: float = c.lane if not Route.on_back(c.s) else (-4.5 if c.kind == "boda" else Route.LANE_INNER) * c.dir
	for h in Route.POTHOLES:
		if c.dir < 0 and not Route.on_back(h.x):
			continue
		var at := _hole(h, c.dir)
		var far: float = (at.x - c.s) * c.dir
		if far < -back - h.z or far > 32.0 or far > c.hole:
			continue
		# Both wheel tracks have to clear it, or the hole has to pass between them.
		var track: float = c.width * 0.42
		var off := at.y - line
		var clear := h.z + 0.18
		var hits := absf(off) < clear if c.kind == "boda" else minf(absf(off - track), absf(off + track)) < clear
		if not hits:
			continue
		var best := INF
		var ways: Array = [off - clear, off + clear] if c.kind == "boda" else [off - track - clear, off + track + clear, off - track + clear, off + track - clear]
		for w: float in ways:
			var good := absf(w) < absf(best) and absf(w) <= ASIDE
			if good and c.kind != "boda":
				good = minf(absf(off - w - track), absf(off - w + track)) >= clear - 0.01
			if good:
				best = w
		c.hole = far
		c.aside = best if best < INF else 0.0
		c.missed = best < INF


## The most this car should do now, in m/s, to take the next bump or hole well.
static func pace(c: Dictionary, dt: float) -> float:
	c.look = c.get("look", 0.0) - dt
	if c.look <= 0.0:
		c.look = 0.25
		_look(c)
	else:
		c.bump -= c.v * dt
		c.hole -= c.v * dt
	var top := INF
	var nose: float = c.length * 0.5 + BUMP_HALF
	if c.bump < INF:
		var over: float = OVER.get(c.kind, 4.0)
		top = sqrt(over * over + 2.0 * EASY * maxf(0.0, c.bump - nose))
	if c.hole < INF:
		var slow := 9.0 if c.missed else 4.2
		top = minf(top, sqrt(slow * slow + 2.0 * EASY * maxf(0.0, c.hole - nose)))
	return top


## Metres to one side of the lane, to miss a hole.
static func aside(c: Dictionary) -> float:
	return c.get("aside", 0.0) if c.get("hole", INF) < 26.0 else 0.0


## Height of the road surface under a wheel.
static func _under(s: float, d: float, dir: int) -> float:
	for b in Route.BUMPS:
		if absf(s - b) < BUMP_HALF:
			var x := cos((s - b) / BUMP_HALF * PI * 0.5)
			return BUMP_HIGH * x * x
	for h in Route.POTHOLES:
		if dir < 0 and not Route.on_back(h.x):
			continue
		var at := _hole(h, dir)
		if absf(at.x - s) < h.z and absf(at.y - d) < h.z:
			return -HOLE_DEEP
	return 0.0


## Rocks the car after Traffic has placed it: over bumps, into holes, and a little when braking.
static func ride(c: Dictionary, dt: float) -> void:
	var node: Node3D = c.node
	var d: float = c.d + c.push
	var axle: float = c.length * (0.32 if c.kind == "boda" else 0.29)
	var goal := Vector3.ZERO               # height, pitch, roll
	if c.get("bump", INF) < 8.0 or c.get("hole", INF) < 8.0:
		var track: float = 0.0 if c.kind == "boda" else c.width * 0.42
		var front: float = c.s + axle * c.dir
		var rear: float = c.s - axle * c.dir
		var left: float = d - track * c.dir
		var right: float = d + track * c.dir
		var fl := _under(front, left, c.dir)
		var fr := _under(front, right, c.dir)
		var rl := _under(rear, left, c.dir)
		var rr := _under(rear, right, c.dir)
		goal = Vector3((fl + fr + rl + rr) * 0.25, (fl + fr - rl - rr) * 0.25 / axle, (fr + rr - fl - rl) * 0.25 / maxf(track, 0.4))
	goal.y += clampf((c.v - c.get("was", c.v)) / maxf(dt, 0.001), -6.0, 3.0) * 0.0035
	c.was = c.v
	var at: Vector3 = c.get("rock", Vector3.ZERO)
	var move: Vector3 = c.get("rock_v", Vector3.ZERO)
	move += ((goal - at) * 420.0 - move * 13.0) * dt
	at += move * dt
	at.x = maxf(at.x, goal.x - 0.02)
	c.rock = at
	c.rock_v = move
	node.position.y += at.x
	node.rotation.x += at.y
	node.rotation.z += at.z
	# Turn a little into the swerve.
	var side: float = (d - c.get("was_d", d)) / maxf(c.v * dt, 0.02)
	c.was_d = d
	c.turn = lerpf(c.get("turn", 0.0), clampf(side, -0.12, 0.12) * c.dir, clampf(dt * 6.0, 0.0, 1.0))
	node.rotation.y -= c.turn
