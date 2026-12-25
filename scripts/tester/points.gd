extends RefCounted
## Points in the career a tester can start from. To add one: a line in ALL and its branch in make().

# id -> [name, about]
const ALL := {
	"new": ["Brand new, with the opening", "The dream of driving Dhahabu, then Otis's couch."],
	"conductor": ["Conductor, first day", "The opening is skipped. No money and no licence."],
	"licence": ["Ready for the licence", "Six shifts done and enough saved for the test."],
	"driver": ["Hired driver", "A few trips in the owner's matatu. Level 2."],
	"nearly": ["About to buy the first matatu", "The deposit is saved and the SACCO trusts you."],
	"owner": ["First owner", "Your own 14-seater, still on a loan. Level 4, Rongai is open."],
	"fleet": ["Fleet owner", "Four matatus with crews, a yard, a flat and two businesses. Level 8, every route is open."],
	"boss": ["Transport boss", "Six matatus, full crews and a manager. Two roads won and ready for another city."],
	"all": ["Everything", "Every vehicle, home, garage and business, and KSh 2,000,000."],
}


## Fills an empty career.
static func make(c: Career, id: String) -> void:
	c.last_seen = int(Time.get_unix_time_from_system())
	if id == "new":
		return
	c.opened = true
	if id == "conductor":
		return
	c.journey.learn_all()        # Otis explains only in the first two points, and in scenes that ask for it
	c.shifts = 6
	c.money = Career.LICENCE_COST + 100
	c.standing.xp = 6 * Standing.SHIFT_XP
	if id == "licence":
		return
	c.licensed = true
	c.stage = "driver"
	c.trips = 4
	c.trust = 2
	c.money = 2500
	_known(c, 2, 40)
	if id == "driver":
		return
	c.trips = 12
	c.trust = Career.TRUST_NEEDED
	c.money = 12000
	_known(c, 3, 48)
	if id == "nearly":
		return
	c.buy_car(CarData.FIRST, true)
	c.trips = 20
	c.money = 6000
	_known(c, 4, 55)
	if id == "owner":
		return
	c.trips = 80
	c.home = 2
	c.garages = ["lockup", "yard"]
	c.property = ["kiosk", "money_shop"]
	for car: String in ["nyota", CarData.FIRST, CarData.FIRST]:
		own(c, car, true)
	c.active = c.cars[0].uid
	c.cars[0].loan = 0
	for i in 3:
		c.new_hopefuls()
		for p: Dictionary in c.hopefuls.duplicate():
			if p.role == "driver" or c.staff.size() % 2 == 1:
				c.hire(p.uid)
				break
	c.waiting_money = 3400
	c.money = 60000
	_known(c, 8, 80)
	if id == "fleet":
		return
	c.garages = Career.GARAGES.keys()
	for i in 2:
		own(c, CarData.FIRST, true)
	c.active = c.cars[0].uid
	c.staff.clear()
	for i in range(1, c.cars.size()):
		worker(c, "driver", c.cars[i].uid)
		worker(c, "conductor", c.cars[i].uid)
	worker(c, "manager", -1, {"skill": 5, "ask": 430, "wage": 430})
	c.empire.newcomer.state = "done"
	c.empire.turf.share = {"kasarani": 66.0, "rongai": 61.0, "limuru": 20.0, "magadi": 6.0}
	c.empire.turf.won = ["kasarani", "rongai"]
	c.empire.board.after_round(c)
	c.money = 150000
	if id == "boss":
		return
	c.home = Career.HOMES.size() - 1
	c.garages = Career.GARAGES.keys()
	c.property = Career.PROPERTY.keys()
	for car: String in CarData.CARS:
		own(c, car)
		if CarData.CARS[car].hidden:
			c.found.append(car)
	c.active = c.cars[0].uid
	c.money = 2000000
	_known(c, 10, 95)


static func _known(c: Career, level: int, rep: int) -> void:
	c.standing.xp = maxi(c.standing.xp, Standing.xp_for(level))
	c.standing.rep = rep
	c.standing.days = c.trips / 2


## Someone who works for the player.
static func worker(c: Career, role: String, car: int, more := {}) -> Dictionary:
	var ask := 330 if role == "driver" else 210
	var p := {"uid": c.next_uid, "name": Career.NAMES[c.staff.size() % Career.NAMES.size()], "role": role, "skill": 3, "habit": Career.HABITS.keys()[c.staff.size() % 4], "ask": ask, "wage": ask,
		"mood": 75.0, "car": car, "done": 5, "lessons": 0}
	p.merge(more, true)
	c.next_uid += 1
	c.staff.append(p)
	return p


## Puts a vehicle in the garage and makes it the one you drive.
static func own(c: Career, id: String, another := false) -> void:
	for car in c.cars:
		if car.id == id and not another:
			c.active = car.uid
			return
	c.licensed = true
	c.stage = "owner"
	c.active = c._add_car(id, 10.0).uid
