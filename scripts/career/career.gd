class_name Career
extends RefCounted
## The player's life and business: money, job, cars, staff, property and driving record.
## Rules only, no drawing. All prices are game shillings, tuned here.

signal changed

const PATH := "user://save.json"
const VERSION := 2

const CONDUCTOR_PAY := 200
const LICENCE_COST := 1600
const TRUST_NEEDED := 5
const KNOWN_AFTER := 20       # trips after which Otis speaks for you, however they went
const DEPOSIT_SHARE := 0.4
const LOAN_TRIPS := 50
const MAX_LOANS := 3
const LATE_FEE := 50
const FUEL := 300
const SACCO_FEE := 150
const REPAIR_PER_POINT := 50
const FIRST_REPAIR := 0.5      # the first full repair costs this share, so a rough start is no dead end
const DAMAGE_SHARE := 15
# For each passenger too many who rides the whole way: more fuel, as a share, and more wear, in percent.
const HEAVY_FUEL := 0.05
const HEAVY_WEAR := 0.7
const HOLD_LIMIT := 6
const MAX_LEVEL := 3

# id -> [name, first price, what one level does]
const UPGRADES := {
	"engine": ["Engine", 3000, "Pulls away harder and climbs to a higher top speed"],
	"brakes": ["Brakes", 2000, "Stops in a shorter distance"],
	"tyres": ["Tyres", 2000, "Holds the road better in bends"],
	"suspension": ["Suspension", 2500, "Passengers feel bumps and braking less"],
	"saver": ["Fuel saving", 2500, "Burns 10% less fuel"],
	"seats": ["Seats and Wi-Fi", 3000, "Happy passengers tip 25% more"],
	"sound": ["Sound and lights", 3000, "One more passenger waits for you at every stage"],
}

# id -> [name, price, places for cars]
const GARAGES := {
	"lockup": ["Eastleigh lock-up", 8000, 2],
	"yard": ["Ruaraka yard", 22000, 4],
	"depot": ["Thika Road depot", 60000, 8],
	"service": ["Service garage", 160000, 6],
}
# In order. [name, price, car places, tip bonus, about]
const HOMES := [
	["Otis's couch", 0, 0, 0.0, "Free, and you get what you pay for."],
	["Bedsitter in Roysambu", 6000, 0, 0.1, "Your own door key. You drive rested: tips +10%."],
	["Flat in Pangani", 28000, 1, 0.2, "Two bedrooms and a parking place. Tips +20%."],
	["House in Kasarani", 90000, 3, 0.3, "A gate, a garden and parking for three cars. Tips +30%."],
	["Villa with a show yard", 240000, 5, 0.4, "Parking for five. Tips +40%. People pay to see the hidden cars you have restored."],
]
# id -> [name, price, income per trip, about]. Estate works out the income of the large ones.
const PROPERTY := {
	"kiosk": ["Stage kiosk", 9000, 110, "Sodas, airtime and mandazi for waiting passengers."],
	"money_shop": ["Mobile money shop", 18000, 230, "A busy counter near the stage."],
	"car_wash": ["Car wash", 32000, 380, "Also cuts your repair bills by 20%."],
	"flats": ["Bedsitter block", 95000, 1250, "Ten rooms, ten tenants, one caretaker."],
	"station": ["Petrol station", 280000, 0, "Your name on the sign, and half price fuel for you and your crews."],
	"sacco": ["SACCO office", 450000, 0, "Your own SACCO: no fees for you and your crews, and your roads never slip back."],
}

const NAMES := ["Achieng", "Barasa", "Chebet", "Dennis", "Esther", "Farah", "Grace", "Hassan", "Irungu", "Jebet", "Kamau",
	"Leshan", "Moraa", "Njeri", "Odhiambo", "Patience", "Rotich", "Syombua", "Tito", "Wafula", "Wanjiku", "Zawadi"]
# id -> [label, about, fare factor, wear factor, chance of a fine on each trip]
const HABITS := {
	"fast": ["In a hurry", "Earns more, breaks more, gets fined", 1.15, 2.0, 0.15],
	"careful": ["Careful", "Easy on the vehicle", 0.95, 0.6, 0.01],
	"friendly": ["Friendly", "Passengers come back", 1.08, 1.0, 0.04],
	"early": ["Early bird", "First at the stage", 1.05, 1.0, 0.04],
}

const STAGES := ["conductor", "driver", "owner"]

static var slot := PATH      # which career main opens; the tester menu has one of its own
static var test_path := ""   # tests set this, so they never touch a real save

var path := PATH
var rng := RandomNumberGenerator.new()

