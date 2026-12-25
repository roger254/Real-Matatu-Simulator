class_name Workshop
extends RefCounted
## Parts for every car a player owns: what exists, what is fitted, what it costs and what it does.
## Rules only, no drawing. CarLook draws the parts and WorkshopUi sells them. All names are invented.

## Colours for paint, graphics and rims. New ones go at the end: livery codes count them. A third value names the story chapter that earns the colour, which is then free.
const COLOURS := {
	"white": ["White", Color("e9e9e4")], "cream": ["Cream", Color("e6e0cf")], "silver": ["Silver", Color("a9adb1")], "grey": ["Grey", Color("5d6267")],
	"night": ["Night", Color("16181b")], "red": ["Red", Color("a3100f")], "maroon": ["Maroon", Color("521018")], "orange": ["Orange", Color("d9590c")],
	"yellow": ["Yellow", Color("eab308")], "gold": ["Gold", Color("b0852c")], "lime": ["Lime", Color("7fb51b")], "green": ["Green", Color("0f7040")],
	"teal": ["Teal", Color("0c7f86")], "sky": ["Sky", Color("3f95d6")], "blue": ["Blue", Color("1b4fa8")], "navy": ["Navy", Color("14214a")],
	"purple": ["Purple", Color("5a2a92")], "pink": ["Pink", Color("d23b86")], "bronze": ["Bronze", Color("6d4a2c")], "brown": ["Brown", Color("4a3020")],
	# Earned in the story, never for sale: the third value is the chapter.
	"golden": ["Golden hour", Color("c98a2c"), "photo"], "chalk": ["Chalkboard", Color("33514a"), "teacher"], "dusk": ["Last light", Color("8c3a58"), "oldroute"],
}
const GLOWS := {
	"none": ["None", 0, ""], "white": ["White", 2500, ""], "blue": ["Blue", 2500, ""], "green": ["Green", 2500, ""],
	"red": ["Red", 2500, ""], "purple": ["Purple", 2500, ""], "amber": ["Amber", 2500, ""], "aqua": ["Turquoise", 0, ""], "pink": ["Hot pink", 0, ""],
}
## What comes from the shop: "slot:option" -> the thing to buy. It costs no game money, changes nothing about the drive and brings no fans.
const PACKS := {
	"graphic:leso": Shop.PACK, "graphic:kitenge": Shop.PACK, "graphic:speakers": Shop.PACK, "graphic:crown": Shop.PASS, "graphic:legend": Shop.LEGEND,
	"horn:mixtape": Shop.PACK, "horn:choir": Shop.PACK, "horn:goal": Shop.PACK, "covers:kitenge": Shop.PACK, "covers:neon": Shop.PACK,
	"under:aqua": Shop.PACK, "under:pink": Shop.PACK, "strips:aqua": Shop.PACK, "strips:pink": Shop.PACK, "cabin_glow:aqua": Shop.PACK, "cabin_glow:pink": Shop.PACK,
}
const GROUPS := [["paint", "Paint"], ["graphics", "Graphics"], ["wheels", "Wheels"], ["body", "Body"], ["lights", "Lights"], ["horn", "Horn"], ["inside", "Inside"], ["engine", "Engine"], ["chassis", "Chassis"], ["share", "Share"]]

