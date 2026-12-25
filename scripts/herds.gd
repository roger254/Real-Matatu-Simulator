class_name Herds
extends Node3D
## Animals beside the road: game on the park side of the fence, cattle and goats grazing in dry country.
## Add it to the WorldBuilder after build(). Animals stand still and nobody can hit them.

const FAR := 170.0             # metres at which an animal is no longer drawn; giraffes show from further
# Animal, how many together, and how likely such a group is on one stretch of road.
const PARK := [["zebra", 3, 6, 0.75], ["giraffe", 1, 3, 0.6], ["warthog", 2, 3, 0.5]]
const DRY := [["cow", 3, 6, 0.6], ["goat", 4, 7, 0.6], ["giraffe", 1, 2, 0.25], ["zebra", 2, 4, 0.25], ["warthog", 1, 3, 0.25]]

var _route: Route
var _trees: Array[Vector3] = []


func _init(route: Route) -> void:
	_route = route


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for t: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false) if get_parent() is WorldBuilder else []:
		if t.mesh == Vehicles.mesh("acacia", "trunk"):
			_trees.append(t.position)
	for i in Route.LAYOUT.size():
		var s0 := Route.START + i * Route.TILE
		match StreetSet.kind(_route, s0 + 1.0):
			"park":
				# The far side of the road from the houses, behind the fence.
				_graze(rng, PARK, s0, 1.0 if _route.reversed_trip else -1.0, 21.0, 38.0)
			"dry":
				for side: float in [-1.0, 1.0]:
					_graze(rng, DRY, s0, side, 26.5, 36.0)     # clear of the sheds and walls


func _graze(rng: RandomNumberGenerator, who: Array, s0: float, side: float, near: float, far: float) -> void:
	# Each group has its own part of the stretch, so they do not stand in one another.
	var part := (Route.TILE - 10.0) / who.size()
	for i in who.size():
		var g: Array = who[i]
		if rng.randf() > g[3]:
			continue
		var wide: float = {"giraffe": 4.2, "goat": 1.6, "warthog": 1.7}.get(g[0], 3.0)
		var from := s0 + 5.0 + i * part
		var way := rng.randf() * TAU
		for j in rng.randi_range(g[1], g[2]):
			# A loose two-deep line, each looking its own way.
			var s := from + wide * (0.5 + j * 0.62) + rng.randf_range(-0.2, 0.2) * wide
			var d := lerpf(near, far - wide * 1.5, 0.5 + 0.5 * sin(way + i)) + (j % 2) * wide * 1.25 + rng.randf_range(-0.15, 0.15) * wide
			if s > from + part or d > far + wide:
				break
			var at := _route.point(s, side * d, -0.02)
			if _trees.any(func(t: Vector3) -> bool: return t.distance_to(at) < wide * 0.6):
				continue
			var n := Vehicles.animal(g[0])
			n.position = at
			n.rotation.y = way + rng.randf_range(-0.7, 0.7) + (PI if rng.randf() < 0.25 else 0.0)
			n.scale = Vector3.ONE * (rng.randf_range(0.6, 0.72) if j == 3 else rng.randf_range(0.92, 1.06))
			n.visibility_range_end = FAR * (1.4 if g[0] == "giraffe" else 0.7 if g[0] in ["goat", "warthog"] else 1.0)
			n.add_to_group("animals")
			add_child(n)
