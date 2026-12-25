class_name GivingWay
extends RefCounted
## How the other drivers answer an indicator. Whoever has the time and the room to slow down gently lets the player in.
## Whoever is beside the player, or too near and too fast, drives on, and the player has to wait or be hit.
## They also change lanes themselves when somebody slow is in front, and indicate before they do.
## Traffic calls these; `c` is one of its cars.

enum { OFF, CLEAR, GIVEN, WAIT }

const NOTICE := 0.5          # seconds before anybody reacts to an indicator
const FAR := 48.0            # metres behind the player that drivers care about
const REACH := 4.8           # metres to the side: the next lane, not the one after it
const GENTLE := 3.0          # the most they brake to be kind, m/s2
const ROOM := 3.0            # metres they leave behind the player
const CRAWL := 3.0           # m/s: in a queue they simply stay where they are
const PATIENCE := 7.0        # seconds they wait once there is a place to move into
const LONGEST := 25.0
const SAW := 0.4             # seconds until a driver brakes for somebody who cuts in, when the indicator was on
const SURPRISED := 0.9       # and when it was not
const CUT_IN := 4.0          # seconds after moving over in which being hit from behind is the player's own doing

const SLOWED := 2.5          # m/s below what they like, before they want to pass
const BORED := 2.0           # seconds of that
const SHOWS := 1.4           # seconds they indicate before they move
const REST := 14.0           # seconds between two lane changes

var way := OFF               # what the player sees: nobody near, let in, or wait
var giver := {}              # the car that lets the player in
var _held := 0.0             # how long it has had a place in front of it
var _whole := 0.0
var _open := false           # there is a place in front of the giver
var _done: Array[Dictionary] = []   # those who have waited long enough


## Once for every step, before the cars move.
func look(dt: float, p: Player, cars: Array[Dictionary]) -> void:
	var side := p.signals.side
	if side == 0 or p.signals.time < NOTICE or Route.on_back(p.s):
		way = OFF
		giver = {}
		if side == 0:
			_done.clear()
		return
	if not giver.is_empty() and not (_beside(giver, p, side) and room_behind(p, giver) < FAR and (_can(giver, p) or room_behind(p, giver) > 0.0) and _patient(dt, p, cars)):
		if _beside(giver, p, side):
			_done.append(giver)
		giver = {}
	var best := FAR
	var next := {}
	way = CLEAR
	for c in cars:
		if c.dir != 1 or not c.node.visible or not _beside(c, p, side):
			continue
		var room := room_behind(p, c)
		# One further ahead matters too, when the player is catching up with him.
		var ahead: float = c.s - p.s - (c.length + p.length) * 0.5
		if room > FAR or ahead > 1.0 + maxf(p.speed - c.v, 0.0) * 1.5 or is_same(c, giver):
			continue
		var can := _can(c, p) and not _gave_up(c)
		if can and room < best:
			best = room
			next = c
		# Someone who will not stop is only in the way when he is beside the player or coming up quickly.
		if not can and (room < 1.0 or room < ROOM + (c.v - maxf(p.speed, 0.0)) * 3.0):
			way = WAIT
	if giver.is_empty() and not next.is_empty():
		giver = next
		_held = 0.0
		_whole = 0.0
		_open = false
	if way == CLEAR and not giver.is_empty():
		# In a queue the place in front of him still has to open.
		way = GIVEN if room_behind(p, giver) > (-2.5 if _open else 0.0) else WAIT


## Metres between the player's back and this car's front.
static func room_behind(p: Player, c: Dictionary) -> float:
	return p.s - c.s - (p.length + c.length) * 0.5


## In the lane the player wants, and not already in the player's own.
static func _beside(c: Dictionary, p: Player, side: int) -> bool:
	var off: float = (c.d - p.d) * side
	return off > (c.width + p.width) * 0.5 - 0.3 and off < REACH


func _gave_up(c: Dictionary) -> bool:
	return _done.any(func(o: Dictionary) -> bool: return is_same(o, c))


## Whether this driver can still make a place without braking hard.
static func _can(c: Dictionary, p: Player) -> bool:
	if c.has("own"):
		return true
	var closing: float = c.v - maxf(p.speed, 0.0)
	if c.v < CRAWL and p.speed < CRAWL + 1.0:
		return c.s < p.s - 2.0
	var room := room_behind(p, c)
	if closing <= 0.3:
		return room > 0.5
	room -= ROOM + closing * 0.5
	return room > 0.0 and closing * closing <= 2.0 * GENTLE * room


func _patient(dt: float, p: Player, cars: Array[Dictionary]) -> bool:
	_whole += dt
	_open = true
	for o in cars:
		if o.dir == 1 and absf(o.d - giver.d) < 1.6 and o.s > giver.s and o.s - giver.s < (o.length + giver.length) * 0.5 + p.length + 2.0:
			_open = false
	if _open and giver.v < p.speed + 1.5:
		_held += dt
	return _held < PATIENCE and _whole < LONGEST


## The most this car should do now, m/s, to let the player in.
func pace(c: Dictionary, p: Player) -> float:
	if giver.is_empty() or not is_same(c, giver):
		return INF
	var u := maxf(p.speed, 0.0)
	var room := room_behind(p, c) - ROOM
	if room > 0.0:
		return u + sqrt(2.0 * (GENTLE - 0.4) * room)
	return maxf(0.0, u + room * 0.7) if u < CRAWL else maxf(u - 3.0, u + room * 0.7)


## Whether a driver has noticed that the player is in front. Somebody who cuts in is only seen after a moment.
func sees(c: Dictionary, p: Player, dt: float) -> bool:
	c.saw = c.get("saw", 0.0) + dt
	return c.saw > (SAW if p.signals.side != 0 else SURPRISED) or is_same(c, giver) or c.has("own") or c.v < CRAWL


static func cut_in(c: Dictionary) -> bool:
	return c.get("saw", 99.0) < CUT_IN and not c.has("own")


# ---- Their own lane changes

## Wants to pass somebody slow: indicates, waits for a place, and only then moves over.
func pass_by(c: Dictionary, dt: float, gap: float, lead: float, p: Player, traffic: Traffic) -> void:
	if c.kind == "boda" or c.has("jam") or c.has("own") or c.has("spare") or Route.on_back(c.s) or Route.on_back(c.s + 120.0 * c.dir) or is_same(c, giver):
		c.erase("to")
		c.bored = 0.0
		return
	c.rest = maxf(0.0, c.get("rest", REST * 0.3) - dt)
	if c.has("to"):
		c.shown += dt
		if c.shown > SHOWS and traffic.place_free(c, c.to, p):
			c.lane = c.to
			c.erase("to")
			c.rest = REST
		elif c.shown > SHOWS * 5.0:
			c.erase("to")
			c.rest = REST * 0.6
		return
	var stuck: bool = gap < 24.0 and lead > 2.0 and lead < c.want - SLOWED and c.v < c.want - SLOWED
	c.bored = c.get("bored", 0.0) + dt if stuck else 0.0
	if c.bored > BORED and c.rest == 0.0 and absf(c.d - c.lane) < 1.1:
		c.to = Route.LANE_INNER * c.dir if absf(c.lane) > 4.5 else Route.LANE_OUTER * c.dir
		c.shown = 0.0
		c.bored = 0.0


## Which side a car's indicator shows, seen by its own driver: -1 left, 1 right, 0 none.
static func shown(c: Dictionary) -> int:
	if Route.on_back(c.s):
		return 0
	var goal: float = c.get("to", c.lane)
	return int(signf(goal - c.d)) * c.dir if absf(goal - c.d) > 1.3 else 0