var money := 0
var standing := Standing.new()     # reputation, level and the plan for the day
var story := Story.new()             # jobs from the crew, home, savings group and the rest
var empire := Empire.new()           # skills, promotions and the business around the fleet
var workshop := Workshop.new()     # parts fitted to each car
var fans := Fans.new()             # who follows each car
var logbook := Logbook.new()       # the life of each car
var nganya := NganyaBuild.new()    # what the artisans built
var picture: OwnPicture            # the player's own picture on each car
var yard := UsedYard.new()         # used matatus and the faults they hide
var roadworthy := Roadworthy.new() # insurance, tyres, lights and belts
var restoring := Restoration.new() # parts the hidden cars still miss
var fares := FareBoard.new()
var comments := Comments.new()
var night := NightShift.new()
var lost := LostFound.new()
var last_shift := {}               # what the latest conductor shift did to it
var trips := 0
var hustle := ""                  # the side job picked for the next trip
var station := "gospel"           # the radio, as it was left
var dream := ""                   # what the player saves for, see Dream
var opened := false               # the opening has been played
var journey := Journey.new()      # the first days, and what Otis has explained
var city := Route.city
var route := Route.FIRST            # where your own car goes
var rongai_trips := 0
var far_trips := {}           # route -> trips, for the routes after Rongai
var any_route := false             # the test driver may go anywhere
var best_comfort := 0
var stage := "conductor"
var shifts := 0
var licensed := false
var trust := 0
var cars: Array[Dictionary] = []    # {uid, id, up, wear, name, paint, loan, pay, missed}
var active := -1                    # uid of the car you drive yourself, -1 for the owner's matatu
var held: Array = []                # hidden cars found while the garages were full
var found: Array = []
var garages: Array = []
var home := 0
var property: Array = []
var staff: Array[Dictionary] = []   # {uid, name, role, skill, habit, ask, wage, mood, car}
var hopefuls: Array[Dictionary] = []
var points := 0
var clean_trips := 0
var suspended := 0                  # conductor shifts left before the licence comes back
var served := 0                     # highest suspension step already served
var record: Array = []              # latest offences: [label, fine]
var waiting_money := 0              # earned by crews and property, not yet collected
var news: Array = []
var next_uid := 1
var repairs := 0                    # full repairs paid for
var last_seen := 0
var roadside := {}                  # what the features in scripts/places/ save, one key each
var fuel_price := 1.0               # today's price against the normal one
var fuel_card := 0.0                # fuel already paid for, in shillings at the normal price


func _init(save_path := PATH) -> void:
	path = save_path if test_path == "" or save_path != PATH else test_path
	picture = OwnPicture.new(path)
	rng.randomize()
	workshop.earned = story.chapters.has_paint
	workshop.art = nganya.art
	workshop.bought = has_good


# ---- Moving up

func is_owner() -> bool:
	return not cars.is_empty()


func can_drive() -> bool:
	return licensed and suspended == 0


func route_open(id: String) -> bool:
	return route_needs(id) == ""


## Empty when the route may be driven, otherwise when it opens. Every route but the first needs your own car.
func route_needs(id: String) -> String:
	var need := Standing.level_needed(id)
	var parts: Array[String] = []
	if standing.level() < need:
		parts.append("at level %d" % need)
	if id != Route.FIRST and not is_owner():
		parts.append("once you own a matatu")
	return ", ".join(parts)


## Only your own car may leave the owner's route.
func route_now() -> String:
	return route if any_route or (route_open(route) and not active_car().is_empty()) else Route.FIRST


## Every route is driven out in the day and back in the evening. The two trips make one day.
func way_back(id: String) -> bool:
	var n: int = far_trips.get(id, 0)
	if id == "rongai":
		n = rongai_trips
	elif id == Route.FIRST:
		n = trips - rongai_trips
		for other: String in far_trips:
			n -= far_trips[other]
	return n % 2 == 1


## The route is chosen in the morning and kept until you are back in town.
func pick_route(id: String) -> void:
	if id in Route.ALL and route_open(id) and not way_back(route_now()):
		route = id
		_done()


func pick_fare(level: int) -> void:
	fares.level = clampi(level, 0, FareBoard.LEVELS.size() - 1)
	_done()


func pick_riders(anyone: bool) -> void:
	standing.anyone = anyone
	_done()


## Takes back what a passenger left behind. A story starts.
func return_lost() -> bool:
	if lost.found == "" or not _spend(LostFound.THINGS[lost.found].cost):
		return false
	lost.take_back()
	standing._move(LostFound.THANKS)
	story.boost.add(Boost.LOST)
	_done()
	return true


func keep_lost() -> void:
	if lost.found == "":
		return
	money += LostFound.THINGS[lost.found].keep
	lost.keep()
	standing._move(-LostFound.SHAME)
	_done()


## What a trip burns, at the normal price.
func fuel_need(car: Dictionary) -> float:
	return fuel_cost(car) * Route.ALL[route_now()].fuel


func trip_fuel(car: Dictionary) -> int:
	return int(maxf(0.0, fuel_need(car) - fuel_card) * fuel_price * Estate.fuel(self) / 10.0) * 10


## The dream was pinned or changed.
func pinned() -> void:
	_done()


## A trip was left halfway: no pay, but the fines, the points and the knocks stay.
func leave_trip(offences: Array, fine: int, wear: float, uid: int) -> void:
	money = maxi(0, money - fine)
	var car := car_by(uid)
	if not car.is_empty():
		car.wear = minf(100.0, car.wear + wear)
	if not offences.is_empty():
		_add_points(offences)
	news.append("You left a trip halfway, so nobody paid." + (" The fines came to KSh %s." % cash(fine) if fine > 0 else ""))
	_done()


## Fuel for a free roam, by distance. The owner pays for the owner's matatu, which also does the driving tests.
func roam_fuel(metres: float) -> int:
	if active_car().is_empty():
		return 0
	return int(ceilf(fuel_cost(active_car()) * fuel_price * Estate.fuel(self) * metres / 2300.0 / 10.0)) * 10