## New options go at the end of their list: livery codes count them.
## slot -> [group, name, camera view, options]. An option is [name, price, about, effects, cars it does not fit].
## Effects are shares: accel 0.1 is ten percent more. holes: damage from potholes. ride: metres higher. The first option is how the car came.
const SLOTS := {
	"finish": ["paint", "Finish", "side", {
		"gloss": ["Gloss", 0, "Shiny, as it left the factory"], "satin": ["Satin", 1200, "A soft shine"], "matte": ["Matte", 2000, "No shine at all"],
		"metallic": ["Metallic", 2400, "Tiny flakes that sparkle in the sun"], "pearl": ["Pearl", 4000, "Turns to the second colour at an angle"],
		"mirror": ["Mirror", 9000, "Everyone sees themselves in it"]}],
	"graphic": ["graphics", "Design", "side", {
		"factory": ["As it came", 0, "The artwork the car was born with"], "plain": ["Plain", 500, "One clean colour"],
		"stripes": ["Racing stripes", 1500, "Two stripes from nose to tail"], "band": ["Waistband", 1200, "A band along the side"],
		"sweep": ["Wave", 1800, "Rises towards the back"], "twotone": ["Two-tone", 1500, "One colour above, another below"],
		"flames": ["Flames", 3000, "Hot from the front wheels back"], "zebra": ["Zebra", 3000, "Straight from the park"],
		"beads": ["Beadwork", 3500, "Rows of bright diamonds"], "checks": ["Falling checks", 2500, "Squares that scatter towards the front"],
		"bolt": ["Lightning", 2200, "A sharp bolt along each side"], "splash": ["Paint splash", 2800, "As if a bucket flew off the roof"],
		"skyline": ["City at dusk", 0, "Painted for this matatu alone"], "rays": ["Rising sun", 0, "Painted for this matatu alone"], "tiger": ["Leopard run", 0, "Painted for this matatu alone"],
		"leso": ["Leso", 0, "A wide border, like the cloth"], "kitenge": ["Kitenge", 0, "Circles in circles"], "speakers": ["Loud speakers", 0, "You can see the bass"],
		"crown": ["Owner's Crown", 0, "Only for owners"], "legend": ["Legend edition", 0, "Chrome and stripes from the seventies", {}, ["sungura", "mzee", "shamba", "kifaru", "umeme"]]}],
	"slogan": ["graphics", "Words on the glass", "back", {
		"none": ["None", 0, ""], "pole": ["Pole pole", 600, "Slowly, slowly"], "hakuna": ["Hakuna haraka", 600, "There is no hurry"], "baraka": ["Baraka tupu", 600, "Nothing but blessings"],
		"nyumbani": ["Twende nyumbani", 600, "Let's go home"], "mama": ["Mama's pride", 600, ""], "kazi": ["Kazi ni kazi", 600, "Work is work"], "mdogo": ["Mdogo mdogo", 600, "Little by little"],
		"hustler": ["Born on route 125", 600, ""], "late": ["Not late, just early for tomorrow", 600, ""], "wivu": ["Wivu ni wako", 600, "The envy is yours"], "asante": ["Asante for following", 600, ""],
		"chai": ["Powered by chai", 600, ""], "stage": ["King of the stage", 600, ""], "pothole": ["I brake for potholes", 600, ""]}],
	"horn": ["horn", "Horn", "front", {
		"stock": ["As it came", 0, "Beep beep"], "twotone": ["Two trumpets", 1500, "Everybody looks"], "rise": ["Good morning", 2200, "Four notes up"], "fall": ["Down the hill", 2200, "Five notes down"],
		"gallop": ["Gallop", 3000, "Like a horse with somewhere to be"], "benga": ["Guitar run", 3500, "You will hum it all day"], "sunday": ["Sunday best", 2600, "Polite but proud"], "cheeky": ["Cheeky", 2800, "Your mother would not approve"],
		"train": ["The train", 4500, "Is there a railway here?"], "mixtape": ["Mixtape", 0, "The part everybody knows"], "choir": ["Choir practice", 0, "All together now"], "goal": ["Goal!", 0, "The whole stadium"]}],
	"covers": ["inside", "Seat covers", "inside", {
		"stock": ["As it came", 0, ""], "quilt": ["Stitched leather", 6000, "", {"comfort": 0.06}], "velvet": ["Purple velvet", 5000, "", {"comfort": 0.06}], "leopard": ["Leopard", 3500, "", {"comfort": 0.03}],
		"tartan": ["Shuka check", 2500, "", {"comfort": 0.03}], "beads": ["Beaded", 3000, "", {"comfort": 0.02}], "fur": ["White fur", 4500, "", {"comfort": 0.05}], "kitenge": ["Kitenge", 0, ""], "neon": ["Neon stitches", 0, ""]}],
	"board": ["inside", "Dashboard", "inside", {
		"stock": ["As it came", 0, ""], "wood": ["Polished wood", 3000, ""], "fur": ["White fur", 1800, "Nobody knows how to wash it"], "leopard": ["Leopard", 2000, ""], "beads": ["Beaded", 2400, ""], "chrome": ["Chrome", 2800, ""]}],
	"grip_cover": ["inside", "Steering wheel", "inside", {
		"stock": ["As it came", 0, ""], "wood": ["Wood", 1800, ""], "red": ["Red fluff", 700, ""], "white": ["White fluff", 700, ""], "leopard": ["Leopard", 900, ""], "beads": ["Beaded", 1000, ""], "chrome": ["Chrome", 1500, ""]}],
	"mirror": ["inside", "Hanging from the mirror", "inside", {
		"none": ["Nothing", 0, ""], "dice": ["Dice", 400, ""], "ball": ["Football", 400, ""], "beads": ["Beads", 500, ""], "tree": ["Little tree", 200, "Smells of something"], "shoes": ["Tiny shoes", 450, ""], "mirrorball": ["Mirror ball", 900, ""]}],
	"toy": ["inside", "On the dashboard", "inside", {
		"none": ["Nothing", 0, ""], "dog": ["Nodding dog", 500, "Agrees with everything"], "giraffe": ["Giraffe", 500, ""], "herd": ["Three giraffes", 1200, ""], "rhino": ["Rhino", 600, ""], "flowers": ["Flowers", 350, ""]}],
	"cabin_glow": ["inside", "Cabin lights", "inside", GLOWS],
	"rims": ["wheels", "Rims", "wheel", {
		"stock": ["As it came", 0, ""], "steel": ["Black steel", 1500, "Plain and strong"], "five": ["Five-spoke", 4000, "A classic"],
		"ten": ["Ten-spoke", 4800, "Thin and light"], "mesh": ["Mesh", 6500, "Crossed like a basket"], "turbine": ["Turbine", 6000, "Blades that seem to spin when parked"],
		"dish": ["Deep dish", 7500, "A wide bright lip"], "trail": ["Trail", 5000, "Thick spokes and knobbly tyres"]}],
	"callipers": ["wheels", "Brake callipers", "wheel", {
		"none": ["Plain", 0, ""], "red": ["Red", 900, "Seen behind open rims"], "yellow": ["Yellow", 900, "Seen behind open rims"], "blue": ["Blue", 900, "Seen behind open rims"], "green": ["Green", 900, "Seen behind open rims"]}],
	"front": ["body", "Front", "front", {
		"none": ["As it came", 0, ""], "lip": ["Chin spoiler", 2500, "Low and mean"], "bull": ["Bull bar", 4500, "Goats think twice", {}, ["umeme"]],
		"nudge": ["Nudge bar and lamps", 6000, "A low bar with two round lamps", {}, ["umeme"]]}],
	"rear": ["body", "Rear", "back", {
		"none": ["As it came", 0, ""], "lip": ["Small spoiler", 2500, ""], "wing": ["Big wing", 6000, "The higher the better", {}, ["shamba"]],
		"ladder": ["Ladder", 2500, "To reach the roof", {}, ["sungura", "mzee", "shamba", "umeme"]]}],
	"roof": ["body", "Roof", "high", {
		"none": ["Clean", 0, ""], "rack": ["Roof rack", 3000, "", {}, ["umeme", "kifaru"]], "luggage": ["Loaded rack", 4200, "Suitcases and sacks", {}, ["umeme", "kifaru"]],
		"fins": ["Fins", 1800, "A row of little sharks"], "bar": ["Lamp bar", 5500, "Six lamps over the windscreen"]}],
	"skirts": ["body", "Side skirts", "side", {
		"none": ["None", 0, ""], "black": ["Black", 2200, ""], "match": ["Second colour", 2800, ""], "chrome": ["Chrome", 4000, ""]}],
	"flaps": ["body", "Mud flaps", "back", {
		"none": ["None", 0, ""], "black": ["Black", 500, ""], "red": ["Red", 700, ""], "white": ["White", 700, ""]}],
	"lamps": ["lights", "Headlamps", "front", {
		"stock": ["As it came", 0, ""], "white": ["Bright white", 1800, ""], "ice": ["Ice blue", 2400, ""], "amber": ["Amber", 2000, ""]}],
	"under": ["lights", "Underglow", "side", GLOWS],
	"strips": ["lights", "Light strips", "side", GLOWS],
	"turbo": ["engine", "Turbo", "front", {
		"none": ["None", 0, ""], "small": ["Small turbo", 9000, "", {"accel": 0.1, "top": 0.03, "fuel": 0.08}],
		"big": ["Big turbo", 24000, "", {"accel": 0.2, "top": 0.08, "fuel": 0.2, "comfort": -0.05}]}],
	"tune": ["engine", "Engine tuning", "front", {
		"stock": ["Standard", 0, ""], "saver": ["Saver", 3500, "", {"fuel": -0.12, "accel": -0.05}], "sport": ["Sport", 5000, "", {"accel": 0.08, "top": 0.02, "fuel": 0.1}]}],
	"gears": ["engine", "Gearing", "side", {
		"stock": ["Standard", 0, ""], "short": ["Short gears", 4000, "", {"accel": 0.12, "top": -0.07}], "long": ["Long gears", 4000, "", {"top": 0.08, "accel": -0.08, "fuel": -0.05}]}],
	"exhaust": ["engine", "Exhaust", "back", {
		"stock": ["As it came", 0, ""], "sport": ["Sport pipe", 3500, "", {"accel": 0.03, "comfort": -0.03}], "twin": ["Twin pipes", 6000, "", {"accel": 0.05, "comfort": -0.05}],
		"side": ["Side pipes", 5500, "", {"accel": 0.04, "comfort": -0.05}]}],
	"tread": ["chassis", "Tyres", "wheel", {
		"road": ["Road", 0, ""], "rain": ["Rain", 3500, "", {"wet": 0.16, "grip": -0.02}], "trail": ["All-terrain", 4500, "", {"dirt": 0.22, "wet": 0.04, "grip": -0.05, "top": -0.02}],
		"sport": ["Sport", 6500, "", {"grip": 0.14, "wet": -0.08, "dirt": -0.12}]}],
	"brakes": ["chassis", "Brake kit", "wheel", {
		"stock": ["Standard", 0, ""], "pads": ["Hard pads", 2500, "", {"brake": 0.07}], "discs": ["Vented discs", 9500, "", {"brake": 0.16}]}],
	"springs": ["chassis", "Springs", "side", {
		"stock": ["Standard", 0, ""], "soft": ["Soft", 4000, "", {"comfort": 0.2, "grip": -0.05}], "low": ["Lowered", 5000, "", {"grip": 0.1, "comfort": -0.15, "dirt": -0.08, "holes": 0.25, "ride": -0.06}],
		"raised": ["Raised", 5000, "", {"dirt": 0.12, "holes": -0.4, "grip": -0.07, "ride": 0.08}]}],
	"frame": ["chassis", "Frame", "side", {
		"stock": ["Standard", 0, ""], "light": ["Lightened", 8000, "", {"accel": 0.08, "brake": 0.05, "holes": 0.3}], "tough": ["Strengthened", 7000, "", {"holes": -0.4, "accel": -0.04}]}],
}
## Colour slots: [group, name, camera view, price, first colour]. A colour is mixed for the job, so it is paid for each time.
const COLOUR_SLOTS := {
	"paint": ["paint", "Colour", "side", 800, "original"],
	"accent": ["graphics", "Second colour", "side", 400, "yellow"],
	"third": ["graphics", "Third colour", "side", 400, "white"],
	"word_colour": ["graphics", "Colour of the words", "back", 200, "yellow"],
	"rim_colour": ["wheels", "Rim colour", "wheel", 600, "silver"],
}
const EFFECTS := {"top": "top speed", "accel": "pull", "brake": "braking", "grip": "grip", "dirt": "grip on dirt", "wet": "grip in rain", "comfort": "comfort", "fuel": "fuel use", "holes": "pothole damage"}
const FEWER_IS_BETTER := ["fuel", "holes"]

