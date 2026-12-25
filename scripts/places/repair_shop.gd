class_name RepairShop
extends Place
## Jua kali garages by the road. Stop at the stage and they repair your own car for the usual price.
## With passengers on board it takes some of the time you have.

const TAKES := 20.0           # seconds on the clock of a trip
const LEAST := 5.0            # wear below this is not worth a stop


## The middle stage of every road has one.
static func at_stage(id: String, stage: int) -> bool:
	return stage == Route.ALL[id].names.size() / 2


static func title(stage: String) -> String:
	return "%s Jua Kali" % stage


func begin(_fresh: bool) -> void:
	var last := Route.STAGE_S.size() - 1
	for i in last + 1:
		if at_stage(hub.main.route.id, hub.turned(i, last)):
			hub.board(Route.STAGE_S[i] - 28.0, -13.0, "JUA KALI\nRepairs", Color("8a3b1c"))


func offer() -> Dictionary:
	var t: Trip = hub.main.trip
	var car := hub.career.active_car()
	if t.at_stage < 0 or hub.main.player.kmh() > 1.5 or car.is_empty() or car.wear < LEAST or hub.career.money <= 0:
		return {}
	if not at_stage(hub.main.route.id, hub.turned(t.at_stage, Route.STAGE_S.size() - 1)):
		return {}
	var full := hub.career.repair_cost(car)
	var some := hub.career.money < full
	return {"text": "Jua kali garage. Your car has %d%% wear." % ceili(car.wear), "buttons": ["%s, KSh %s" % ["Repair some" if some else "Repair", Career.cash(mini(full, hub.career.money))]],
		"act": func(_i: int) -> void:
			if hub.career.repair(car.uid):
				if hub.main.roam == null:
					t.time += TAKES
				hub.main.sfx.play("coin")
				hub.say("Repaired. Wear is now %d%%" % ceili(car.wear))}
