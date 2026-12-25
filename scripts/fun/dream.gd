class_name Dream
## The one big thing the player is saving for: any vehicle on sale or any home. Rules only; the page is dream_ui.gd.
## career.dream holds "car:<id>" or "home:<number>", or nothing.


static func all() -> Array[String]:
	var out: Array[String] = []
	for id: String in CarData.CARS:
		if not CarData.CARS[id].hidden and ResourceLoader.exists("res://assets/models/%s.glb" % CarData.CARS[id].model):
			out.append("car:" + id)
	for i in range(1, Career.HOMES.size()):
		out.append("home:%d" % i)
	return out


static func valid(key: Variant) -> bool:
	return key is String and key in all()


static func label(key: String) -> String:
	var id := key.get_slice(":", 1)
	return CarData.CARS[id].name if key.begins_with("car:") else Career.HOMES[int(id)][0]


static func about(key: String) -> String:
	var id := key.get_slice(":", 1)
	return CarData.CARS[id].about if key.begins_with("car:") else Career.HOMES[int(id)][4]


## What has to be saved before it is yours: the deposit on a vehicle, or this home and the ones that come before it.
static func cost(c: Career, key: String) -> int:
	var id := key.get_slice(":", 1)
	if key.begins_with("car:"):
		return c.deposit(id) if c.loans() < Career.MAX_LOANS else c.price(id)
	var sum := 0
	for i in range(c.home + 1, int(id) + 1):
		sum += Career.HOMES[i][1]
	return sum


static func owned(c: Career, key: String) -> bool:
	var id := key.get_slice(":", 1)
	if key.begins_with("car:"):
		return c.cars.any(func(x: Dictionary) -> bool: return x.id == id)
	return c.home >= int(id)


static func part(c: Career) -> float:
	return clampf(c.money / maxf(cost(c, c.dream), 1.0), 0.0, 1.0)


## As part of a sentence: "Only KSh 4,000 to the deposit on Nyota".
static func what(c: Career) -> String:
	var name := label(c.dream)
	if c.dream.begins_with("home:"):
		return "your " + name.left(1).to_lower() + name.substr(1)
	name = name.replace("The ", "the ")
	return "the deposit on " + name if c.loans() < Career.MAX_LOANS else name


## Called when something was bought. The dream that came true makes room for the next one.
static func bought(c: Career) -> void:
	if c.dream != "" and owned(c, c.dream):
		c.news.append("Your dream came true: %s. What is next?" % label(c.dream))
		c.dream = ""
