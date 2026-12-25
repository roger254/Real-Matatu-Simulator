class_name FuelPrices
extends Place
## Fuel costs more on some days and at some stations. Litres bought at a station go on a fuel card,
## and trips in your own car use the card before they pay the price of the day.

const NORMAL := 180.0        # KSh a litre. Career's fuel costs are worked out at this price
const SWING := 0.14
const CARD := 30.0           # litres the card can hold
const FILL := 10.0
const BRANDS := ["Jirani Fuel", "Mwendo Petrol", "Safi Energy"]

var litres := 0.0


func restore(data: Variant) -> void:
	litres = clampf(data, 0.0, CARD) if data is float else 0.0


func save() -> Variant:
	return litres


func setup() -> void:
	hub.career.changed.connect(work_out)
	work_out()


## The pump price of a day, the same on every phone. It wanders, it does not jump.
static func price(day: int) -> float:
	return NORMAL * (1.0 + SWING * (0.65 * sin(day * 0.53 + 1.0) + 0.35 * sin(day * 1.37)))


## Two stages of every route sell fuel: {name, price}, or nothing.
static func station(id: String, stage: int, day: int) -> Dictionary:
	var last: int = Route.ALL[id].names.size() - 1
	if stage != 1 and stage != last - 1:
		return {}
	var n := absi(hash(Route.ALL[id].names[stage]))
	return {"name": BRANDS[n % BRANDS.size()], "price": roundi(price(day) * (0.93 + 0.02 * (n / 7 % 6)))}


## Whether the station at a stage belongs to the player.
static func yours(c: Career, stage: String) -> bool:
	return "station" in c.property and Guide._stage(Guide.PROPERTY.station) == stage


## The station at a stage as the player finds it: their own has their name on it and sells to them at half price.
func _here(id: String, stage: int) -> Dictionary:
	var c := hub.career
	var st := station(id, stage, c.standing.days)
	if not st.is_empty() and yours(c, Route.ALL[id].names[stage]):
		st.name = "YOUR STATION" if c.active_car().is_empty() or c.active_car().name == "" else "%s Fuel" % c.active_car().name
		st.price = roundi(st.price * Estate.fuel(c))
	return st


## Tells Career what a trip's fuel costs now.
func work_out() -> void:
	var c := hub.career
	c.fuel_price = price(c.standing.days) / NORMAL
	c.fuel_card = litres * NORMAL


func begin(_fresh: bool) -> void:
	work_out()
	var id: String = hub.main.route.id
	var last := Route.STAGE_S.size() - 1
	for i in last + 1:
		var st := _here(id, hub.turned(i, last))
		if not st.is_empty():
			hub.board(Route.STAGE_S[i] - 21.0, -13.0, "%s\nKSh %d" % [st.name, st.price], Color("0f6b4a"))


func offer() -> Dictionary:
	var c := hub.career
	var t: Trip = hub.main.trip
	if t.at_stage < 0 or hub.main.player.kmh() > 1.5 or c.active_car().is_empty() or litres > CARD - 1.0:
		return {}
	var st := _here(hub.main.route.id, hub.turned(t.at_stage, Route.STAGE_S.size() - 1))
	if st.is_empty():
		return {}
	var n := minf(FILL, CARD - litres)
	var cost := int(n * st.price)
	return {"text": "%s: KSh %d a litre. Your card holds %.0f." % [st.name, st.price, litres], "buttons": ["%.0f litres, KSh %s" % [n, Career.cash(cost)]],
		"act": func(_i: int) -> void:
			if hub.pay(cost):
				litres += n
				hub.main.sfx.play("coin")
				hub.say("%.0f litres on your fuel card" % litres)
				hub.save()}


func finish(_r: Dictionary) -> void:
	var c := hub.career
	if not c.active_car().is_empty():
		litres = maxf(0.0, litres - c.fuel_need(c.active_car()) / NORMAL)
		c.roadside[key] = litres
