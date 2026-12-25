class_name Family
extends RefCounted
## Money sent home. Mum tells you what it is for and what it changed. Every finished plan makes you drive with
## a lighter heart, and passengers feel it: a little more in tips, for good. Not sending costs nothing.

const TIPS := 0.03           # for each finished plan
const FIRST_CALL := 2        # trips and shifts before Mum rings
const AMOUNTS := [200, 1000, 5000, 20000]
# [plan, cost, Mum asks, Mum when half is there, what changed]
const PLANS := [
	["Neema's school fees", 1000, "Your sister Neema is back home. The school wants the fee balance. Anything you can send helps us.",
		"The bursar smiled at me today. Just a little more and Neema goes back.", "Neema is back in class. She ran the whole way."],
	["A roof that doesn't leak", 3000, "The long rains found every hole in our roof. We sleep between the buckets.",
		"The iron sheets are here, shining behind the house. Now the nails and the fundi.", "It rained all night and we heard nothing but the rain. New roof!"],
	["A water tank", 8000, "Neema walks to the river before school. A tank by the house would give her that hour.",
		"The stand for the tank is built. Neighbours come to look at it.", "The tank is full. Neema sleeps until six now."],
	["A dairy cow", 15000, "Mzee Barasa is selling a good milk cow. I told him my child drives in Nairobi.",
		"He is keeping the cow for us. I already know what to call her.", "Her name is Malaika. Ten litres this morning!"],
	["Solar lights", 30000, "Neema reads by a paraffin lamp and coughs. They are putting solar on the houses here.",
		"The wires are in. Neema has chosen where the reading lamp goes.", "We have light! The whole ridge can see our house."],
	["Mum's own shop", 60000, "I have sold my milk by the road long enough. There is an empty shop at the market.",
		"The shelves are up and painted blue. I practise my handwriting for the sign.", "The sign says Mama Dereva General Shop. That is you, dereva."],
	["Neema's nursing college", 120000, "Neema got her letter. Nursing, in Nairobi! I have read it to everybody twice.",
		"The first year is paid. She has bought white shoes.", "Neema graduated today. She says her first patient rides free with you."],
]

var step := 0                # the plan being paid for
var saved := 0               # sent towards it so far
var sent := 0                # all of it, ever
var read := -1               # the latest plan Mum has told you about


func finished() -> bool:
	return step >= PLANS.size()


func plan() -> Array:
	return PLANS[mini(step, PLANS.size() - 1)]


func bonus() -> float:
	return TIPS * step


func open(c: Career) -> bool:
	return Story.work_done(c) >= FIRST_CALL


## Mum has something new to say.
func calling(c: Career) -> bool:
	return open(c) and read < step


func message() -> String:
	if finished():
		return "We lack nothing here. Come home and eat, the door is open."
	return plan()[3] if saved * 2 >= plan()[1] else plan()[2]


## Minutes of double XP that sending this much brings. A plan brings the same however it is split.
func minutes(amount: int) -> int:
	if finished():
		return 0
	var cost: int = plan()[1]
	return Boost.MUM * mini(saved + amount, cost) / cost - Boost.MUM * saved / cost


## Money left over from one plan never leaves your pocket.
func send(c: Career, amount: int) -> int:
	if finished():
		return 0
	var n := mini(amount, plan()[1] - saved)
	if n <= 0 or not c._spend(n):
		return 0
	c.story.boost.add(minutes(n))
	saved += n
	sent += n
	if saved >= plan()[1]:
		step += 1
		saved = 0
	c._done()
	return n


func save() -> Dictionary:
	return {"step": step, "saved": saved, "sent": sent, "read": read}


func restore(data: Variant) -> void:
	step = Story.number(data, "step", 0, 0, PLANS.size())
	saved = 0 if finished() else Story.number(data, "saved", 0, 0, plan()[1] - 1)
	sent = Story.number(data, "sent", 0)
	read = Story.number(data, "read", -1, -1, PLANS.size())