var art := Callable()          # says whether the painter has made a design for a car
var earned := Callable()       # says whether a chapter has given its colour
var bought := Callable()       # says whether something from the shop is the player's
var _cars := {}      # car uid -> {"fit": {slot: option}, "own": ["slot:option"]}


func _of(uid: int) -> Dictionary:
	if not _cars.has(uid):
		_cars[uid] = {"fit": {}, "own": []}
	return _cars[uid]


static func first(slot: String) -> String:
	return COLOUR_SLOTS[slot][4] if COLOUR_SLOTS.has(slot) else SLOTS[slot][3].keys()[0]


static func option(slot: String, id: String) -> Array:
	return SLOTS[slot][3][id]


## Every slot with what is on it, for one car. The paint is kept on the car itself.
func fit(car: Dictionary) -> Dictionary:
	var out := {}
	var mine: Dictionary = _cars[car.uid].fit if _cars.has(car.uid) else {}
	for slot: String in SLOTS:
		out[slot] = mine.get(slot, first(slot))
	for slot: String in COLOUR_SLOTS:
		out[slot] = mine.get(slot, first(slot))
	out["paint"] = car.paint
	return out


static func fits(slot: String, id: String, car_id: String) -> bool:
	if COLOUR_SLOTS.has(slot):
		return COLOURS.has(id) or id == first(slot)
	if not SLOTS.has(slot) or not SLOTS[slot][3].has(id):
		return false
	var o := option(slot, id)
	return o.size() < 5 or not car_id in o[4]