## Pays for a free roam. It does not move the day on or count as a trip.
func finish_roam(r: Roam) -> Dictionary:
	var car := active_car()
	var fuel := roam_fuel(r.metres)
	if not car.is_empty():
		car.wear = minf(100.0, car.wear + r.metres / 2300.0 * 2.0 + r.knocks * 2.0 + r.damage)
		logbook.drive(car.uid, r.metres)
	money = maxi(0, money - fuel - r.fines)
	if not r.offences.is_empty():
		_add_points(r.offences)
	_done()
	return {"km": r.metres / 1000.0, "fuel": fuel, "fines": r.fines}


func finish_shift(accuracy: float, extra: int, right := 0, fined := false, boosted := false) -> int:
	var pay := CONDUCTOR_PAY + int(round(clampf(accuracy, 0.0, 1.0) * 10.0)) * 10 + extra
	money = maxi(0, money + pay)
	shifts += 1
	last_shift = standing.after_shift(accuracy, fined, boosted)
	if suspended > 0:
		suspended -= 1
		if suspended == 0:
			news.append("Your licence is back. Drive safely.")
	story.after_shift(self, accuracy, right)
	_round()
	return pay


func pay_for_licence() -> bool:
	if licensed or not _spend(Journey.licence_price(self)):
		return false
	licensed = true
	stage = "driver"
	_done()
	return true


## One trip driven by the player. Returns the lines of the bill and the final sum.
func finish_trip(r: Dictionary) -> Dictionary:
	var at_night: bool = r.get("night", false)
	if way_back(route_now()):
		standing.days += 1
	var moved := standing.after_trip(r)
	fares.after_trip(r)
	var said := comments.after_trip(r, rng)
	# A night shift comes between two days: it moves neither the day nor the way back.
	if at_night:
		night.after(standing.days)
	else:
		trips += 1
	if at_night:
		pass
	elif route_now() == "rongai":
		rongai_trips += 1
	elif route_now() != Route.FIRST:
		far_trips[route_now()] = far_trips.get(route_now(), 0) + 1
	best_comfort = maxi(best_comfort, int(r.comfort))
	# What people pay to stand is not in the owner's count, so it is yours whether the target is met or not.
	var standing_fares: int = r.get("standing_fares", 0)
	var bill: Array = [["Fares collected", int(r.fares) - standing_fares]]
	var net := int(r.fares) - standing_fares
	var tips := int(round(r.tips * tip_factor()))
	var car := active_car()
	if car.is_empty():
		bill.append(["Owner's target", -int(r.target)])
		net = maxi(0, net - int(r.target))
		if r.fares - standing_fares >= r.target and r.comfort >= 70.0 and r.fines == 0:
			trust = mini(trust + 1, 99)
		elif r.fines > 0:
			trust = maxi(trust - 1, 0)
		if trips >= KNOWN_AFTER and trust < TRUST_NEEDED:
			trust = TRUST_NEEDED
			news.append("Otis: \"%d trips and still here. I told the SACCO you are one of us. They will let you buy a matatu.\"" % KNOWN_AFTER)
	else:
		var fuel := trip_fuel(car)
		bill.append(["Fuel", -fuel])
		var more := int(fuel * HEAVY_FUEL * r.get("strain", 0.0) / 10.0) * 10
		if more > 0:
			bill.append(["More fuel for the heavy load", -more])
		fuel += more
		net -= fuel
		if is_psv(car) and Estate.fee(self) > 0:
			bill.append(["SACCO fee", -Estate.fee(self)])
			net -= Estate.fee(self)
		car.wear = minf(100.0, car.wear + (3.0 + r.get("knocks", 0) * 2.0 + r.get("strain", 0.0) * HEAVY_WEAR) * empire.skills.wear())
	if standing_fares > 0:
		bill.append(["Standing passengers", standing_fares])
		net += standing_fares
	# Potholes hidden by rain. Your own car needs a repair; for Otis's boss you pay a share at once.
	var harm := float(r.get("damage", 0.0))
	if harm > 0.0 and car.is_empty():
		bill.append(["Pothole damage", -int(harm * DAMAGE_SHARE)])
		net -= int(harm * DAMAGE_SHARE)
	elif harm > 0.0:
		car.wear = minf(100.0, car.wear + harm)
		news.append("Potholes under the water damaged %s: %d%% more wear. A repair puts it right." % [title(car), ceili(harm)])
	bill.append(["Tips", tips])
	net += tips
	bill.append(["On-time pay, %d of %d stages" % [r.get("stages_on_time", 0), r.get("stages", 0)], int(r.get("on_time", 0))])
	net += int(r.get("on_time", 0))
	for line: Array in story.after_trip(self, r):
		bill.append(line)
		net += int(line[1])
	if not car.is_empty() and is_psv(car):
		empire.after_trip(self, r, route_now())
	for e: Array in r.get("extra", []):
		bill.append([e[0], int(e[1])])
		net += int(e[1])
	if r.fines > 0:
		bill.append(["Fines", -int(r.fines)])
		net -= int(r.fines)
	for extra: Array in [["Tea to stay awake", r.get("tea", 0)], ["Cleaning the seats", r.get("cleaning", 0)]]:
		if extra[1] > 0:
			bill.append([extra[0], -int(extra[1])])
			net -= int(extra[1])
	if not car.is_empty() and car.loan > 0:
		var due := _pay_loan(car, money + net)
		bill.append(["Loan repayment", -due])
		net -= due
	money = maxi(0, money + net)
	fans.said = null
	if not car.is_empty():
		roadworthy.after_trip(car, r)
		logbook.after_trip(car, r, route_now(), int(info(car).seats), harm)
		if is_psv(car):
			fans.after_trip(car.uid, workshop.fit(car), r, nganya.stars(car.uid))
	news.append_array(nganya.after_trip(self))
	news.append_array(yard.after_trip(self))
	var left := lost.after_trip(r.get("carried", 0), rng)
	money += left.get("money", 0)
	standing._move(left.get("rep", 0))
	_add_points(r.get("offences", []))
	_round()
	return {"bill": bill, "net": net, "standing": moved, "comment": said, "lost": left}


