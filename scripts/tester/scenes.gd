extends RefCounted
## Every scene in the tester menu. This is the one place to add yours: a line in all(), under a group of your choice.
##   scene(group, name, about, {...})
## What a scene may say, all of it optional:
##   point   where in the career it starts, an id from points.gd ("driver" when left out)
##   before  func(c: Career): changes the career before the game opens it
##   kind    "drive", "roam", "night" or "conduct" goes straight onto the road; without it the menu opens
##   route, back, car, stage, rain (0 or 1), roads (0 clear, 1 slow, 2 jammed), date (unix time): as on the Drive page
##   after   func(m: Node): m is main, with everything standing. at(), empty_stage() and the rest below help

const Points := preload("points.gd")


static func scene(group: String, name: String, about: String, plan := {}) -> Dictionary:
	plan["group"] = group
	plan["name"] = name
	plan["about"] = about
	return plan


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []

	# ---- Road
	out.append(scene("Road", "Jam ahead: stay or turn off", "Leaving Pangani, with every road jammed. Juja Road is the way round.", {"kind": "drive", "roads": 2, "after": func(m: Node) -> void: at(m, Route.STAGE_S[1] + 22.0, 6.0)}))
	out.append(scene("Road", "Stuck in a jam", "Driving into the queue before Pangani.", {"kind": "drive", "roads": 2, "after": func(m: Node) -> void: at(m, m.jams.jams[0].at - 125.0, 8.0)}))
	out.append(scene("Road", "On a back road", "Juja Road: narrow and rough.", {"kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 22.0, 6.0)
		m._take_back_road(1, "Juja Road")}))
	out.append(scene("Road", "Police check, too fast", "Speeding towards the police on the highway. Brake, or pay.", {"kind": "drive", "after": func(m: Node) -> void: at(m, Route.POLICE_S - 160.0, 26.0)}))
	out.append(scene("Road", "Light about to turn red", "A pedestrian crossing in the city centre.", {"kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.LIGHTS[0] - 70.0, 11.0)
		m.world.signs.time = RoadSigns.GREEN - 2.0}))
	out.append(scene("Road", "Potholes under water", "Rain on the way to Rongai. Slow down, or damage the car.", {"point": "owner", "kind": "drive", "route": "rongai", "rain": 1, "after": func(m: Node) -> void: at(m, Route.POTHOLES[2].x - 60.0, 10.0)}))
	out.append(scene("Road", "Dirt road", "Magadi Road, loose stones and dust.", {"point": "fleet", "kind": "drive", "route": "magadi", "after": func(m: Node) -> void: at(m, first("dry") + 20.0, 11.0)}))
	out.append(scene("Road", "Animals by the park", "Langata Road beside the national park.", {"point": "owner", "kind": "drive", "route": "rongai", "after": func(m: Node) -> void: at(m, first("park") + 20.0, 12.0)}))
	out.append(scene("Road", "Tea hills", "The climb to Limuru.", {"point": "fleet", "kind": "drive", "route": "limuru", "after": func(m: Node) -> void: at(m, first("tea") + 20.0, 13.0)}))
	out.append(scene("Road", "Into the last stage", "A full matatu, 120 metres from the end of the trip.", {"kind": "drive", "after": func(m: Node) -> void: at(m, Route.STAGE_S[-1] - 120.0, 9.0)}))
	out.append(scene("Road", "Driver's view", "From behind the wheel of your own matatu.", {"point": "owner", "kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 60.0, 9.0)
		m.cam_mode = 3}))
	out.append(scene("Road", "Night shift", "Dark roads, tired eyes and night passengers.", {"kind": "night"}))
	out.append(scene("Road", "Night shift, very tired", "The fourth night in a row. Tea helps.", {"kind": "night", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 40.0, 10.0)
		for x: TripExtra in m.trip.extras:
			if x is NightRun:
				x.tired = 0.85}))

	# ---- Passengers
	for q: Array in [["change", "Asks for change", "Count it right."], ["stop", "\"Shukisha hapo!\"", "Somebody wants to get off here."], ["loud", "Wants the music louder", "Not everybody does."],
			["quiet", "Wants the music down", "They are on the phone."], ["window", "Window, please", "Too hot in here."], ["where", "Asks for the next stop", "Do you know your route?"]]:
		out.append(scene("Passengers", q[1], q[2], {"kind": "drive", "after": func(m: Node) -> void:
			at(m, Route.STAGE_S[2] + 60.0, 9.0)
			for x: TripExtra in m.trip.extras:
				if x is Requests:
					x.ask(q[0])}))
	out.append(scene("Passengers", "Fill up or go", "At Pangani with free seats, and a rival behind you.", {"kind": "drive", "stage": 1, "after": func(m: Node) -> void: empty_stage(m, 1, false)}))
	out.append(scene("Passengers", "Wrong passengers", "At Pangani, with people whose stop is not on your route.", {"kind": "drive", "stage": 1, "after": func(m: Node) -> void: empty_stage(m, 1, true)}))
	out.append(scene("Passengers", "High fare", "The highest fare on an ordinary day. People argue and walk away.", {"kind": "drive", "before": func(c: Career) -> void: c.fares.level = 3}))
	out.append(scene("Passengers", "Conductor's shift", "Fares and change inside the matatu.", {"point": "conductor", "kind": "conduct"}))
	for id: String in LostFound.THINGS:
		out.append(scene("Passengers", "Left behind: %s" % LostFound.THINGS[id].what.to_lower(), "Keep it or take it back.", {"before": func(c: Career) -> void: c.lost.found = id}))
	for id: String in Hustle.ALL:
		out.append(scene("Side jobs", Hustle.ALL[id][0], Hustle.ALL[id][1], {"kind": "drive", "before": func(c: Career) -> void: c.hustle = id, "hustle": id}))

	for i in SkillTests.TESTS.size():
		out.append(scene("Driving tests", SkillTests.TESTS[i][0], SkillTests.TESTS[i][1], {"point": "owner", "after": func(m: Node) -> void: m.places.tests.start(i)}))

	# ---- Story
	for i in Chapters.ALL.size():
		var ch: Dictionary = Chapters.ALL[i]
		for part in ch.steps.size():
			out.append(scene("Story", "%s, part %d" % [ch.name, part + 1], "To do: %s." % ch.steps[part].do if ch.steps[part].has("do") else "The end, and the reward.", {"date": month_start(ch.opens), "before": func(c: Career) -> void:
				c.story.chapters.done = Chapters.ALL.slice(0, i).map(func(x: Dictionary) -> String: return x.id)
				c.story.chapters.step = part, "after": func(m: Node) -> void: phone(m, "story")}))
	for i in Family.PLANS.size():
		out.append(scene("Home and crew", "Mum: %s" % Family.PLANS[i][0], "Mum calls, and you have the money.", {"before": func(c: Career) -> void:
			c.story.family.step = i
			c.story.family.read = i - 1
			c.money = Family.PLANS[i][1] + 2000, "after": func(m: Node) -> void: phone(m, "home")}))
	out.append(scene("Home and crew", "Jobs from the crew", "All three are finished and ready to be paid.", {"after": func(m: Node) -> void:
		m.career.story.jobs.morning(m.career)
		for s: Dictionary in m.career.story.jobs.slots:
			s.done = CrewJobs.need(s)
		phone(m, "jobs")}))
	out.append(scene("Home and crew", "Savings group invites you", "Join a round of the chama.", {"point": "owner", "after": func(m: Node) -> void: phone(m, "chama")}))
	out.append(scene("Home and crew", "Back after some days away", "Otis has news and an easy job.", {"before": func(c: Career) -> void: c.story.comeback.job = Comeback.pay(c.standing.level())}))
	out.append(scene("Home and crew", "Weekly challenge", "This week's challenge on the phone.", {"after": func(m: Node) -> void: phone(m, "week")}))
	for id: String in KenyaCalendar.DAYS:
		out.append(scene("Special days", KenyaCalendar.DAYS[id][0], KenyaCalendar.DAYS[id][1], {"kind": "drive", "date": day_of(id)}))

	# ---- Garage and trouble
	out.append(scene("Garage", "Workshop", "Parts, paint and wheels, with money to spend.", {"point": "fleet", "after": func(m: Node) -> void: m.garage.open(m.career.active)}))
	for id: String in CarData.SPOTS:
		var spot: Dictionary = CarData.SPOTS[id]
		out.append(scene("Garage", "Find %s" % CarData.CARS[id].name, "The hidden vehicle is just ahead. Stop beside it.", {"point": "owner", "kind": "drive", "route": spot.get("route", Route.FIRST), "back": spot.evening,
			"before": func(c: Career) -> void: c.trips = maxi(c.trips, spot.trips), "after": func(m: Node) -> void: at(m, m.hidden.placed[id] - 18.0, 0.0, Route.LANE_OUTER)}))
	out.append(scene("Garage", "The bill after a wet trip", "Fares, costs, the loan and what is left. The car got damaged too.", {"point": "owner", "kind": "drive", "rain": 1, "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[-1] - 120.0, 0.0)
		m.weather.damage = 9.0
		finish(m)}))
	for what: String in Breakdowns.WORDS:
		out.append(scene("Trouble", Breakdowns.WORDS[what], "On the road, with passengers. Fix it yourself or pay a mechanic.", {"point": "owner", "kind": "drive", "after": func(m: Node) -> void:
			at(m, Route.STAGE_S[2] + 80.0, 4.0)
			m.places.breakdown.fail(what)}))
	for what: Array in [["spare", "Help a crew: spare tyre"], ["tow", "Help a crew: tow them"], ["crew", "Help a crew: give them a lift"]]:
		out.append(scene("Trouble", what[1], "Another matatu is stuck at the roadside just ahead. Stop beside it.", {"point": "owner", "kind": "drive", "after": func(m: Node) -> void:
			var help: RoadHelp = m.places.help
			for i in 20:
				# Further on than where the road to take a back road is offered.
				help._find_place()
				if help._s > Route.turn_off(1) + 40.0:
					break
			at(m, help._s - 24.0, 3.0)
			if help._car:
				help._car.queue_free()
			help._strand(what[0])
			m.trip.aboard.resize(6)}))
	out.append(scene("Trouble", "Too worn to drive", "Your matatu won't start until it is repaired.", {"point": "owner", "before": func(c: Career) -> void: c.cars[0].wear = 97.0}))
	out.append(scene("Trouble", "Licence suspended", "Too many demerit points. Back to conductor's shifts.", {"point": "owner", "before": func(c: Career) -> void:
		c.points = 11
		c.served = 10
		c.suspended = 3
		c.record = [["Driving through a red light", 300], ["Speeding, more than 20 over: court", 1500]]}))
	out.append(scene("Trouble", "Inspection failed", "The yearly inspection finds a worn matatu.", {"point": "owner", "before": func(c: Career) -> void:
		c.cars[0].wear = 70.0
		c.roadside["inspection"] = 1}))
	out.append(scene("Trouble", "Inspection passed", "A well-kept fleet is rewarded.", {"point": "fleet", "before": func(c: Career) -> void: c.roadside["inspection"] = 1}))
	out.append(scene("Trouble", "A trip left waiting", "Stopped on the way to Allsops. Carry on, or leave it.", {"kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 100.0, 0.0)
		m._pause()
		m._second_pressed()}))
	return out


