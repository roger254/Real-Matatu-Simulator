class_name Inspection
extends Place
## The yearly vehicle inspection. A year is twelve driving days here. A well-kept fleet is rewarded, a worn one pays.

const YEAR := 12
const LIMIT := 50.0          # the most wear that passes
const PRIZE := 400           # for each matatu, when all of them pass
const FEE := 600             # for each one that fails

var due := YEAR


func restore(data: Variant) -> void:
	due = maxi(0, number(data, 0))


func save() -> Variant:
	return due


func setup() -> void:
	if due == 0:
		due = hub.career.standing.days + YEAR


func days_left() -> int:
	return maxi(0, due - hub.career.standing.days)


func menu() -> void:
	var c := hub.career
	if c.standing.days < due:
		if c.standing.days == due - 2 and hub.main.state != 0 and c.is_owner():
			c.news.append("Vehicle inspection in two days. Anything over %d%% wear will fail." % LIMIT)
		return
	due = c.standing.days + YEAR
	var fleet := c.cars.filter(func(x: Dictionary) -> bool: return c.is_psv(x))
	if fleet.is_empty():
		hub.save()
		return
	var bad := fleet.filter(func(x: Dictionary) -> bool: return x.wear > LIMIT)
	if bad.is_empty():
		c.money += PRIZE * fleet.size()
		c.standing._move(3)
		c.news.append("Inspection passed. The SACCO pays KSh %s for a well-kept fleet, and your reputation grows." % Career.cash(PRIZE * fleet.size()))
	else:
		c.money = maxi(0, c.money - FEE * bad.size())
		c.news.append("Inspection failed: %s. You paid KSh %s for the second visit. Repair before the next one." % [", ".join(bad.map(func(x: Dictionary) -> String: return c.title(x))), Career.cash(FEE * bad.size())])
	hub.save()
