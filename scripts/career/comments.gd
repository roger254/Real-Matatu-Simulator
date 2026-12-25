class_name Comments
extends RefCounted
## Short reviews from passengers after each trip, about what really happened on it. Career owns one and saves it.

const KEEP := 6
const EACH := 3

# what happened -> [stars, comments]. The first ones that fit are the most likely to be said.
const SAID := {
	"wrong": [1, ["I said Westlands. WEST. LANDS.", "Nilibebwa vibaya. I am now in a place I can't name.", "Conductor said \"twende\". He didn't say where."]],
	"overpriced": [1, ["For that fare I expected wings and a cold soda.", "Bei ya ndege, speed ya punda.", "I paid for my seat and, I think, the driver's rent."]],
	"rough": [1, ["My mandazi went out of the window. I nearly followed.", "I have found muscles I didn't know I had.", "Dereva, this is a road, not a rodeo."]],
	"crammed": [2, ["Fourteen seats, and I met all nineteen of us.", "I stood on one foot. The other foot was someone else's.", "Matatu haijai, they said. My ribs disagree."]],
	"scared": [1, ["I held the seat, my neighbour held me, and we both prayed.", "Dereva, tuko na familia nyumbani!"]],
	"passed": [2, ["Shouted \"shukisha\" three times. Enjoyed a free tour.", "My stage waved at me as we passed it."]],
	"fined": [2, ["The police know this driver by name.", "We stopped for the officer longer than for lunch."]],
	"pothole": [2, ["Tulipata swimming pool kwa barabara.", "We found every pothole. Every one."]],
	"ignored": [2, ["I asked about my change. The driver discovered silence.", "Talked to the driver. Talked to a wall."]],
	"sick": [1, ["Somebody's party ended on my shoes."]],
	"late": [2, ["My boss says hello. And goodbye.", "Saa tatu became saa nne somewhere near Allsops."]],
	"waited": [3, ["We waited for one more. Then for one more. Then for his cousin.", "\"Mmoja tu!\" he said. Five times."]],
	"cheap": [5, ["At this price I'll go twice.", "Fare iko sawa kabisa. God bless this matatu."]],
	"helped": [5, ["Asked for my change and got it, with a smile. Is this still Nairobi?", "Dere listens. Marry him, somebody."]],
	"on_time": [5, ["Arrived so early that my colleagues took a photo.", "On time. I didn't know what to do with myself."]],
	"smooth": [5, ["Driver ni mpole, but the seat ate my skirt.", "I slept like a baby. Woke up at the right stop.", "My tea stayed in the cup. All the way."]],
	"night": [5, ["Midnight, and home safe. Bless this driver.", "The only light on my road was this matatu."]],
	"plain": [4, ["Gari ni safi. The chicken next to me agreed.", "Good trip. My neighbour told me his whole life.", "Nothing happened. I liked that.", "Four stars. One is for the window that opens.", "Music ilikuwa sawa. My knees were in my ears."]],
}

var latest: Array = []        # [name, stars, text], newest first
var count := 0
var stars := 0                # all of them added up


## What happened on the trip, most memorable first.
static func themes(r: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var late: bool = r.get("stages", 0) > 0 and r.get("stages_on_time", 0) * 2 < r.stages
	for t: Array in [["wrong", r.get("wrong", 0) > 0], ["overpriced", r.get("overpriced", false)], ["scared", r.get("scares", 0) > 0], ["rough", r.comfort < 50.0], ["crammed", r.get("standing", 0) > 3], ["passed", r.get("passed", 0) > 0],
			["fined", not r.get("offences", []).is_empty()], ["pothole", r.get("damage", 0.0) > 0.0], ["ignored", r.get("ignored", 0) > 1], ["sick", r.get("cleaning", 0) > 0], ["late", late],
			["waited", r.get("waited_for", 0) >= 6], ["cheap", r.get("cheap", false)], ["helped", r.get("helped", 0) > 1],
			["on_time", r.get("stages", 0) > 0 and r.get("stages_on_time", 0) == r.stages], ["smooth", r.comfort >= 90.0], ["night", r.get("night", false) and r.comfort >= 70.0]]:
		if t[1]:
			out.append(t[0])
	return out


## Adds the comments for a trip and returns the first one.
func after_trip(r: Dictionary, rng: RandomNumberGenerator) -> Array:
	if r.get("carried", 0) == 0:
		return []
	var about := themes(r)
	while about.size() > EACH - 1:
		about.remove_at(rng.randi_range(1, about.size() - 1))      # the most memorable one always stays
	while about.size() < EACH:
		about.append("plain")
	var fresh: Array = []
	var known := latest.map(func(c: Array) -> String: return c[2])
	for t in about:
		var lines: Array = SAID[t][1].filter(func(l: String) -> bool: return not l in known)
		if lines.is_empty():
			lines = SAID[t][1]
		var line: String = lines[rng.randi() % lines.size()]
		known.append(line)
		fresh.append([Career.NAMES[rng.randi() % Career.NAMES.size()], SAID[t][0], line])
		count += 1
		stars += SAID[t][0]
	latest = (fresh + latest).slice(0, KEEP)
	return fresh[0]


func rating() -> float:
	return stars / float(count) if count > 0 else 0.0


static func line(c: Array) -> String:
	return "%s, %d star%s: \"%s\"" % [c[0], c[1], "" if c[1] == 1 else "s", c[2]]


func save() -> Dictionary:
	return {"latest": latest, "count": count, "stars": stars}


func restore(data: Variant) -> void:
	latest = []
	count = 0
	stars = 0
	if not data is Dictionary:
		return
	if data.get("latest") is Array:
		for c: Variant in data.latest:
			if c is Array and c.size() == 3 and c[0] is String and c[1] is float and c[2] is String:
				latest.append([c[0], clampi(int(c[1]), 1, 5), c[2]])
	if data.get("count") is float and data.get("stars") is float:
		count = maxi(0, int(data.count))
		stars = clampi(int(data.stars), count, count * 5)
