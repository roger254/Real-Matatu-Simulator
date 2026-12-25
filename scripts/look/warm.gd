class_name Warm
## Loads the pictures and models of a road before it is built, so the loading screen moves while the phone reads them.
## What is loaded stays only until the road that uses it is there.

const MODELS: Array[String] = ["people", "matatu", "matatu_lite", "car", "hatch", "suv", "wagon", "bus", "lorry", "boda", "wheel", "stalls", "tree3d", "acacia"]

static var _held: Array[Resource] = []


## Everything the next road needs. "tell" is called with how far it is, between from and to.
static func load_for(c: Career, tell: Callable, from: float, to: float, kind := "") -> void:
	_held.clear()
	var road: Dictionary = Route.ALL[Route.FIRST if kind == "conduct" else c.route_now()]
	var files: Array[String] = []
	for tile: String in road.get("layout", []):
		var n := tile.trim_suffix("~")
		for f: String in [StreetSet.DIR + n + ".glb", StreetSet.DIR + n + "_light.png"]:
			if not f in files and ResourceLoader.exists(f) and not ResourceLoader.has_cached(f):
				files.append(f)
	if kind == "":
		# The first time, what every road has as well.
		for id in MODELS:
			files.append("res://assets/models/%s.glb" % id)
	for i in files.size():
		await tell.call(lerpf(from, to, i / float(files.size())), "Loading the street" if files[i].begins_with(StreetSet.DIR) else "Calling the passengers")
		_held.append(load(files[i]))


static func done() -> void:
	_held.clear()
