class_name FuelPrices
extends Place
## The tank of the car being driven, and the stations that fill it. Fuel costs more on some days and at some stations.
## Driving burns it, more with a foot on the pedal or people standing, and so does an engine left running at a stage.
## What is bought goes on the bill of the drive. The owner pays for the owner's matatu.

const NORMAL := 180.0        # KSh a litre. Career's fuel costs are worked out at this price
const SWING := 0.14
const CARD := 30.0           # older saves hold up to so many litres that were paid for beforehand
const BRANDS := ["Jirani Fuel", "Mwendo Petrol", "Safi Energy"]

const TRIPS := 5.0           # a full tank lasts so many trips on the first road
const FRESH := 0.6           # what is in a car that was just bought
const LOW := 0.2
const ASKS := 0.8            # a station has nothing to ask above this
const FULL := 0.97
const PEDAL := 1.25          # times the average use, with the pedal down
const ROLLING := 0.7
const IDLE := 1.5            # an engine that runs for a second burns as much as so many metres
const SOME := 500            # KSh, the smaller choice at the pump
const LEAST := 200           # KSh, what a station sells to anybody
const TIME_BACK := 20.0      # seconds the timetable allows for one stop at a pump, once a trip
const BODA_TRIPS := 1.3      # what a boda rider brings
const BODA_PRICE := 1.3
const BODA_FEE := 100
const BODA_TIME := 30.0

var tanks := {}              # uid of a car, or -1 for the owner's matatu -> how full, 0 to 1
var card := 0.0              # litres
var bought := 0              # KSh on this drive
var pump := FuelStop.new()
var _allowed := false        # the timetable has waited for a pump on this trip
var _warned := false
var _nagged := 0.0


func restore(data: Variant) -> void:
	tanks = {}
	card = clampf(data, 0.0, CARD) if data is float else 0.0
	if data is Dictionary:
		var left := Career._num(data, "card", 0.0)
		card = clampf(left, 0.0, CARD) if is_finite(left) else 0.0
		for k: Variant in data.tanks if data.get("tanks") is Dictionary else {}:
			if k is String and k.is_valid_int() and data.tanks[k] is float and is_finite(data.tanks[k]):
				tanks[int(k)] = clampf(data.tanks[k], 0.0, 1.0)


func save() -> Variant:
	var out := {}
	for uid: int in tanks:
		if uid == -1 or not hub.career.car_by(uid).is_empty():
			out[str(uid)] = tanks[uid]
	return {"card": card, "tanks": out}


func setup() -> void:
	hub.career.changed.connect(work_out)
	work_out()
	pump.setup(hub.main, self)
	hub.add_child(pump)


# ---- Prices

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


## The station at a stage as the player finds it: their own has their name on it. Owning one halves the price at all of them.
func _here(id: String, stage: int) -> Dictionary:
	var c := hub.career
	var st := station(id, stage, c.standing.days)
	if st.is_empty():
		return st
	if yours(c, Route.ALL[id].names[stage]):
		st.name = "YOUR STATION" if c.active_car().is_empty() or c.active_car().name == "" else "%s Fuel" % c.active_car().name
	if not c.active_car().is_empty():
		st.price = roundi(st.price * Estate.fuel(c))
	return st


## Tells Career what a trip's fuel costs now.
func work_out() -> void:
	hub.career.fuel_price = price(hub.career.standing.days) / NORMAL


# ---- The tank

func share() -> float:
	return tanks.get(hub.career.active, FRESH)


func _set_share(v: float) -> void:
	tanks[hub.career.active] = clampf(v, 0.0, 1.0)


## Litres in a full tank.
func holds() -> float:
	var car := hub.career.active_car()
	return Career.FUEL * TRIPS / NORMAL * (1.0 if car.is_empty() else float(CarData.of(car.id).fuel))


## Litres the car burns for each metre of average driving on this road.
func _thirst() -> float:
	var c := hub.career
	var car := c.active_car()
	var road: Dictionary = Route.ALL[hub.main.route.id]
	return (c.fuel_cost(car) if not car.is_empty() else Career.FUEL) * float(road.fuel) / NORMAL / (road.stages[-1] - road.stages[0])


func add(litres: float) -> void:
	_set_share(share() + litres / holds())


func burn(metres: float) -> void:
	add(-metres * _thirst())


## A convoy's fuel is on its own bill, and a driving test is over before it matters.
func counts() -> bool:
	return hub.playing and hub.main._crews == 0 and hub.tests.running < 0


func low() -> bool:
	return share() <= LOW


## The name of the next stage ahead with a station, or nothing.
func next_station() -> String:
	var r: Route = hub.main.route
	var last := Route.STAGE_S.size() - 1
	for i in last + 1:
		if Route.STAGE_S[i] > hub.main.player.s - 10.0 and not station(r.id, hub.turned(i, last), 0).is_empty():
			return r.stage_name(i)
	return ""