## Colours that a story chapter gives stay hidden until then.
func open_colour(id: String) -> bool:
	return not COLOURS.has(id) or COLOURS[id].size() < 3 or (earned.is_valid() and earned.call(id))


func owned(car: Dictionary, slot: String, id: String) -> bool:
	if id == fit(car)[slot]:
		return true
	if COLOUR_SLOTS.has(slot):
		return COLOURS.has(id) and COLOURS[id].size() > 2 and open_colour(id)
	return id == first(slot) or (_cars.has(car.uid) and "%s:%s" % [slot, id] in _cars[car.uid].own)


## What has to be bought or earned first, or "" when nothing stands in the way.
func locked(slot: String, id: String) -> String:
	var good: String = PACKS.get("%s:%s" % [slot, id], "")
	return "" if good == "" or (bought.is_valid() and bought.call(good)) else good


## Art from the painter is only for the matatu it was made for.
func may_use(uid: int, slot: String, id: String) -> bool:
	return locked(slot, id) == "" and (slot != "graphic" or not NganyaBuild.ART.has(id) or (art.is_valid() and art.call(uid, id))) and (not COLOUR_SLOTS.has(slot) or open_colour(id))


## What it costs to put this on now. Parts already bought go back on for nothing.
func cost(car: Dictionary, slot: String, id: String) -> int:
	if owned(car, slot, id):
		return 0
	return COLOUR_SLOTS[slot][3] if COLOUR_SLOTS.has(slot) else option(slot, id)[1]