func tip_factor() -> float:
	var f: float = 1.0 + HOMES[home][3] + story.tip_bonus()
	var car := active_car()
	if not car.is_empty():
		f += 0.25 * level(car, "seats")
	return f


# ---- Driving record. The 10, 14 and 20 point steps follow section 117A of Kenya's Traffic Act.

const SUSPENSIONS := [[20, 10, "two years"], [14, 6, "one year"], [10, 3, "six months"]]

func _add_points(offences: Array) -> void:
	var added := 0
	for o: Dictionary in offences:
		added += int(o.points)
		record.push_front([o.label, int(o.fine)])
	record.resize(mini(record.size(), 12))
	points += added
	if added > 0:
		clean_trips = 0
	else:
		clean_trips += 1
		points = maxi(points - 1, 0)      # so an ordinary driver is not a conductor every few days
		if clean_trips >= 10 and points > 0:
			points = 0
			clean_trips = 0
			news.append("Ten clean trips in a row. Your demerit points are wiped.")
	if points == 0:
		served = 0
	for step: Array in SUSPENSIONS:
		if points >= step[0]:
			if served < step[0]:
				served = step[0]
				suspended = step[1]
				news.append("%d demerit points. Your licence is suspended for %s, which is %d conductor shifts here." % [points, step[2], step[1]])
			break
	if served >= 20:
		points = 0
		served = 0


# ---- Cars

func info(car: Dictionary) -> Dictionary:
	return CarData.CARS[car.id]


func car_by(uid: int) -> Dictionary:
	for c in cars:
		if c.uid == uid:
			return c
	return {}


func active_car() -> Dictionary:
	return car_by(active)


func level(car: Dictionary, what: String) -> int:
	return int(car.up.get(what, 0))


func places() -> int:
	var n: int = 1 + HOMES[home][2]
	for g: String in garages:
		n += GARAGES[g][2]
	return n + (Shop.EXTRA_PLACES if Shop.has(Shop.PASS) else 0)


func has_space() -> bool:
	return cars.size() < places()


func loans() -> int:
	return cars.filter(func(c: Dictionary) -> bool: return c.loan > 0).size()


## What a car costs you. A good reputation takes something off.
func price(id: String) -> int:
	return empire.skills.price(standing.price(CarData.CARS[id].price))


func deposit(id: String) -> int:
	return int(price(id) * DEPOSIT_SHARE)


## Empty when the car can be bought, otherwise the reason it can't.
## What stops you from owning one more car, whatever it costs.
func why_no_car() -> String:
	if not licensed:
		return "Get your licence first"
	if not is_owner() and trust < TRUST_NEEDED:
		return "The SACCO wants %d good trips first (you have %d)" % [TRUST_NEEDED, trust]
	if not has_space():
		return "No parking place left"
	return ""


func why_not_buy(id: String, on_loan: bool) -> String:
	if why_no_car() != "":
		return why_no_car()
	if on_loan and loans() >= MAX_LOANS:
		return "The bank allows %d loans at a time" % MAX_LOANS
	var need: int = deposit(id) if on_loan else price(id)
	if money < need:
		return "You need KSh %s more" % cash(need - money)
	return ""


func buy_car(id: String, on_loan: bool) -> bool:
	if CarData.CARS[id].hidden or why_not_buy(id, on_loan) != "":
		return false
	var cost := price(id)
	var down := deposit(id) if on_loan else cost
	money -= down
	var car := _add_car(id, 25.0)
	car.loan = cost - down
	car.pay = ceili(car.loan / float(LOAN_TRIPS))
	stage = "owner"
	Dream.bought(self)
	_done()
	return true


## Pays for a car from the used-vehicle yard, in cash.
func buy_used(o: Dictionary) -> bool:
	if not o in yard.offers or why_no_car() != "" or not _spend(o.price):
		return false
	var car := _add_car(o.id, o.wear)
	logbook.start(car, o.owners, o.km)
	yard.bought(o, car.uid)
	stage = "owner"
	Dream.bought(self)
	_done()
	return true


## Puts one thing right that the police would fine.
func put_right(uid: int, check: String) -> bool:
	var car := car_by(uid)
	if car.is_empty() or check == "body":
		return false
	for x in roadworthy.list(self, car):
		if x.id == check and x.cost > 0 and _spend(x.cost):
			roadworthy.mend(car, check)
			_done()
			return true
	return false


func fix_fault(uid: int) -> bool:
	var car := car_by(uid)
	if car.is_empty() or yard.fault(uid) == "" or not _spend(UsedYard.fix_cost(car.id, yard.fault(uid))):
		return false
	yard.forget(uid)
	_done()
	return true