# ---- Helpers

## Puts the car on the road with passengers, as if the trip had come this far on time.
static func at(m: Node, s: float, speed := 0.0, d := INF) -> void:
	var t: Trip = m.trip
	var p: Player = m.player
	var next := 1
	while next < Route.STAGE_S.size() - 1 and Route.STAGE_S[next] < s - Route.BAY_HALF_LEN:
		next += 1
	if d == INF:
		d = Route.LANE_INNER if Route.on_back(s) else Route.LANE_OUTER
	p.turn_into(m.route, s)
	p.shove(s, d)
	p.speed = speed
	p.locked = false
	t.next_stage = next
	t.streak.moved()
	if not t.due.is_empty():
		var from := Route.STAGE_S[next - 1]
		t.time = lerpf(t.due[next - 1], t.due[next], clampf((s - from) / (Route.STAGE_S[next] - from), 0.0, 1.0)) * 0.9
		t.stages_on_time = next - 1
		t.punctual = Trip.ON_TIME_PAY * (next - 1)
	if not t.free_drive and t.aboard.is_empty():
		for i in mini(9, t.seats):
			var who := Vehicles.person(t.rng)
			t.aboard.append({"dest": t.rng.randi_range(next, t.last_stage), "late": false, "paid": 60, "seat": i + 1, "look": who.mesh, "size": who.scale.x})
			who.free()
		t.carried = 9 * next
		t.fares = 540 * next
		t.tips = 40 * next
	if t.rules:
		t.rules._last_s = s
	m._saved_stage = next
	m._fill_road()
	m._cam_yaw = p.yaw
	m._camera(1.0)


