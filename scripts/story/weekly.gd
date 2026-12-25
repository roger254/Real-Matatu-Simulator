class_name Weekly
extends RefCounted
## One challenge a week, worked out from the date alone, so every phone in the world gets the same one without a server.
## Always on the road to Kasarani with 14 seats or fewer, so friends can compare fairly. The best trip counts, as often as you like.

const DAY := 86400
const NAIROBI := 3 * 3600    # weeks turn at midnight in Nairobi, for everybody
const MOST_SEATS := 14
const PAY := [300, 600, 1200]
# [name, what to do, unit, one star, two stars, three stars]
const CHALLENGES := [
	["Eggs on board", "Drive so gently that nothing breaks. Your comfort is your score.", "% comfort", 85, 93, 99],
	["Full house", "Carry as many different people as you can.", " people", 22, 26, 30],
	["Quick and legal", "600 points, less one for every second. A single fine makes it nothing.", " points", 300, 340, 365],
	["Service with a smile", "Collect the most tips, in shillings, before your home or upgrades add to them.", " in tips", 180, 240, 280],
	["The whole package", "Comfort, plus 10 for each stage on time and 2 for each passenger. A fine takes 50.", " points", 140, 170, 192],
]
const WHEN := ["", " Only on the way out of town.", " Only on the evening trip back."]

var week := 0
var best := 0
var stars := 0               # this week
var total := 0               # stars ever won
var tries := 0


static func number(unix: int) -> int:
	return (unix + NAIROBI + 3 * DAY) / (7 * DAY)      # 1 January 1970 was a Thursday, and weeks begin on Monday


static func days_left(unix: int) -> int:
	return 7 - ((unix + NAIROBI) / DAY + 3) % 7


static func challenge(n: int) -> Array:
	return CHALLENGES[n % CHALLENGES.size()]


## 0 both ways, 1 out of town, 2 back to town. It changes when all the challenges have had their turn.
static func direction(n: int) -> int:
	return (n / CHALLENGES.size() + n % CHALLENGES.size()) % 3


static func about(n: int) -> String:
	return challenge(n)[1] + WHEN[direction(n)]


## A new week starts from nothing. Won stars stay won.
func turn_page() -> void:
	var now := number(Story.now())
	if now != week:
		week = now
		best = 0
		stars = 0
		tries = 0


static func score(n: int, w: Dictionary) -> int:
	match n % CHALLENGES.size():
		0: return int(w.comfort)
		1: return w.carried
		2: return maxi(0, 600 - int(w.time)) if w.clean else 0
		3: return w.tips
	return maxi(0, int(w.comfort) + 10 * w.stages_on_time + 2 * w.carried - 50 * int(w.fined))


static func counts(n: int, w: Dictionary) -> bool:
	var way := direction(n)
	return w.kind == "trip" and w.carried > 0 and w.route == Route.FIRST and w.seats <= MOST_SEATS and (way == 0 or w.evening == (way == 2))


static func stars_for(n: int, points: int) -> int:
	var out := 0
	for i in 3:
		out += int(points >= challenge(n)[3 + i])
	return out


## Returns what new stars pay.
func after_work(w: Dictionary, told: Array[String]) -> int:
	turn_page()
	if not counts(week, w):
		return 0
	tries += 1
	var points := score(week, w)
	if points <= best:
		return 0
	best = points
	var pay := 0
	for i in range(stars, stars_for(week, best)):
		pay += PAY[i]
		stars += 1
		total += 1
	told.append("Weekly challenge: %d%s, your best so far" % [best, challenge(week)[2]])
	return pay


func share_text() -> String:
	return "Real Matatu Simulator, week %d\n%s: %d%s %s\nSame challenge on every phone. Can you beat me?" % [week, challenge(week)[0], best, challenge(week)[2], "★".repeat(stars) + "☆".repeat(3 - stars)]


func save() -> Dictionary:
	return {"week": week, "best": best, "stars": stars, "total": total, "tries": tries}


func restore(data: Variant) -> void:
	week = Story.number(data, "week", 0)
	best = Story.number(data, "best", 0, 0, 100000)
	stars = Story.number(data, "stars", 0, 0, 3)
	total = Story.number(data, "total", 0)
	tries = Story.number(data, "tries", 0)
