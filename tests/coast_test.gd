extends SceneTree
## The sea, the lake and the palms along the Mombasa and Kisumu roads: godot --headless --path . -s tests/coast_test.gd

var bad := 0


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good:
		bad += 1


## [stretch, side of the water] for each stretch that has any.
func shores() -> Array:
	var out := []
	for i in Route.LAYOUT.size():
		var side := StreetSet.water_of(Route.LAYOUT[i])
		if side != 0.0:
			out.append([Route.START + (i + 0.5) * Route.TILE, side])
	return out


func _initialize() -> void:
	var wet := {}
	for city: String in ["mombasa", "kisumu"]:
		Route.move_to(city)
		for id: String in Route.ALL:
			var out := Route.new(false, id)
			var there := shores()
			wet[id] = there.size()
			if there.is_empty():
				continue
			for back: bool in [false, true]:
				var r := out if not back else Route.new(true, id)
				var name := id + (" back" if back else "")
				var here := shores()
				if back:
					var mirror: float = Route.ALL[id].mirror
					var turned := there.map(func(w: Array) -> Array: return [mirror - w[0], -w[1]])
					turned.reverse()
					ok(here.size() == turned.size() and range(here.size()).all(func(i: int) -> bool: return absf(here[i][0] - turned[i][0]) < 1.0 and here[i][1] == turned[i][1]), name + ": the water is in the same places, on the other side")
				var level := 0.0
				for w: Array in here:
					level = maxf(level, absf(r.point(w[0] - 90.0).y - r.point(w[0] + 90.0).y))
				ok(level < 0.3, "%s: the water lies level (%.2f m)" % [name, level])
				var near := Route.STAGE_S.filter(func(s: float) -> bool: return StreetSet.water_side(r, s) != 0.0) + Route.BRIDGES.filter(func(s: float) -> bool: return StreetSet.water_side(r, s) != 0.0)
				ok(near.is_empty(), name + ": no stage or footbridge stands in the water")
				_palms(r, name)
	ok(wet.mtwapa == 4 and wet.ukunda == 5 and wet.maseno == 2 and wet.mariakani + wet.awasi + wet.kakamega == 0, "the sea and the lake are on the right roads: %s" % wet)
	print("Some checks failed" if bad else "All checks passed")
	quit(1 if bad else 0)


func _palms(r: Route, name: String) -> void:
	var w := WorldBuilder.new()
	root.add_child(w)
	w.build(r)
	var close := INF
	var stage := INF
	var count := 0
	for n: Node in w.find_children("*", "MeshInstance3D", true, false):
		if n.mesh != Vehicles.mesh("palm", "trunk"):
			continue
		count += 1
		var s := 0.0
		for i in int(Route.LENGTH / 10.0) + 20:
			if r.point(i * 10.0).distance_to(n.position) < r.point(s).distance_to(n.position):
				s = i * 10.0
		var at := r.locate(n.position, s)
		close = minf(close, absf(at.y))
		if at.y < 0.0:
			for x in Route.STAGE_S:
				stage = minf(stage, absf(at.x - x))
	if Route.city == "mombasa":
		ok(count > 60 and close > 12.5 and stage > Route.BAY_HALF_LEN, "%s: %d palms, nearest %.1f m from the middle of the road, %.0f m from a stage" % [name, count, close, stage])
	else:
		ok(count == 0, name + ": no palms by the lake")
	w.free()