## A hidden car joins the garage with parts missing.
func _add_wreck(id: String) -> void:
	var before := active
	restoring.begin(_add_car(id, 40.0))
	if not restoring.whole(cars[-1].uid):
		active = before


func order_part(uid: int, part: String) -> bool:
	var car := car_by(uid)
	if car.is_empty() or not part in restoring.missing(uid) or not _spend(Restoration.order_cost(car.id)):
		return false
	part_found(uid, part)
	return true


func part_found(uid: int, part: String) -> String:
	var text := restoring.fit(self, uid, part)
	if restoring.whole(uid) and text != "":
		news.append(text)
	_done()
	return text


## A matatu that can go out with a crew.
func can_work(car: Dictionary) -> bool:
	return is_psv(car) and restoring.whole(car.uid)


func _add_car(id: String, wear: float) -> Dictionary:
	var car := {"uid": next_uid, "id": id, "up": {}, "wear": wear, "name": "", "paint": "original", "loan": 0, "pay": 0, "missed": 0}
	next_uid += 1
	cars.append(car)
	logbook.start(car)
	if active_car().is_empty() and is_psv(car):
		active = car.uid
	return car


func is_psv(car: Dictionary) -> bool:
	return info(car).get("kind", "psv") == "psv"


func value(car: Dictionary) -> int:
	var v: float = info(car).price * 0.6
	for u: String in car.up:
		for i in level(car, u):
			v += UPGRADES[u][1] * (i + 1) * 0.4
	v += workshop.worth(car) + nganya.worth(car.uid)
	return int(v * (1.0 - car.wear * 0.004) * logbook.share(car.uid) * yard.share(car.uid) * restoring.share(car.uid) / 10.0) * 10


func sell_car(uid: int) -> bool:
	var car := car_by(uid)
	if car.is_empty() or value(car) + money < car.loan:
		return false
	money += value(car) - int(car.loan)
	cars.erase(car)
	workshop.forget(uid)
	fans.forget(uid)
	logbook.forget(uid)
	nganya.forget(uid)
	yard.forget(uid)
	roadworthy.forget(uid)
	restoring.forget(uid)
	picture.forget(uid)
	for p in staff:
		if p.car == uid:
			p.car = -1
	if active == uid:
		active = -1
		for c in cars:
			if can_work(c) and crew(c.uid, "driver").is_empty():
				active = c.uid
				break
	_place_held()
	_done()
	return true


func drive_car(uid: int) -> bool:
	var car := car_by(uid)
	if uid != -1 and (car.is_empty() or not restoring.whole(uid)):
		return false
	# A hired driver steps aside when you want the car yourself.
	for p in staff:
		if p.car == uid and uid != -1 and p.role == "driver":
			p.car = -1
	active = uid
	_done()
	return true


func upgrade_cost(car: Dictionary, what: String) -> int:
	return empire.skills.price(UPGRADES[what][1] * (level(car, what) + 1))


func upgrade(uid: int, what: String) -> bool:
	var car := car_by(uid)
	if car.is_empty() or level(car, what) >= MAX_LEVEL or not _spend(upgrade_cost(car, what)):
		return false
	car.up[what] = level(car, what) + 1
	_done()
	return true


func paint(uid: int, colour: String) -> bool:
	var car := car_by(uid)
	return not car.is_empty() and car.paint != colour and fit_parts(uid, {"paint": colour})


## Buys and fits a set-up from the workshop, {slot: option}, all or nothing.
func fit_parts(uid: int, wanted: Dictionary) -> bool:
	var car := car_by(uid)
	if car.is_empty() or wanted.is_empty():
		return false
	for slot: String in wanted:
		if not Workshop.fits(slot, wanted[slot], car.id) or not workshop.may_use(uid, slot, wanted[slot]):
			return false
	if not _spend(workshop.total(car, wanted)):
		return false
	workshop.put_on(car, wanted)
	_done()
	return true


## Has an artisan start on a car.
func build(uid: int, trade: String, budget: int) -> bool:
	var car := car_by(uid)
	if car.is_empty() or not is_psv(car) or nganya.why_not(uid, trade, budget) != "" or not _spend(NganyaBuild.cost(trade, budget)):
		return false
	nganya.begin(car, trade, budget)
	_done()
	return true


func launch(uid: int) -> bool:
	if not nganya.can_launch(uid) or not _spend(NganyaBuild.LAUNCH_COST):
		return false
	nganya.launch(uid)
	fans.add(uid, 60 * nganya.stars(uid))
	active = uid
	logbook.note(uid, "great", "Launch day: the whole street came")
	_done()
	return true


func rename(uid: int, text: String) -> void:
	var car := car_by(uid)
	if not car.is_empty():
		car.name = text.strip_edges().left(16)
		_done()


func title(car: Dictionary) -> String:
	return car.name if car.name != "" else info(car).name


## What the player's car can do now. Worn cars pull worse, up to a quarter less. set_up is for trying parts out.
func mods(car: Dictionary, set_up := {}) -> Dictionary:
	if car.is_empty():
		return {}
	var tired: float = 1.0 - maxf(0.0, car.wear - 50.0) * 0.005
	var e := _effects(car, set_up)
	return {"top_speed": (1.0 + 0.04 * level(car, "engine")) * tired * (1.0 + e.get("top", 0.0)),
		"accel": (1.0 + 0.08 * level(car, "engine")) * tired * (1.0 + e.get("accel", 0.0)),
		"brake": (1.0 + 0.08 * level(car, "brakes")) * (1.0 + e.get("brake", 0.0)), "grip": (1.0 + 0.07 * level(car, "tyres")) * (1.0 + e.get("grip", 0.0)) * roadworthy.hold(car),
		"dirt": 1.0 + e.get("dirt", 0.0), "wet": 1.0 + e.get("wet", 0.0), "holes": 1.0 + e.get("holes", 0.0)}


