class_name Estate
## The four large things to buy late in the game, and what each one changes: the villa with a show yard,
## the service garage, the petrol station and the SACCO office. Rules only; Career keeps what is owned.

const LARGE := 4
const VILLA := 4             # its place in Career.HOMES
const VISITORS := 250        # a round for every restored hidden car that stands at home
const MEND_AT := 40.0        # wear at which the mechanics take in a crew's matatu
const PUMPS := 1400          # what the station earns on a day with ordinary prices
const DEAR := 3.0            # and how much more it gains on a dear day than the price itself
const MEMBERS := 12          # a round for every percent of a road, from owners who join


static func owned(c: Career) -> int:
	return int(c.home >= VILLA) + int("service" in c.garages) + int("station" in c.property) + int("sacco" in c.property)


## What the player and the crews pay for fuel, of 1.
static func fuel(c: Career) -> float:
	return 0.5 if "station" in c.property else 1.0


static func fee(c: Career) -> int:
	return 0 if "sacco" in c.property else Career.SACCO_FEE


static func repairs(c: Career) -> float:
	return 0.5 if "service" in c.garages else 0.8 if "car_wash" in c.property else 1.0


## What a property brings in each round.
static func income(c: Career, id: String) -> int:
	match id:
		"station": return int(PUMPS * (1.0 + (FuelPrices.price(c.standing.days) / FuelPrices.NORMAL - 1.0) * DEAR) / 10.0) * 10
		"sacco":
			var sum := 0.0
			for road: String in Route.ALL:
				sum += c.empire.turf.of(road)
			return int(sum * MEMBERS / 10.0) * 10
	return Career.PROPERTY[id][2]


## Restored hidden cars that stand in the yard. One that is being driven earns nothing there.
static func on_show(c: Career) -> int:
	return c.cars.filter(func(x: Dictionary) -> bool: return CarData.CARS[x.id].hidden and x.uid != c.active and c.restoring.whole(x.uid) and c.crew(x.uid, "driver").is_empty()).size()


static func visitors(c: Career) -> int:
	return on_show(c) * VISITORS if c.home >= VILLA else 0


## The mechanics mend a crew's matatu before it can break down. Returns the bill.
static func service(c: Career, car: Dictionary) -> int:
	if not "service" in c.garages or car.wear < MEND_AT:
		return 0
	var cost := c.repair_cost(car)
	car.wear = 0.0
	return cost


## What a property does, for its card.
static func about(c: Career, id: String) -> String:
	var p: Array = Career.PROPERTY[id]
	match id:
		"station": return "%s Sells more on days when fuel is dear: %s a trip today." % [p[3], CareerUi.ksh(income(c, id))]
		"sacco": return "%s Other owners join and pay you by your share of each road: %s a trip now." % [p[3], CareerUi.ksh(income(c, id))]
	return "%s Brings in %s a trip." % [p[3], CareerUi.ksh(p[2])]
