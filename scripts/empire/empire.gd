class_name Empire
extends RefCounted
## The long game: what the player learns, the people who rise with them and the business around the fleet.
## Career owns one, saves it and calls it from the places where its rules matter. Each part keeps its data under its own key.

var skills := DriverSkills.new()
var ladder := Ladder.new()
var newcomer := Newcomer.new()
var board := FleetBoard.new()
var turf := Turf.new()
var convoy := Convoy.new()
var cities := Cities.new()
var _here := ""               # the route the player just drove


## Before a trip begins.
func prepare(c: Career, trip: Trip) -> void:
	skills.prepare(trip)
	if not c.active_car().is_empty() and turf.leads(c.route_now()):
		trip.more_waiting += Turf.BAY


## After a trip in the player's own matatu.
func after_trip(c: Career, r: Dictionary, road: String) -> void:
	turf.after_trip(c, r, road)
	_here = road
	if r.get("carried", 0) > 0:
		c.story.told.append("You carry %d%% of %s" % [int(turf.of(road)), Route.ALL[road].name])


## After every trip and shift, once the crews have worked. Only this moves the days on, so nothing is lost by staying away.
func after_round(c: Career) -> void:
	board.after_round(c)
	if not "sacco" in c.property:
		turf.after_round(_here, crew_roads(c))
	_here = ""
	newcomer.look(c)


## After the crews have worked one trip and earned `total`. Returns what changes in the sum.
func after_crews(c: Career, total: int) -> int:
	turf.after_crews(c, crew_roads(c))
	return ladder.after_crews(c, total, newcomer) + cities.sends()


## What a crew's fares are multiplied by today.
func fares(c: Career, car: Dictionary, driver: Dictionary) -> float:
	var road := board.road_of(c, car)
	return board.factor(c, car, driver, road) * (Turf.LEAD_PAY if turf.leads(road) else 1.0)


func fuel(c: Career, car: Dictionary) -> int:
	return board.fuel(c, car, board.road_of(c, car))


## Route -> the drivers' skill there, added up.
func crew_roads(c: Career) -> Dictionary:
	var out := {}
	for car in FleetBoard.working(c):
		if not c.broken(car):
			var road := board.road_of(c, car)
			out[road] = out.get(road, 0) + int(c.crew(car.uid, "driver").skill)
	return out


func save() -> Dictionary:
	return {"skills": skills.save(), "ladder": ladder.save(), "newcomer": newcomer.save(), "board": board.save(), "turf": turf.save(), "convoy": convoy.save(), "cities": cities.save()}


func restore(data: Dictionary) -> void:
	skills.restore(data.get("skills"))
	ladder.restore(data.get("ladder"))
	newcomer.restore(data.get("newcomer"))
	board.restore(data.get("board"))
	turf.restore(data.get("turf"))
	convoy.restore(data.get("convoy"))
	cities.restore(data.get("cities"))