func _effects(car: Dictionary, set_up: Dictionary) -> Dictionary:
	return yard.harm(car.uid, Workshop.effects(workshop.fit(car) if set_up.is_empty() else set_up))


func comfort_factor(car: Dictionary, set_up := {}) -> float:
	return 1.0 if car.is_empty() else info(car).comfort * (1.0 + 0.15 * level(car, "suspension")) * (1.0 + _effects(car, set_up).get("comfort", 0.0))


func fuel_cost(car: Dictionary, set_up := {}) -> int:
	return int(FUEL * info(car).fuel * (1.0 - 0.1 * level(car, "saver")) * (1.0 + _effects(car, set_up).get("fuel", 0.0)) / 10.0) * 10


func repair_cost(car: Dictionary) -> int:
	var per := REPAIR_PER_POINT * Estate.repairs(self)
	if repairs == 0:
		per *= FIRST_REPAIR
	return int(ceilf(car.wear) * per)


## Something from the shop: bought there, or earned by driving.
func has_good(id: String) -> bool:
	return Shop.has(id) or (id == Shop.LEGEND and trips >= Shop.LEGEND_TRIPS)


## What an ad gives: money, or a car put right.
func gift(sum: int) -> void:
	money += maxi(0, sum)
	_done()


func mend(uid: int) -> void:
	var car := car_by(uid)
	if not car.is_empty():
		car.wear = 0.0
		_done()


## Mends as much as the player can pay for.
func repair(uid: int) -> bool:
	var car := car_by(uid)
	if car.is_empty() or car.wear <= 0.0 or money <= 0:
		return false
	var full := repair_cost(car)
	var paid := mini(full, money)
	car.wear = 0.0 if paid == full else car.wear * (1.0 - paid / float(full))
	money -= paid
	repairs += int(paid == full)
	_done()
	return true


func broken(car: Dictionary) -> bool:
	return not car.is_empty() and car.wear >= 95.0


func _pay_loan(car: Dictionary, have: int) -> int:
	var due := mini(int(car.pay), int(car.loan))
	if have < due:
		car.missed += 1
		car.loan += LATE_FEE
		news.append("Missed a loan payment on %s. KSh %d late fee added." % [title(car), LATE_FEE])
		return 0
	car.loan -= due
	if car.loan <= 0:
		news.append("%s is fully paid. It is all yours!" % title(car))
	return due


func clear_loan(uid: int) -> bool:
	var car := car_by(uid)
	if car.is_empty() or car.loan <= 0 or not _spend(int(car.loan)):
		return false
	car.loan = 0
	_done()
	return true


## A hidden car was found on the road. Returns the message to show.
func car_found(id: String) -> String:
	if not CarData.CARS.has(id) or id in found:
		return ""
	found.append(id)
	var label: String = CarData.CARS[id].name
	var text := "You found %s! It is in your garage, and it needs parts." % label
	if has_space():
		_add_wreck(id)
	else:
		held.append(id)
		text = "You found %s! Otis keeps it until you have a parking place." % label
	_done()
	return text


func _place_held() -> void:
	while not held.is_empty() and has_space():
		var id: String = held.pop_front()
		_add_wreck(id)
		news.append("%s has moved into your garage." % CarData.CARS[id].name)


# ---- Garages, homes and property

func buy_garage(id: String) -> bool:
	if id in garages or not _spend(GARAGES[id][1]):
		return false
	garages.append(id)
	_place_held()
	_done()
	return true


func buy_home() -> bool:
	if home + 1 >= HOMES.size() or not _spend(HOMES[home + 1][1]):
		return false
	home += 1
	_place_held()
	Dream.bought(self)
	_done()
	return true


func buy_property(id: String) -> bool:
	if id in property or not _spend(PROPERTY[id][1]):
		return false
	property.append(id)
	_done()
	return true


# ---- Staff

func crew(uid: int, role: String) -> Dictionary:
	for p in staff:
		if p.car == uid and p.role == role:
			return p
	return {}


func new_hopefuls() -> void:
	hopefuls.clear()
	var used := staff.map(func(p: Dictionary) -> String: return p.name)
	for i in 4:
		var who: String = NAMES[rng.randi() % NAMES.size()]
		while who in used:
			who = NAMES[rng.randi() % NAMES.size()]
		used.append(who)
		var skill := rng.randi_range(1, 5)
		var role := "driver" if i % 2 == 0 else "conductor"
		var ask := (230 if role == "driver" else 130) + skill * 25 + rng.randi_range(-2, 2) * 10
		ask = empire.skills.price(ask)
		hopefuls.append({"uid": next_uid, "name": who, "role": role, "skill": skill, "habit": HABITS.keys()[rng.randi() % HABITS.size()],
			"ask": ask, "wage": ask, "mood": 70.0, "car": -1, "done": 0, "lessons": 0})
		next_uid += 1


