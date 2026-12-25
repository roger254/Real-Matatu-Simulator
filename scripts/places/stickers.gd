class_name Stickers
extends Place
## A window sticker from every stage you have stopped at and every landmark you have driven through.
## Three of them can be worn on the back of the matatu.

const WORN := 3
const LANDMARKS := {"park": "Nairobi National Park", "tea": "Tea Hills", "dry": "Rift Valley", "sea": "Indian Ocean", "lake": "Lake Victoria"}
const PAPER := ["c8402f", "1f6fb2", "2e8b57", "d9a21b", "7a3fa0", "d4611f"]
const HOLD := 6.0            # seconds inside a landmark

var found: Array[String] = []
var worn: Array[String] = []
var _inside := 0.0

static var _papers := {}


## The landmark a kind of land stands for on a route, or nothing.
static func sight(id: String, land: String) -> String:
	return Route.ALL[id].get("sights", {}).get(land, LANDMARKS.get(land, ""))


static func everything() -> Array[String]:
	var out: Array[String] = []
	for id: String in Route.ALL:
		for n: String in Route.ALL[id].names:
			if not n in out:
				out.append(n)
		for tile: String in Route.ALL[id].layout:
			var n: String = sight(id, tile.get_slice("_", 0))
			if n != "" and not n in out:
				out.append(n)
	return out


func restore(data: Variant) -> void:
	if not data is Dictionary:
		return
	var all := everything()
	for pair: Array in [["found", found], ["worn", worn]]:
		if data.get(pair[0]) is Array:
			for n: Variant in data[pair[0]]:
				if n in all and not n in pair[1]:
					pair[1].append(n)
	worn = worn.filter(func(n: String) -> bool: return n in found).slice(0, WORN)


func save() -> Variant:
	return {"found": found, "worn": worn}


func setup() -> void:
	hub.career.changed.connect(stick)


func begin(_fresh: bool) -> void:
	stick()


func step(dt: float) -> void:
	var t: Trip = hub.main.trip
	var p: Player = hub.main.player
	if t.at_stage >= 0 and p.kmh() < 1.5:
		_collect(hub.main.route.stage_name(t.at_stage))
	var place: String = sight(hub.main.route.id, StreetSet.kind(hub.main.route, p.s))
	_inside = _inside + dt if place != "" and p.kmh() > 5.0 else 0.0
	if _inside > HOLD:
		_collect(place)


func _collect(n: String) -> void:
	if n in found:
		return
	found.append(n)
	if worn.size() < WORN:
		worn.append(n)
	hub.say("New sticker: %s (%d of %d)" % [n, found.size(), everything().size()])
	hub.save()


func wear(n: String) -> void:
	if n in worn:
		worn.erase(n)
	elif n in found:
		worn.append(n)
		if worn.size() > WORN:
			worn.pop_front()
	hub.save()


static func colour(n: String) -> Color:
	return Color(PAPER[absi(hash(n)) % PAPER.size()])


static func short(n: String) -> String:
	var words := n.split(" ")
	return n.left(3).to_upper() if words.size() == 1 else "".join(Array(words).map(func(w: String) -> String: return w.left(1)))


## A round paper sticker with a pale rim.
static func paper(n: String) -> Texture2D:
	var c := colour(n)
	if not _papers.has(c):
		var img := Image.create_empty(96, 96, true, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var r := Vector2(x - 47.5, y - 47.5).length()
				var col := Color("f3efe2") if r > 37.0 else c.lightened(0.12 * (1.0 - y / 96.0))
				img.set_pixel(x, y, Color(col, clampf(47.0 - r, 0.0, 1.0)))
		img.generate_mipmaps()
		_papers[c] = ImageTexture.create_from_image(img)
	return _papers[c]


## Puts the chosen ones on the back of your own car.
func stick() -> void:
	var p: Player = hub.main.player
	if p == null or not is_instance_valid(p._body) or p._body.is_queued_for_deletion():
		return
	var old := p._body.get_node_or_null("stickers")
	if old:
		old.name = "gone"
		old.queue_free()
	if hub.career.active_car().is_empty() or worn.is_empty():
		return
	var all := Node3D.new()
	all.name = "stickers"
	p._body.add_child(all)
	for i in worn.size():
		var at := Vector3(p.width * [0.33, 0.21, -0.33][i], 0.8 if p.car_id == CarData.FIRST else 0.72, p.length * 0.5 + 0.02)
		var s := Sprite3D.new()
		s.texture = paper(worn[i])
		s.pixel_size = 0.21 / 96.0
		s.shaded = true
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.position = at
		all.add_child(s)
		var l := Label3D.new()
		l.text = short(worn[i])
		l.font_size = 48
		l.outline_size = 0
		l.pixel_size = 0.0015
		l.shaded = true
		l.position = at + Vector3(0, 0, 0.006)
		all.add_child(l)