func begin(fresh: bool) -> void:
	work_out()
	if fresh:
		bought = 0
		_allowed = false
		_warned = false
	pump.clear()
	var id: String = hub.main.route.id
	var last := Route.STAGE_S.size() - 1
	for i in last + 1:
		var st := _here(id, hub.turned(i, last))
		if not st.is_empty():
			hub.board(Route.STAGE_S[i] - 21.0, -13.0, "%s\nKSh %d" % [st.name, st.price], Color("0f6b4a"))
			pump.build(i, st.name)


func step(dt: float) -> void:
	if not counts():
		return
	var p: Player = hub.main.player
	_nagged = maxf(0.0, _nagged - dt)
	if p.running:
		var heavy: float = 1.0 + Career.HEAVY_FUEL * hub.main.trip.overload()
		burn((absf(p.speed) * (PEDAL if p.in_gas else ROLLING) * heavy + IDLE) * dt)
	elif p.in_gas and _nagged <= 0.0:
		_nagged = 4.0
		hub.say("The tank is empty" if share() <= 0.0 else "The engine is off. Tap its button to start", false)
	if share() <= 0.0 and p.running:
		p.running = false
		hub.main.sfx.play("engine_off")
		hub.say("The tank is empty! Roll to the side", false)
	elif low() and not _warned:
		_warned = true
		var where := next_station()
		hub.say("Fuel is low. Next petrol station: %s" % where if where != "" else "Fuel is low. Fill up on the next drive", false)


# ---- Filling up

func offer() -> Dictionary:
	if not counts() or pump.busy():
		return {}
	var c := hub.career
	var t: Trip = hub.main.trip
	if hub.main.player.kmh() > 1.5:
		return {}
	var st := {} if t.at_stage < 0 else _here(hub.main.route.id, hub.turned(t.at_stage, Route.STAGE_S.size() - 1))
	if st.is_empty():
		return _boda() if share() <= 0.0 else {}
	if share() > (FULL if hub.guide.arrived.get("kind", "") == "fuel" else ASKS):
		return {}
	var room := (1.0 - share()) * holds()
	var i := t.at_stage
	if c.active_car().is_empty():
		return {"text": "%s. The tank is %d%% full, and the owner pays." % [st.name, roundi(share() * 100.0)], "buttons": ["Fill up"],
			"act": func(_i: int) -> void: pump.start(i, st, room, false)}
	var most := minf(room, card + afford() / float(st.price))
	var cost := ceili(maxf(0.0, most - card) * st.price)
	var some := cost > SOME * 1.2
	return {"text": "%s: KSh %d a litre. The tank is %d%% full." % [st.name, st.price, roundi(share() * 100.0)],
		"buttons": ["%s, KSh %s" % ["Fill up" if most >= room else "Buy", Career.cash(cost)]] + (["For KSh %d" % SOME] if some else []),
		"act": func(k: int) -> void: pump.start(i, st, most if k == 0 else card + SOME / float(st.price), true)}


## What the player can pay: the savings and what this trip has brought in, less what is already on its bill.
func afford() -> int:
	var t: Trip = hub.main.trip
	var spent: int = bought if hub.main.roam == null else hub.main.roam.fuel
	return maxi(LEAST, hub.career.money + t.fares + t.tips - t.fines() - spent)


## Some litres went into the tank. Returns what they cost.
func fill(litres: float, a_litre: int, pays: bool) -> float:
	add(litres)
	if not pays:
		return 0.0
	var free := minf(card, litres)
	card -= free
	return (litres - free) * a_litre


## Puts a sum on the bill of this drive.
func owe(sum: int) -> void:
	if hub.main.roam:
		hub.main.roam.fuel += sum
	else:
		bought += sum


## Called when the car stands at a pump: the timetable knows that matatus need fuel.
func allow() -> void:
	if _allowed or hub.main.roam or hub.main.trip.due.is_empty():
		return
	_allowed = true
	hub.main.trip.more_time(TIME_BACK)


## Petrol in a can, for those who drove past every station.
func _boda() -> Dictionary:
	var c := hub.career
	var car := c.active_car()
	var litres := BODA_TRIPS * (Career.FUEL if car.is_empty() else c.fuel_cost(car)) * float(Route.ALL[hub.main.route.id].fuel) / NORMAL
	var cost := 0 if car.is_empty() else int(litres * price(c.standing.days) * BODA_PRICE / 10.0) * 10 + BODA_FEE
	return {"text": "The tank is empty. A boda rider can bring petrol in a can." + (" The owner pays." if cost == 0 else ""), "buttons": ["Send for it" + (", KSh %d" % cost if cost > 0 else "")],
		"act": func(_i: int) -> void:
			add(litres)
			owe(cost)
			hub.main.trip.time += BODA_TIME if hub.main.roam == null else 0.0
			hub.main.player.running = true
			hub.main.sfx.play("starter")
			hub.say("The boda came with petrol. Twende!")
			hub.save()}


# ---- When a trip waits or ends

func kept() -> Array:
	return [bought, int(_allowed), share()]


func carry_on(from: Array) -> void:
	bought = maxi(0, int(from[0]))
	_allowed = from[1] != 0
	_set_share(from[2])
	_warned = low()


func finish(r: Dictionary) -> void:
	if not hub.career.active_car().is_empty():
		r["fuel"] = bought
	hub.career.roadside[key] = save()