func hire(uid: int) -> bool:
	for p in hopefuls:
		if p.uid == uid and is_owner() and not full_crew():
			hopefuls.erase(p)
			staff.append(p)
			for c in cars:
				if c.uid != active and can_work(c) and crew(c.uid, p.role).is_empty():
					p.car = c.uid
					break
			_done()
			return true
	return false


## Two for every vehicle. A manager works for all of them and does not count.
func full_crew() -> bool:
	return staff.filter(func(p: Dictionary) -> bool: return p.role != "manager").size() >= cars.size() * 2


func person(uid: int) -> Dictionary:
	for p in staff:
		if p.uid == uid:
			return p
	return {}


func let_go(uid: int) -> void:
	staff.erase(person(uid))
	_done()


func set_wage(uid: int, wage: int) -> void:
	var p := person(uid)
	if not p.is_empty():
		p.wage = clampi(wage, int(p.ask * 0.7), int(p.ask * 1.5))
		_done()


## Moves someone to the next car that needs them, then to no car.
func next_post(uid: int) -> void:
	var p := person(uid)
	if p.is_empty() or p.role == "manager" or p.lessons > 0:
		return
	var from := cars.find(car_by(p.car)) + 1
	p.car = -1
	for i in range(from, cars.size()):
		var c := cars[i]
		if c.uid != active and can_work(c) and crew(c.uid, p.role).is_empty():
			p.car = c.uid
			break
	_done()


## One trip by every hired crew, and one round of rent.
func _crews_work() -> int:
	var total := 0
	for id: String in property:
		total += Estate.income(self, id)
	total += Estate.visitors(self)
	for car in cars:
		var d := crew(car.uid, "driver")
		if d.is_empty() or car.uid == active:
			continue
		total -= Estate.service(self, car)
		if broken(car):
			news.append("%s is off the road until you repair it." % title(car))
			continue
		var c := crew(car.uid, "conductor")
		var habit: Array = HABITS[d.habit]
		var fares: float = (1300.0 + d.skill * 90.0) * info(car).seats / 14.0
		fares *= 0.75 if c.is_empty() else 0.95 + c.skill * 0.04
		if not c.is_empty() and c.habit == "friendly":
			fares *= 1.05
		fares *= habit[2] * (0.8 + d.mood * 0.0025) * (1.0 + 0.04 * level(car, "sound")) * empire.fares(self, car, d)
		var net := int(fares) - empire.fuel(self, car) - Estate.fee(self) - int(d.wage) - (0 if c.is_empty() else int(c.wage))
		car.wear = minf(100.0, car.wear + 2.5 * habit[3])
		if rng.randf() < habit[4]:
			var o: Dictionary = Violations.staff_offence(rng)
			net -= int(o.fine)
			news.append("%s was fined KSh %d: %s." % [d.name, o.fine, o.label.to_lower()])
		if car.loan > 0:
			net -= _pay_loan(car, money + waiting_money + total + net)
		total += net
	for p: Dictionary in staff.duplicate():
		if p.car == -1:
			continue
		p.mood = clampf(p.mood + (float(p.wage) / p.ask - 0.98) * 12.0, 0.0, 100.0)
		if p.mood < 20.0:
			staff.erase(p)
			news.append("%s left for a rival crew. The pay was too low." % p.name)
	return empire.after_crews(self, total)


func _round() -> void:
	waiting_money += _crews_work()
	new_hopefuls()
	empire.after_round(self)
	news = news.slice(-6)
	_done()


## Work done while the game was closed: one trip an hour, up to six, so nobody has to log in all day.
func catch_up(now: int) -> int:
	var hours := clampi((now - last_seen) / 3600, 0, HOLD_LIMIT) if last_seen > 0 else 0
	var before := waiting_money
	for i in hours:
		waiting_money += _crews_work()
	if hours > 0 or last_seen == 0 or now < last_seen:
		last_seen = now
		news = news.slice(-6)
		store()
	return waiting_money - before


## Crews can lose money on a bad day, so this can also be a bill.
func collect() -> int:
	var got := waiting_money
	money = maxi(0, money + got)
	waiting_money = 0
	_done()
	return got


# ---- Saving