## Parked at a stage where everyone for this route has got in.
static func empty_stage(m: Node, i: int, others: bool) -> void:
	for w: Dictionary in m.trip.waiting[i]:
		w.node.queue_free()
	m.trip.waiting[i].clear()
	if others and m.trip.riders.waiting[i].is_empty():
		return
	if not others:
		for w: Dictionary in m.trip.riders.waiting[i]:
			w.node.queue_free()
		m.trip.riders.waiting[i].clear()


static func finish(m: Node) -> void:
	m.trip._finish()


static func phone(m: Node, app: String) -> void:
	PhoneUi.app = app
	m.career_ui.open("phone")


## Where the first stretch of a landscape begins.
static func first(kind: String) -> float:
	for i in Route.LAYOUT.size():
		if Route.LAYOUT[i].begins_with(kind + "_"):
			return maxf(Route.START + i * Route.TILE, 80.0)
	return 80.0


## Noon in Nairobi on the third day of a month like 202612.
static func month_start(month: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": month / 100, "month": month % 100, "day": 3, "hour": 9, "minute": 0, "second": 0}))


## The next time a special day comes round.
static func day_of(id: String) -> int:
	var t := month_start(202701) - 2 * Weekly.DAY
	for i in 400:
		if KenyaCalendar.today(t) == id:
			return t
		t += Weekly.DAY
	return 0
