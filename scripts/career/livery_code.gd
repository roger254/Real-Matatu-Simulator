class_name LiveryCode
extends RefCounted
## A design as a short text that a friend can type in. It only names parts and colours of the game, never words of its own.

const LETTERS := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"      # no 0, 1, I or O
## One letter for each of these, in this order. New ones go at the end, and new options at the end of their list in Workshop,
## so that old codes keep working.
const ORDER := ["paint", "finish", "graphic", "accent", "third", "rims", "rim_colour", "callipers", "front", "rear", "roof", "skirts", "flaps", "lamps", "under", "strips",
	"exhaust", "slogan", "word_colour", "covers", "board", "grip_cover", "mirror", "toy", "cabin_glow", "horn"]


static func _options(slot: String) -> Array:
	return ["original"] + Workshop.COLOURS.keys() if Workshop.COLOUR_SLOTS.has(slot) else Workshop.SLOTS[slot][3].keys()


static func write(fit: Dictionary) -> String:
	var out := ""
	for slot: String in ORDER:
		out += LETTERS[maxi(0, _options(slot).find(fit[slot]))]
	# What is still as it came at the end is left out.
	while out.length() > 1 and fit[ORDER[out.length() - 1]] == Workshop.first(ORDER[out.length() - 1]):
		out = out.left(-1)
	out += _sum(out)
	var parts: Array[String] = []
	for i in range(0, out.length(), 4):
		parts.append(out.substr(i, 4))
	return "-".join(parts)


## Two letters that catch typing mistakes.
static func _sum(code: String) -> String:
	var n := 7
	for i in code.length():
		n = (n * 37 + LETTERS.find(code[i]) + i) % 1021
	return LETTERS[n / 32] + LETTERS[n % 32]


## The design in a code, {slot: option}, or nothing when it is not a code.
static func read(text: String) -> Dictionary:
	var code := ""
	for ch in text.to_upper().replace("0", "O").replace("1", "I"):
		if LETTERS.contains(ch):
			code += ch
		elif not ch in "- \t\n":
			return {}
	if code.length() < 3 or code.length() > ORDER.size() + 2 or _sum(code.left(-2)) != code.right(2):
		return {}
	var out := {}
	for i in ORDER.size():
		var slot: String = ORDER[i]
		var id := Workshop.first(slot)
		if i < code.length() - 2:
			var all := _options(slot)
			var n := LETTERS.find(code[i])
			if n >= all.size():
				return {}
			id = all[n]
		out[slot] = id
	return out


## Leaves out what does not fit this car or has not been earned.
static func for_car(design: Dictionary, car: Dictionary, workshop: Workshop) -> Dictionary:
	var out := {}
	var now := workshop.fit(car)
	for slot: String in design:
		var id: String = design[slot]
		if now[slot] != id and Workshop.fits(slot, id, car.id) and (not Workshop.COLOUR_SLOTS.has(slot) or workshop.open_colour(id)):
			out[slot] = id
	return out
