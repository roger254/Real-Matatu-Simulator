extends SceneTree
## Driving on the lines and off the road: godot --headless --path . -s tests/lane_test.gd

const DT := 1.0 / 60.0

var bad := 0
var route: Route
var p: Player


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


## Everything said while driving at this place for some seconds.
func drive(l: LaneKeeping, d: float, seconds: float, s := 1300.0, hailers := []) -> Array:
	var out := []
	p.shove(s, d)
	for i in int(seconds / DT):
		p.signals.time += DT
		var said := l.step(DT, p, hailers)
		if not said.is_empty():
			out.append(said[0] if said[0] == "warn" else said[1])
	return out


func _initialize() -> void:
	route = Route.new(false)
	Route.POTHOLES.clear()
	p = Player.new()
	root.add_child(p)
	p.setup(route, "")
	p.speed = 12.0

	for lane: float in [Route.LANE_OUTER, Route.LANE_INNER]:
		for off: float in [-0.5, 0.0, 0.5]:
			ok(drive(LaneKeeping.new(), lane + off, 30.0).is_empty(), "the lane at %.1f is fine" % (lane + off))
	ok(drive(LaneKeeping.new(), -4.5, 2.5).is_empty(), "so is changing lanes")
	var where := {"off": -10.0, "white": LaneKeeping.WHITE, "yellow": -1.6, "dashes": LaneKeeping.DASHES}
	for what: String in where:
		var l := LaneKeeping.new()
		p.shove(1300.0, where[what])
		ok(LaneKeeping.under(p) == what, "%s is seen" % what)
		ok(drive(l, where[what], LaneKeeping.KINDS[what][0] + 1.0) == ["warn"], "it brings a warning first")
		ok(drive(l, Route.LANE_OUTER, 5.0).is_empty(), "whoever moves back is not fined")
		ok(drive(l, where[what], LaneKeeping.KINDS[what][0] + 0.5) == [LaneKeeping.KINDS[what][2]], "doing it again is")
		ok(drive(l, Route.LANE_OUTER, 60.0).is_empty() and drive(l, where[what], LaneKeeping.KINDS[what][0] + 1.0) == ["warn"], "much later it starts with a warning again")
		ok(drive(l, where[what], LaneKeeping.CHANCE + 1.0) == [LaneKeeping.KINDS[what][2]], "and staying there after it is fined, once")

	# What excuses it.
	var l := LaneKeeping.new()
	p.signals.put(-1, p)
	ok(drive(l, -10.0, 6.0).is_empty(), "pulling over with an indicator")
	p.signals.put(0, p)
	ok(drive(l, -10.0, 20.0, Route.STAGE_S[2] - 50.0).is_empty(), "coming into a stage")
	ok(drive(l, -10.0, 20.0, 1300.0, [{"s": 1330.0}]).is_empty(), "stopping for somebody who waves")
	l.cars = [{"dir": 1, "v": 0.0, "s": 1320.0, "d": Route.LANE_OUTER}]
	ok(drive(l, LaneKeeping.DASHES, 20.0).is_empty(), "going round a stopped car")
	l.cars = []
	Route.POTHOLES.append(Vector3(1315.0, Route.LANE_OUTER, 0.6))
	ok(drive(l, LaneKeeping.WHITE, 20.0).is_empty(), "going round a pothole")
	Route.POTHOLES.clear()
	p.speed = 1.0
	ok(drive(l, LaneKeeping.WHITE, 20.0).is_empty(), "creeping along")
	p.speed = 12.0
	l.excused = func() -> bool: return true
	ok(drive(l, LaneKeeping.WHITE, 20.0).is_empty(), "the police, or something to do by the road")
	l = LaneKeeping.new()
	l.gentle = true
	ok(not drive(l, LaneKeeping.WHITE, 60.0).has("lines"), "the first trip only warns")

	# Narrow roads have no lines, only an edge.
	route = Route.new(false, "kasarani", 1)
	Route.POTHOLES.clear()
	var back := (Route.BACK[0] + Route.BACK[1]) * 0.5
	ok(drive(LaneKeeping.new(), Route.LANE_INNER, 20.0, back).is_empty() and drive(LaneKeeping.new(), -4.6, 20.0, back).is_empty(), "a back road is driven as usual")
	ok(drive(LaneKeeping.new(), -7.5, 2.0, back) == ["warn"], "but its edge counts too")
	print("%d failed" % bad)
	quit(1 if bad else 0)