static func cash(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(-3)
	return ("-" if n < 0 else "") + t + out


func _spend(n: int) -> bool:
	if money < n:
		return false
	money -= n
	return true


func _done() -> void:
	store()
	changed.emit()


const NUMBERS := ["money", "trips", "rongai_trips", "best_comfort", "shifts", "trust", "home", "points", "clean_trips", "suspended", "served", "waiting_money", "next_uid", "repairs", "last_seen", "active"]
const LISTS := ["held", "found", "garages", "property", "news", "record"]

func store() -> void:
	var data := {"version": VERSION, "city": city, "route": route, "stage": stage, "licensed": licensed, "cars": cars, "staff": staff, "hopefuls": hopefuls, "far_trips": far_trips, "standing": standing.save(), "station": station, "roadside": roadside, "fares": fares.save(), "comments": comments.save(), "workshop": workshop.save(), "night": night.save(), "lost": lost.save(), "dream": dream, "opened": opened, "journey": journey.save()}
	data.merge({"fans": fans.save(), "logbook": logbook.save(), "nganya": nganya.save(), "yard": yard.save(), "roadworthy": roadworthy.save(), "restoring": restoring.save(), "picture": picture.save()})
	for k: String in NUMBERS + LISTS:
		data[k] = get(k)
	data.merge(story.save())
	data.merge(empire.save())
	SafeFile.put(path, JSON.stringify(data).to_utf8_buffer())


## The newest save that can be read: the file itself, or the one before it when the file is damaged.
func _read() -> Dictionary:
	for from in SafeFile.copies(path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(from)) == OK and json.data is Dictionary and not json.data.is_empty():
			return json.data
	if FileAccess.file_exists(path):
		# Nothing can be read. Keep the file out of the way of the new career, in case somebody can mend it.
		DirAccess.copy_absolute(path, path + ".broken")
	return {}


## The roads and the map belong to one city at a time.
func _in_city(where: String) -> void:
	city = where
	if Route.move_to(where):
		MapData.forget()


func load_save() -> void:
	var data := _read()
	if data.is_empty():
		_in_city("nairobi")
		new_hopefuls()
		return
	_in_city(data.city if data.get("city") is String and Route.CITIES.has(data.city) else "nairobi")
	for k: String in NUMBERS:
		if data.get(k) is float:
			set(k, int(data[k]) if k in ["waiting_money", "active"] else maxi(0, int(data[k])))
	for k: String in LISTS:
		if data.get(k) is Array:
			set(k, data[k])
	far_trips.clear()
	for id: String in data.far_trips if data.get("far_trips") is Dictionary else {}:
		if Route.ALL.has(id) and data.far_trips[id] is float:
			far_trips[id] = maxi(0, int(data.far_trips[id]))
	fares.restore(data.get("fares"))
	comments.restore(data.get("comments"))
	standing.restore(data.get("standing"), trips, shifts, trust)
	night.restore(data.get("night"), standing.days)
	lost.restore(data.get("lost"))
	story.restore(data)
	empire.restore(data)
	station = data.station if data.get("station") in Radio.ORDER else "gospel"
	roadside = data.roadside if data.get("roadside") is Dictionary else {}
	dream = data.dream if Dream.valid(data.get("dream")) else ""
	opened = Story.flag(data, "opened")
	route = data.route if Route.ALL.has(data.get("route")) else Route.FIRST
	home = mini(home, HOMES.size() - 1)
	garages = garages.filter(func(g: Variant) -> bool: return GARAGES.has(g))
	property = property.filter(func(p: Variant) -> bool: return PROPERTY.has(p))
	found = found.filter(func(id: Variant) -> bool: return CarData.CARS.has(id))
	held = held.filter(func(id: Variant) -> bool: return CarData.CARS.has(id))
	record = record.filter(func(o: Variant) -> bool: return o is Array and o.size() == 2 and o[0] is String and (o[1] is float or o[1] is int))
	news = news.filter(func(n: Variant) -> bool: return n is String)
	if data.has("version"):
		stage = data.get("stage", "conductor") if data.get("stage") in STAGES else "conductor"
		licensed = Story.flag(data, "licensed")
	elif trips > 0:
		# Saves from the first test builds: that player was already a hired driver.
		stage = "driver"
		licensed = true
	cars.clear()
	for c: Variant in data.cars if data.get("cars") is Array else []:
		if c is Dictionary and CarData.CARS.has(c.get("id")) and c.get("uid") is float:
			var up := {}
			for u: Variant in c.up if c.get("up") is Dictionary else {}:
				if UPGRADES.has(u) and c.up[u] is float:
					up[u] = clampi(int(c.up[u]), 0, MAX_LEVEL)
			cars.append({"uid": int(c.uid), "id": c.id, "up": up, "wear": clampf(_num(c, "wear", 0.0), 0.0, 100.0), "name": str(c.get("name", "")).left(16),
				"paint": c.get("paint") if Workshop.COLOURS.has(c.get("paint")) else "original", "loan": maxi(0, int(_num(c, "loan", 0.0))), "pay": int(_num(c, "pay", 0.0)), "missed": int(_num(c, "missed", 0.0))})
	workshop.restore(data.get("workshop"), cars)
	fans.restore(data.get("fans"), cars)
	logbook.restore(data.get("logbook"), cars)
	nganya.restore(data.get("nganya"), cars)
	yard.restore(data.get("yard"), cars)
	roadworthy.restore(data.get("roadworthy"), cars)
	restoring.restore(data.get("restoring"), cars, held)
	picture.restore(data.get("picture"), cars)
	journey.restore(data.get("journey"), self)
	staff = _people(data.get("staff", []))
	hopefuls = _people(data.get("hopefuls", []))
	if hopefuls.is_empty():
		new_hopefuls()
	if active_car().is_empty():
		active = -1


## A number from a save, which may be damaged.
static func _num(d: Dictionary, key: String, other: float) -> float:
	return d[key] if d.get(key) is float else other


func _people(list: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if list is Array:
		for p: Variant in list:
			if p is Dictionary and p.get("uid") is float and HABITS.has(p.get("habit")) and p.get("role") in ["driver", "conductor", "manager"]:
				var ask := maxi(50, int(_num(p, "ask", 200.0)))
				out.append({"uid": int(p.uid), "name": str(p.get("name", "?")), "role": p.role, "skill": clampi(int(_num(p, "skill", 1.0)), 1, 5), "habit": p.habit,
					"ask": ask, "wage": int(_num(p, "wage", ask)), "mood": clampf(_num(p, "mood", 70.0), 0.0, 100.0), "car": int(_num(p, "car", -1.0)),
					"done": Story.number(p, "done", 0), "lessons": Story.number(p, "lessons", 0, 0, 9)})
	return out
