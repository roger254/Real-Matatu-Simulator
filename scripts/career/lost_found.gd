class_name LostFound
extends RefCounted
## Things passengers leave behind. Taking one back costs a little and opens a small story, told over the next trips.
## Career owns one and saves it. Rules and words only; PassengerUi draws the card.

const CHANCE := 0.3
const SHAME := 4              # reputation lost for keeping something
const THANKS := 2             # and gained for taking it back

# id -> what, found, cost of taking it back, worth if you keep it, the story, reward, reputation at the end
const THINGS := {
	"phone": {"what": "A phone", "found": "It is under the back seat, and it keeps ringing: \"MUM (14 missed calls)\".", "cost": 100, "keep": 1500, "reward": 900, "rep": 3, "story": [
		"You answered. Mum shouted at you for ten minutes before you could say you were the driver. The phone is Kevo's, and he is \"in big trouble\".",
		"Kevo came to the stage for his phone, with Mum. She checked your tyres, your nails and whether you eat.",
		"Mum sent chapati for the whole crew, and an envelope. She tells everyone at church which matatu to take."]},
	"bag": {"what": "A school bag", "found": "Maths books, half a mandazi and a timetable. The exam is tomorrow.", "cost": 50, "keep": 200, "reward": 300, "rep": 5, "story": [
		"You reached the school gate as the bell rang. Achieng, class eight, ran out, took the bag and ran back. No thank you. There was no time.",
		"A teacher boarded today. \"You're the bag driver! She passed maths. Top five.\"",
		"Achieng has written a composition, \"The Person I Admire\". It is about you. Your name is spelled wrong, and it now hangs in the matatu."]},
	"hen": {"what": "A hen", "found": "She is sitting on seat 9. She has laid an egg, and she looks at you as if you owe her rent.", "cost": 150, "keep": 700, "reward": 600, "rep": 3, "story": [
		"You asked at every stall. The hen belongs to Mama Zawadi, and her name is Madam Speaker. She pecked you twice in the car park.",
		"Mama Zawadi says Madam Speaker has stopped laying. \"She misses the matatu.\" You are asked to visit.",
		"You visited. She laid three eggs at once. Mama Zawadi paid you well and gave you one chick. Its name is Deputy."]},
	"suit": {"what": "A wedding suit", "found": "Dark blue, with a flower and a note: \"Saturday, 10 a.m. DON'T BE LATE. Love, Njeri.\"", "cost": 150, "keep": 2500, "reward": 1500, "rep": 4, "story": [
		"You found the tailor, who found the cousin, who found the groom. Barasa was trying on his uncle's brown suit and crying a little.",
		"The wedding car broke down on Saturday, so Barasa phoned the only driver he trusts. Fourteen bridesmaids, one matatu, full volume.",
		"The photos have come. Your matatu is in every one of them. The couple sent your share of the cake, and an envelope."]},
	"keyboard": {"what": "A church keyboard", "found": "Wrapped in a blanket. A sticker says \"Property of the choir. GOD IS WATCHING\".", "cost": 200, "keep": 3000, "reward": 800, "rep": 5, "story": [
		"The choir had been singing without it for a week. The pastor said the neighbours had noticed.",
		"Half the choir boarded this morning and practised all the way. The passengers joined in. Somebody clapped in the wrong place.",
		"On Sunday the pastor prayed for your brakes, by name. The collection was small but warm, and the choir only rides with you."]},
	"boots": {"what": "Football boots", "found": "Old, mended twice, size 6. \"WAFULA 10\" is written inside in biro.", "cost": 50, "keep": 400, "reward": 700, "rep": 4, "story": [
		"Wafula had played in his brother's gumboots. He still scored. He put on his own boots without a word and hugged your side mirror.",
		"The team needs a lift to the county final and has 212 shillings, mostly in coins. You drove them. They sang about you, badly.",
		"They won, 3 to 2. Wafula scored twice, and a coach from a big club was watching. He says his first pay is for new boots, and lunch for you."]},
}

var found := ""               # waiting for the player to decide
var story := ""               # the thing whose story is being told
var beat := 0                 # how many parts of it have been told
var told := ""                # the latest part, until the next trip
var seen: Array = []          # things already found
var stories := 0              # told to the end
var next := ""                # tests: what turns up next


## After each trip with passengers. Returns {line, money, rep}: what to tell the player and what it brings.
func after_trip(carried: int, rng: RandomNumberGenerator) -> Dictionary:
	told = ""
	if story != "":
		var t: Dictionary = THINGS[story]
		told = t.story[beat]
		beat += 1
		if beat < t.story.size():
			return {"line": told, "money": 0, "rep": 0}
		story = ""
		beat = 0
		stories += 1
		return {"line": told, "money": t.reward, "rep": t.rep}
	if carried == 0 or found != "" or (next == "" and rng.randf() >= CHANCE):
		return {}
	var left := THINGS.keys().filter(func(id: String) -> bool: return not id in seen)
	if left.is_empty():
		seen.clear()
		left = THINGS.keys()
	found = next if next != "" else left[rng.randi() % left.size()]
	next = ""
	seen.append(found)
	return {"line": "Someone left something behind: %s." % THINGS[found].what.to_lower(), "money": 0, "rep": 0}


## The first part is told at once, the others after the next trips.
func take_back() -> void:
	story = found
	told = THINGS[found].story[0]
	beat = 1
	found = ""


func keep() -> void:
	found = ""


func save() -> Dictionary:
	return {"found": found, "story": story, "beat": beat, "told": told, "seen": seen, "stories": stories}


func restore(data: Variant) -> void:
	found = ""
	story = ""
	beat = 0
	told = ""
	seen = []
	stories = 0
	if not data is Dictionary:
		return
	found = data.found if THINGS.has(data.get("found")) else ""
	story = data.story if THINGS.has(data.get("story")) else ""
	if story != "" and data.get("beat") is float:
		beat = clampi(int(data.beat), 1, THINGS[story].story.size() - 1)
	told = data.told if data.get("told") is String else ""
	if data.get("seen") is Array:
		seen = data.seen.filter(func(id: Variant) -> bool: return THINGS.has(id))
	stories = maxi(0, int(data.stories)) if data.get("stories") is float else 0
