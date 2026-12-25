class_name Goals
## Finds the reward closest to the player's reach, for the card at the end of a trip. Rules only.


## {text, part, now}: what to say, how far along it is (0 to 1), and whether it can be had right now. Empty when there is nothing left.
static func nearest(c: Career) -> Dictionary:
	if not c.licensed:
		if c.shifts < Journey.HELPS_AFTER and c.money < Career.LICENCE_COST:
			return {"text": ("Two shifts" if c.shifts == 0 else "One more shift") + ", and Otis puts in the rest for your licence", "part": c.shifts / float(Journey.HELPS_AFTER), "now": false}
		return {"text": "You can take the licence test now", "part": 1.0, "now": true}
	if c.suspended > 0:
		return {"text": "%d more shift%s and your licence is back" % [c.suspended, "" if c.suspended == 1 else "s"], "part": 0.0, "now": false}
	# Any vehicle needs the SACCO's trust first; the dream decides what the money is for.
	if c.dream != "" and (c.is_owner() or c.trust >= Career.TRUST_NEEDED or c.money < Dream.cost(c, c.dream) or c.dream.begins_with("home:")):
		return _money(c, Dream.what(c), Dream.cost(c, c.dream))
	if not c.is_owner():
		var need := c.deposit(CarData.FIRST) if c.dream == "" else Dream.cost(c, c.dream)
		if c.money >= need and c.trust < Career.TRUST_NEEDED:
			var n := Career.TRUST_NEEDED - c.trust
			return {"text": "%d more good trip%s and your own matatu is yours" % [n, "" if n == 1 else "s"], "part": c.trust / float(Career.TRUST_NEEDED), "now": false}
		return _money(c, "the deposit on your own matatu", need)
	var wants: Array = []
	var car := c.active_car()
	if not car.is_empty() and c.is_psv(car):
		for id: String in Career.UPGRADES:
			var at := c.level(car, id)
			if at < Career.MAX_LEVEL:
				wants.append(["%s level %d" % [Career.UPGRADES[id][0], at + 1], c.upgrade_cost(car, id)])
	if c.home + 1 < Career.HOMES.size():
		wants.append([Career.HOMES[c.home + 1][0], Career.HOMES[c.home + 1][1]])
	for id: String in Career.GARAGES:
		if not id in c.garages:
			wants.append([Career.GARAGES[id][0], Career.GARAGES[id][1]])
	for id: String in Career.PROPERTY:
		if not id in c.property:
			wants.append([Career.PROPERTY[id][0], Career.PROPERTY[id][1]])
	wants.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	# The first thing still out of reach is worth another trip. With everything in reach, name the dearest.
	for w: Array in wants:
		if c.money < w[1]:
			return _money(c, w[0], w[1])
	return {} if wants.is_empty() else _money(c, wants[-1][0], wants[-1][1])


static func _money(c: Career, what: String, cost: int) -> Dictionary:
	var short := cost - c.money
	if short <= 0:
		return {"text": "You can afford %s now" % what, "part": 1.0, "now": true}
	return {"text": "Only %s to %s" % [CareerUi.ksh(short), what], "part": clampf(c.money / float(cost), 0.0, 1.0), "now": false}
