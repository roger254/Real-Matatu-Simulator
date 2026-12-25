class_name Convoy
extends RefCounted
## An invitation to bring two or three matatus to a wedding or a final. The player leads and the crews follow:
## race ahead or jump a light and the line breaks. Career saves the invitation; main starts and steps the drive.

const EVERY := 3             # days between invitations
const MOST := 3              # vehicles behind the player
const TOGETHER := 32.0       # metres allowed between one vehicle and the next
const START_GAP := 9.0
const CRUISE := 13.5         # what the crews drive when the road is free, m/s
const CATCH_UP := 17.5
const BASE := 700
const EACH := 650            # for every vehicle that follows
const KNOCK := 100
# id -> [title, message, colours of the flags, words at the start, words at the end]
const EVENTS := {
	"wedding": ["A wedding convoy", "My daughter is getting married! Bring your matatus, line them up, and let the whole road see us coming.", ["f6f1ea", "e58fb1"], "Hazards on, music up. Keep the line together!", "The bride is laughing and the aunties are dancing"],
	"final": ["To the football final", "The whole estate is going to the final. One matatu is not enough, and nobody wants to arrive alone.", ["1c6b35", "f2b81f"], "Flags out! Nobody gets left behind.", "They can hear you coming from inside the stadium"],
}

var next_day := 0
var led := 0                 # convoys led so far
var best := 0                # the best share of the way spent together, in percent

# The drive itself, not saved.
var on := false
var road := Route.FIRST
var followers: Array[Dictionary] = []   # traffic's own entries
var time := 0.0
var close := 0.0
var _apart := false


func kind() -> String:
	return EVENTS.keys()[led % EVENTS.size()]


## Crews who can come along.
static func crews(c: Career) -> Array[Dictionary]:
	return FleetBoard.working(c).filter(func(car: Dictionary) -> bool: return not c.broken(car))


func invited(c: Career) -> bool:
	return c.can_drive() and not c.active_car().is_empty() and c.can_work(c.active_car()) and crews(c).size() >= 2 and c.standing.days >= next_day


static func full_pay(cars: int) -> int:
	return BASE + EACH * cars


## Puts the crews on the road behind the player. looks(car) is the set-up a car wears.
func begin(c: Career, traffic: Traffic, p: Player, count: int, looks: Callable) -> void:
	followers.clear()
	time = 0.0
	close = 0.0
	_apart = false
	_flags(p)
	for car: Dictionary in crews(c).slice(0, clampi(count, 1, MOST)):
		var body := Player.new()
		traffic.add_child(body)
		body.use_car(car.id)
		body.setup(p.route, "")
		CarLook.new().dress(body, car, looks.call(car))
		_flags(body)
		var last: Dictionary = followers[-1] if not followers.is_empty() else {}
		var at: float = (p.s - p.length * 0.5 if last.is_empty() else last.s - last.length * 0.5) - START_GAP - body.length * 0.5
		var f := traffic.add_own(body, body.length, body.width, maxf(at, 4.0))
		followers.append(f)
	on = true


## Two small flags on the roof corners.
func _flags(body: Player) -> void:
	if body.has_node("flags"):
		return
	var k := Kit.new()
	var cloth := Mats.plain("convoy_flag", 0.9)
	var steel := Mats.plain("steel", 0.42, 0.75)
	var shell: MeshInstance3D = body._body.get_child(0)
	var high := shell.get_aabb().end.y
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (body.width * 0.5 - 0.12), high - 0.25, body.length * 0.32)
		k.cyl(steel, foot, foot + Vector3(0, 1.0, 0), 0.015, 0.015, 5, Color("c8ccd0"))
		var col := Color(EVENTS[kind()][2][0 if side < 0.0 else 1])
		k.box(cloth, foot + Vector3(0, 0.82, 0.27), Vector3(0.02, 0.34, 0.52), Basis(Vector3.UP, side * 0.22), 0.5, col, false)
	var out := k.node()
	out.name = "flags"
	body.add_child(out)


func gap_after(i: int, p: Player) -> float:
	var f := followers[i]
	return (p.s - p.length * 0.5 if i == 0 else followers[i - 1].s - followers[i - 1].length * 0.5) - f.s - f.length * 0.5


func together(p: Player) -> bool:
	for i in followers.size():
		if gap_after(i, p) > TOGETHER:
			return false
	return true


## Every moment of the drive. Returns something to shout when the line breaks or closes, or nothing.
func step(dt: float, p: Player, traffic: Traffic) -> String:
	for i in followers.size():
		var f := followers[i]
		var gap := gap_after(i, p)
		f.want = clampf((gap - 5.0) * 0.8 + (maxf(p.speed, 0.0) if i == 0 else float(followers[i - 1].v)), 0.0, CATCH_UP if gap > 14.0 else CRUISE)
		# They change lanes with the one in front, once there is a place for them.
		var ahead: float = p.d if i == 0 else followers[i - 1].d
		var lane := Route.LANE_INNER if absf(ahead - Route.LANE_INNER) < absf(ahead - Route.LANE_OUTER) else Route.LANE_OUTER
		if not Route.on_back(f.s) and lane != f.lane and traffic.lane_clear(f, lane):
			f.lane = lane
		f.node.speed = f.v
		f.node._animate(dt, 0.0)
	if p.s < Route.STAGE_S[0] + 40.0:
		return ""
	time += dt
	var now := together(p)
	close += dt if now else 0.0
	if now == not _apart:
		return ""
	_apart = not now
	return "The line is broken. Slow down and wait for them" if _apart else "Together again!"


func share() -> float:
	return 1.0 if time <= 0.0 else close / time


func line(p: Player) -> String:
	return "Convoy %d%% together%s" % [int(share() * 100.0), "" if together(p) else ", wait for them"]


## Pays for the drive. Returns {title, share, pay, fuel, fines, net}.
func finish(c: Career, r: Dictionary) -> Dictionary:
	on = false
	var fuel := c.trip_fuel(c.active_car())
	for car: Dictionary in crews(c).slice(0, followers.size()):
		fuel += int(c.fuel_cost(car) * float(Route.ALL[road].fuel))
	var pay := maxi(0, int(full_pay(followers.size()) * (0.3 + 0.7 * share()) / 10.0) * 10 - KNOCK * int(r.knocks))
	var out := {"title": EVENTS[kind()][4], "share": int(share() * 100.0), "pay": pay, "fuel": fuel, "fines": int(r.fines), "net": pay - fuel - int(r.fines)}
	led += 1
	best = maxi(best, out.share)
	next_day = c.standing.days + EVERY
	c.money = maxi(0, c.money + int(out.net))
	c.active_car().wear = minf(100.0, c.active_car().wear + 2.0 + r.knocks * 2.0)
	if not r.offences.is_empty():
		c._add_points(r.offences)
	c._done()
	return out


func save() -> Dictionary:
	return {"next_day": next_day, "led": led, "best": best}


func restore(data: Variant) -> void:
	next_day = Story.number(data, "next_day", 0)
	led = Story.number(data, "led", 0)
	best = Story.number(data, "best", 0, 0, 100)
