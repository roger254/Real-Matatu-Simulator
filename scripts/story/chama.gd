class_name Chama
extends RefCounted
## The savings group. Four people put in the same amount each round, and one of them takes the whole pot.
## After four rounds everyone has had it once. Missing your payment costs trust, and trust opens bigger pots.

const MEMBERS := ["You", "Kevo", "Shiro", "Mama Njeri"]
const ROUND := 3             # trips and shifts in a round
const FIRST := 5             # trips and shifts before they ask you
# [what each one puts in, trust needed]
const STAKES := [[100, 0], [300, 3], [1000, 4], [3000, 5]]
const START_TRUST := 2
const MOST_TRUST := 5
const SHARE := 0.1           # of one pot, from the group's fines box, for never missing

var on := false
var stake := 0
var order: Array = [0, 1, 2, 3]
var turn := 0
var left := ROUND
var paid := false
var missed := false          # during this time round
var owed := 0
var trust := START_TRUST
var circles := 0             # finished without missing
var _rng := RandomNumberGenerator.new()


func open(c: Career) -> bool:
	return Story.work_done(c) >= FIRST


func pot() -> int:
	return stake * MEMBERS.size()


func bill() -> int:
	return stake + owed


## A payment is waiting for you.
func due() -> bool:
	return on and not paid


func why_not(c: Career, amount: int, needs: int) -> String:
	if owed > 0:
		return "Settle what you owe first"
	if trust < needs:
		return "Needs trust %d" % needs
	return "" if c.money >= amount else "Not enough money"


func join(c: Career, amount: int) -> bool:
	for s: Array in STAKES:
		if s[0] == amount and not on and why_not(c, amount, s[1]) == "":
			on = true
			stake = amount
			order = [0, 1, 2, 3]
			for i in range(3, 0, -1):
				var j := _rng.randi_range(0, i)
				var x: int = order[i]
				order[i] = order[j]
				order[j] = x
			turn = 0
			left = ROUND
			paid = false
			missed = false
			c._done()
			return true
	return false


func pay(c: Career) -> bool:
	if not due() or not c._spend(bill()):
		return false
	paid = true
	owed = 0
	c._done()
	return true


## What is still owed after the last round.
func settle(c: Career) -> bool:
	if on or owed <= 0 or not c._spend(owed):
		return false
	owed = 0
	c._done()
	return true


func after_work(c: Career, told: Array[String]) -> void:
	if not on:
		return
	left -= 1
	if left > 0:
		return
	if not paid:
		owed += stake
		missed = true
		trust = maxi(0, trust - 1)
		c.news.append("You missed the chama. Shiro covered KSh %d for you, and trust fell." % stake)
	if order[turn] == 0:
		# Whatever you owe comes out of the pot.
		var take := maxi(0, pot() - owed)
		owed = maxi(0, owed - pot())
		c.money += take
		told.append("Your turn in the chama: + KSh %s" % Career.cash(take))
	turn += 1
	left = ROUND
	paid = false
	if turn < order.size():
		return
	on = false
	if not missed:
		circles += 1
		trust = mini(MOST_TRUST, trust + 1)
		c.money += int(pot() * SHARE)
		c.news.append("The chama finished and you never missed. You get KSh %d from the fines box, more trust, and %d minutes of double XP." % [int(pot() * SHARE), Boost.CHAMA])
		c.story.boost.add(Boost.CHAMA)
	else:
		c.news.append("The chama finished its rounds. Pay every round next time and trust grows.")


func save() -> Dictionary:
	return {"on": on, "stake": stake, "order": order, "turn": turn, "left": left, "paid": paid, "missed": missed, "owed": owed, "trust": trust, "circles": circles}


func restore(data: Variant) -> void:
	stake = Story.number(data, "stake", 0)
	on = Story.flag(data, "on") and STAKES.any(func(s: Array) -> bool: return s[0] == stake)
	turn = Story.number(data, "turn", 0, 0, 3)
	left = Story.number(data, "left", ROUND, 1, ROUND)
	paid = Story.flag(data, "paid")
	missed = Story.flag(data, "missed")
	owed = Story.number(data, "owed", 0)
	trust = Story.number(data, "trust", START_TRUST, 0, MOST_TRUST)
	circles = Story.number(data, "circles", 0)
	order = [0, 1, 2, 3]
	var list: Variant = data.get("order") if data is Dictionary else null
	if list is Array:
		var whole: Array = list.filter(func(x: Variant) -> bool: return x is float).map(func(x: float) -> int: return int(x))
		var sorted := whole.duplicate()
		sorted.sort()
		if sorted == [0, 1, 2, 3]:
			order = whole