## The price of a whole trial set-up.
func total(car: Dictionary, wanted: Dictionary) -> int:
	var sum := 0
	for slot: String in wanted:
		sum += cost(car, slot, wanted[slot])
	return sum


## Fits everything in wanted, {slot: option}. All or nothing. The caller has taken the money.
func put_on(car: Dictionary, wanted: Dictionary) -> void:
	var mine := _of(car.uid)
	for slot: String in wanted:
		var id: String = wanted[slot]
		if slot == "paint":
			car.paint = id
			continue
		var key := "%s:%s" % [slot, id]
		if not COLOUR_SLOTS.has(slot) and id != first(slot) and not key in mine.own:
			mine.own.append(key)
		mine.fit[slot] = id


## What a set-up does, as shares added together.
static func effects(set_up: Dictionary) -> Dictionary:
	var sum := {}
	for slot: String in SLOTS:
		var o: Array = SLOTS[slot][3].get(set_up.get(slot, ""), [])
		if o.size() > 3:
			for e: String in o[3]:
				sum[e] = sum.get(e, 0.0) + o[3][e]
	return sum


## One line that says what a part does: "+10% pull, -5% comfort".
static func describe(slot: String, id: String) -> String:
	var o := option(slot, id)
	var parts: Array[String] = []
	if o.size() > 3:
		for e: String in o[3]:
			if EFFECTS.has(e):
				parts.append("%+d%% %s" % [roundi(o[3][e] * 100.0), EFFECTS[e]])
	return ", ".join(parts) if not parts.is_empty() else o[2]


## What the parts add to the price when the car is sold.
func worth(car: Dictionary) -> float:
	var sum := 0.0
	if _cars.has(car.uid):
		for key: String in _cars[car.uid].own:
			var p := key.split(":")
			sum += option(p[0], p[1])[1] * 0.4
	return sum


func forget(uid: int) -> void:
	_cars.erase(uid)


# ---- Saving

func save() -> Dictionary:
	var out := {}
	for uid: int in _cars:
		out[str(uid)] = _cars[uid]
	return out


## Anything this version does not know is dropped.
func restore(data: Variant, cars: Array[Dictionary]) -> void:
	_cars.clear()
	if not data is Dictionary:
		return
	for car in cars:
		var d: Variant = data.get(str(car.uid))
		if not d is Dictionary:
			continue
		var mine := _of(car.uid)
		if d.get("own") is Array:
			for key: Variant in d.own:
				var p := str(key).split(":")
				if p.size() == 2 and SLOTS.has(p[0]) and fits(p[0], p[1], car.id) and not str(key) in mine.own:
					mine.own.append(str(key))
		if d.get("fit") is Dictionary:
			for slot: Variant in d.fit:
				var id := str(d.fit[slot])
				if (SLOTS.has(slot) or COLOUR_SLOTS.has(slot)) and slot != "paint" and fits(slot, id, car.id):
					if COLOUR_SLOTS.has(slot) or id == first(slot) or "%s:%s" % [slot, id] in mine.own:
						mine.fit[slot] = id
