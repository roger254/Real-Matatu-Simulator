extends RefCounted
## Every scene in the tester menu. This is the one place to add yours: a line in all(), under a group of your choice.
##   scene(group, name, about, {...})
## What a scene may say, all of it optional:
##   point   where in the career it starts, an id from points.gd ("driver" when left out)
##   before  func(c: Career): changes the career before the game opens it
##   kind    "drive", "roam", "night" or "conduct" goes straight onto the road; without it the menu opens
##   city    "mombasa" or "kisumu"; Nairobi when left out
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

	# ---- Lobby
	for p: Array in [["conductor", "The first morning at the stage"], ["driver", "A hired driver, with the owner's matatu"], ["owner", "Your first own matatu"], ["boss", "Everything open"]]:
		out.append(scene("Lobby", "Lobby: %s" % p[0], p[1] + ".", {"point": p[0], "after": func(m: Node) -> void: m.career_ui.open("lobby")}))
	out.append(scene("Lobby", "Loading screen", "Stands still at two thirds. Tap Drive to see it move.", {"point": "owner", "after": func(m: Node) -> void:
		if m.loading == null:
			m.loading = Loading.new()
			m.add_child(m.loading)
		var screen: Loading = m.loading
		screen.open(m.career, "drive")
		screen.show_part(0.66)
		await m.get_tree().create_timer(4.0).timeout
		if is_instance_valid(screen):
			screen.close()}))

	# ---- Road
	out.append(scene("Road", "Jam ahead: stay or turn off", "Leaving Pangani, with every road jammed. Juja Road is the way round.", {"kind": "drive", "roads": 2, "after": func(m: Node) -> void: at(m, Route.STAGE_S[1] + 22.0, 6.0)}))
	out.append(scene("Road", "Stuck in a jam", "Driving into the queue before Pangani.", {"kind": "drive", "roads": 2, "after": func(m: Node) -> void: at(m, m.jams.jams[0].at - 125.0, 8.0)}))
	out.append(scene("Road", "On a back road", "Juja Road: narrow and rough.", {"kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 22.0, 6.0)
		m._take_back_road(1, "Juja Road")}))
	out.append(scene("Road", "Police check, too fast", "Speeding towards the police on the highway. Brake, or pay.", {"kind": "drive", "after": func(m: Node) -> void: at(m, Route.POLICE_S - 160.0, 26.0)}))
	out.append(scene("Police", "Stopped, all in order", "Your own matatu, checked from the windscreen to the tail lamps. Nothing to pay.", {"point": "owner", "kind": "drive", "rain": 0, "after": func(m: Node) -> void: police(m, 12)}))
	out.append(scene("Police", "Stopped, everything wrong", "Old insurance, a broken light, worn tyres, broken belts and two standing.", {"point": "owner", "kind": "drive", "rain": 0, "before": func(c: Career) -> void:
		c.cars[0].wear = 80.0
		c.roadworthy.seen = 3
		c.roadworthy._cars[c.cars[0].uid] = {"cover": 0, "tyres": 92.0, "light": true, "belts": 2}, "after": func(m: Node) -> void: police(m, 16)}))
	out.append(scene("Police", "Hired driver with six standing", "In the owner's matatu they only count heads and read your speed.", {"kind": "drive", "rain": 0, "after": func(m: Node) -> void: police(m, 20)}))
	out.append(scene("Police", "Ready for a police check?", "The list on the Work page, with things to put right.", {"point": "owner", "before": func(c: Career) -> void:
		c.roadworthy._cars[c.cars[0].uid] = {"cover": 2, "tyres": 85.0, "light": true, "belts": 1}, "after": func(m: Node) -> void: turn_to(m, "work", "Ready for a police check")}))
	out.append(scene("Police", "As the conductor", "Let people stand, tell Otis to hurry, and see who pays.", {"point": "conductor", "kind": "conduct", "after": func(m: Node) -> void:
		PoliceStop.always = 1
		m.conductor._stand.pressed.emit()
		m.conductor._hurry.pressed.emit()}))
	out.append(scene("Road", "Six standing", "Slow to stop, wanders at speed. Brake hard or bend sharply for a close call.", {"kind": "drive", "rain": 0, "after": func(m: Node) -> void:
		PoliceStop.always = 0
		at(m, Route.STAGE_S[2] + 60.0, 12.0)
		fill(m, 20)}))
	out.append(scene("Road", "A close call", "The matatu sways, people hold on tight and the meter falls.", {"kind": "drive", "rain": 0, "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 120.0, 14.0)
		fill(m, 17)
		m.scare.happen()}))
	out.append(scene("Road", "Indicators and giving way", "In the outer lane with cars coming up in the inner one. Tap the right arrow: some let you in, some are too close.", {"kind": "drive", "rain": 0, "roads": 0, "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 90.0, 9.0)
		beside(m, [-4.0, -34.0, -62.0])}))
	out.append(scene("Road", "Pulling out of a stage", "Standing in the bay while traffic goes by. Indicate and somebody stops for you.", {"kind": "drive", "rain": 0, "roads": 0, "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 4.0, 0.0, Route.BAY_D)
		beside(m, [-12.0, -45.0, -75.0], Route.LANE_OUTER)}))
	out.append(scene("Road", "Keeping to the lane", "Drive on a line or beside the road: a warning first, then a fine.", {"kind": "drive", "rain": 0, "roads": 0, "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 90.0, 9.0, LaneKeeping.WHITE)}))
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
	out.append(scene("Road", "Controls", "Arrows, wheel or tilt, moving the buttons, keys and controller.", {"kind": "drive", "after": func(m: Node) -> void:
		m._pause()
		m.controls_ui.open()}))
	out.append(scene("Road", "Pause menu", "Halfway through a trip, with everything a first owner can open.", {"point": "owner", "kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1] + 80.0, 0.0)
		m._pause()}))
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
		out.append(scene("Garage", "Find %s" % CarData.CARS[id].name, "The hidden vehicle is just ahead. Stop beside it.", {"point": "owner", "kind": "drive", "route": spot.get("route", "kasarani"), "back": spot.evening,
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
	_garage(out)
	_long_game(out)
	# ---- Sharing
	out.append(scene("Sharing", "One seat left, then a replay", "At Pangani with one seat left. Drive off once it is full, wait a little, then pause and tap Replay.", {"kind": "drive", "after": func(m: Node) -> void:
		at(m, Route.STAGE_S[1], 0.0, Route.BAY_D)
		while m.trip.aboard.size() < m.trip.seats - 1:
			m.trip.aboard.append(m.trip.aboard[0].duplicate())
		m.trip.aboard.resize(m.trip.seats - 1)}))

	return out


## The used-vehicle yard, hidden cars with missing parts, the artisans and launch day.
static func _garage(out: Array[Dictionary]) -> void:
	out.append(scene("Garage", "Used-vehicle yard", "Check a car, find what is wrong and bargain.", {"point": "nearly", "before": func(c: Career) -> void:
		c.money = 60000
		c.garages = ["lockup"], "after": func(m: Node) -> void: turn_to(m, "buy", "yard")}))
	for fault: String in UsedYard.FAULTS:
		out.append(scene("Garage", "Used car: %s" % UsedYard.FAULTS[fault][0].to_lower(), "You bought it and now you know. Put it right, or drive it as it is.", {"point": "owner", "before": func(c: Career) -> void:
			c.money = 60000
			c.yard._faults[c.cars[0].uid] = {"fault": fault, "known": true, "left": 1}, "after": func(m: Node) -> void: m.career_ui.open("garage")}))
	for id: String in Restoration.PARTS:
		out.append(scene("Garage", "%s, found broken" % CarData.CARS[id].name, "In your garage with every part missing. The card says where to look.", {"point": "fleet", "before": func(c: Career) -> void: _wreck(c, id), "after": func(m: Node) -> void: turn_to(m, "garage", "It doesn't run yet")}))
		var p: Array = Restoration.PARTS[id][0]
		out.append(scene("Garage", "%s: the last part" % CarData.CARS[id].name, "The %s is just ahead. Stop beside it and the car runs again." % p[0].to_lower(), {"point": "fleet", "kind": "drive", "rain": 0, "route": p[1], "back": p[3], "before": func(c: Career) -> void:
			_wreck(c, id)
			c.restoring._missing[c.cars[-1].uid] = [p[0]], "after": func(m: Node) -> void:
				if not m.parts.placed.is_empty():
					at(m, m.parts.placed[0].s - 18.0, 0.0, Route.LANE_OUTER)}))
	out.append(scene("Artisans", "Start a nganya", "Four artisans, each with a price for a simple, a proper and the best job.", {"point": "fleet", "after": func(m: Node) -> void: _artisans(m)}))
	for i in NganyaBuild.ORDER.size():
		var trade: String = NganyaBuild.ORDER[i]
		out.append(scene("Artisans", "%s finishes today" % NganyaBuild.TRADES[trade][0], "End the trip and see the work.", {"point": "fleet", "kind": "drive", "rain": 0, "before": func(c: Career) -> void:
			_built(c, i, 6)
			c.nganya.of(c.active).job = {"trade": trade, "left": 1, "quality": 6}, "after": func(m: Node) -> void: at(m, Route.STAGE_S[-1] - 120.0, 9.0)}))
	out.append(scene("Artisans", "Ready to launch", "All four are done. Pay for the launch in the garage.", {"point": "fleet", "before": func(c: Career) -> void: _built(c, 4, 6), "after": func(m: Node) -> void: _artisans(m)}))
	for best: Array in [["Launch day", 6], ["Launch day, five stars", 10]]:
		out.append(scene("Artisans", best[0], "Smoke, drums, dancers and paper at the first stage.", {"point": "fleet", "kind": "drive", "rain": 0, "before": func(c: Career) -> void:
			_built(c, 4, best[1])
			c.money = 100000
			c.launch(c.active)}))


static func _wreck(c: Career, id: String) -> void:
	c.garages = Career.GARAGES.keys()
	c.found.append(id)
	c._add_wreck(id)


## The first artisans have finished with the car you drive.
static func _built(c: Career, count: int, quality: int) -> void:
	var b := c.nganya.of(c.active)
	for t: String in NganyaBuild.ORDER.slice(0, count):
		b.done[t] = quality
		b.spent += NganyaBuild.cost(t, 1)


static func _artisans(m: Node) -> void:
	m.career_ui._open_build = m.career.active
	m.career_ui.open("garage")


## Goals for a player who already runs a fleet.
static func _long_game(out: Array[Dictionary]) -> void:
	var g := "Long game"
	out.append(scene(g, "Skill points to spend", "Smooth hands, street knowledge, bargaining and a mechanic's ear.", {"point": "fleet", "after": func(m: Node) -> void: m.career_ui.open("record")}))
	out.append(scene(g, "A newcomer asks for work", "One bag and no job, like you once. Hire them and give advice.", {"point": "fleet", "before": func(c: Career) -> void: c.empire.newcomer.look(c), "after": func(m: Node) -> void: crew(m, "people")}))
	for x: Array in [["Train a happy conductor", "Pay for the lessons. In four trips they say thank you and can drive.", "conductor", 80.0], ["Train an unhappy conductor", "They take the lessons and leave to run their own line.", "conductor", 45.0], ["Train a driver as manager", "A good driver can look after the whole fleet.", "driver", 80.0]]:
		out.append(scene(g, x[0], x[1], {"point": "fleet", "before": func(c: Career) -> void:
			c.staff.clear()
			c.empire.newcomer.state = "done"
			Points.worker(c, x[2], c.cars[1].uid, {"done": 30, "skill": 4, "mood": x[3]}), "after": func(m: Node) -> void: crew(m, "people")}))
	out.append(scene(g, "The last lesson", "End this trip: a conductor becomes a driver.", {"point": "fleet", "kind": "drive", "rain": 0, "before": func(c: Career) -> void: Points.worker(c, "conductor", -1, {"done": 12, "lessons": 1}), "after": func(m: Node) -> void: at(m, Route.STAGE_S[-1] - 120.0, 9.0)}))
	out.append(scene(g, "Morning board", "Three rumours, five crews and four roads. Who do you believe?", {"point": "boss", "after": func(m: Node) -> void: crew(m, "board")}))
	out.append(scene(g, "Morning board, the day after", "A perfect day yesterday, and what it paid.", {"point": "boss", "before": func(c: Career) -> void:
		for car in FleetBoard.working(c):
			c.empire.board.send(c, car.uid, c.empire.board.best(c, car))
		c.standing.days += 1
		c.empire.board.after_round(c), "after": func(m: Node) -> void: crew(m, "board")}))
	out.append(scene(g, "Shares of every road", "Who carries whom on the four roads of Nairobi.", {"point": "boss", "after": func(m: Node) -> void: crew(m, "routes")}))
	out.append(scene(g, "About to lead a road", "End this trip and the best bay is yours.", {"point": "fleet", "kind": "drive", "rain": 0, "before": func(c: Career) -> void: c.empire.turf.share = {"kasarani": 30.8}, "after": func(m: Node) -> void: at(m, Route.STAGE_S[-1] - 120.0, 9.0)}))
	out.append(scene(g, "About to win a road", "End this trip: 60% of Thika Road, and a prize from the SACCO.", {"point": "fleet", "kind": "drive", "rain": 0, "before": func(c: Career) -> void: c.empire.turf.share = {"kasarani": 59.6}, "after": func(m: Node) -> void: at(m, Route.STAGE_S[-1] - 120.0, 9.0)}))
	out.append(scene(g, "The leader's bay", "Coming into Pangani, where bay 1 has your name.", {"point": "boss", "kind": "drive", "rain": 0, "before": func(c: Career) -> void: c.rename(c.cars[0].uid, "Malaika"), "after": func(m: Node) -> void: at(m, Route.STAGE_S[1] - 60.0, 9.0)}))
	for i in Convoy.EVENTS.size():
		var e: Array = Convoy.EVENTS.values()[i]
		out.append(scene(g, e[0], "Two crews follow you. Keep the line together.", {"point": "boss", "kind": "convoy2", "rain": 0, "before": func(c: Career) -> void: c.empire.convoy.led = i}))
	out.append(scene(g, "Convoy of four, arriving", "Three crews behind you, 120 metres from the wedding.", {"point": "boss", "kind": "convoy3", "rain": 0, "after": func(m: Node) -> void: at(m, Route.STAGE_S[-1] - 120.0, 9.0)}))
	out.append(scene(g, "An invitation", "The invitation as it comes on the Work page.", {"point": "boss"}))
	out.append(scene(g, "Villa to buy", "The largest home, with a show yard for restored cars.", {"point": "boss", "before": func(c: Career) -> void:
		c.home = 3
		c.money = 900000, "after": func(m: Node) -> void: m.career_ui.open("property")}))
	out.append(scene(g, "Everything large is yours", "Villa, petrol station and SACCO office, and what each brings in.", {"point": "all", "after": func(m: Node) -> void: m.career_ui.open("property")}))
	out.append(scene(g, "Your own petrol station", "Fill up at half price, under your own sign.", {"point": "all", "kind": "roam", "rain": 0, "route": "rongai", "after": func(m: Node) -> void: at(m, Route.STAGE_S[3] - 40.0)}))
	out.append(scene(g, "Leave for another city", "Choose Mombasa or Kisumu, and the one skill you keep.", {"point": "boss", "after": func(m: Node) -> void:
		EmpireUi.page = "routes"
		turn_to(m, "staff", "Another city")}))
	for id: String in ["mombasa", "kisumu"]:
		var city: Array = Route.CITIES[id]
		out.append(scene(city[0], "First day in %s" % city[0], "A licence, KSh %d and one skill. Nairobi sends money." % Cities.POCKET, {"city": id, "before": func(c: Career) -> void:
			c.trips = 0
			c.trust = 0
			c.money = Cities.POCKET
			c.standing.xp = 0
			c.standing.days = 0
			c.empire.skills.kept = ["hands"]
			c.empire.cities.behind = ["nairobi"]}))
		for road: String in city[1]:
			for back: bool in [false, true]:
				out.append(scene(city[0], "%s, %s" % [city[1][road].name, "back in the evening" if back else "out by day"], city[1][road].about, {"city": id, "point": "fleet", "kind": "drive", "rain": 0, "route": road, "back": back}))
		var shore: Array = {"mombasa": ["Beach road", "sea"], "kisumu": ["Lake road", "lake"]}[id]
		for wet: bool in [false, true]:
			out.append(scene(city[0], "%s, %s" % [shore[0], "in the rain" if wet else "in the sun"], "Right where the water begins.", {"city": id, "point": "fleet", "kind": "drive", "rain": int(wet), "route": Route.CITIES[id][2], "after": func(m: Node) -> void: at(m, first(shore[1]) + 40.0)}))
		out.append(scene(city[0], "Parts of a hidden car", "Dhahabu, found broken. Its parts lie along these roads.", {"city": id, "point": "fleet", "before": func(c: Career) -> void: _wreck(c, "dhahabu"), "after": func(m: Node) -> void: turn_to(m, "garage", "It doesn't run yet")}))


# ---- Helpers

## Opens a page of the career screen and scrolls to the line that holds these words.
static func turn_to(m: Node, tab: String, words: String) -> void:
	m.career_ui.open(tab)
	var tree := m.get_tree()
	for i in 3:
		await tree.process_frame
	if not is_instance_valid(m):
		return
	for l: Label in m.career_ui._list.find_children("*", "Label", true, false):
		if words.to_lower() in l.text.to_lower():
			m.career_ui._scroll.scroll_vertical = int(l.global_position.y - m.career_ui._list.global_position.y) - 60
			return


static func crew(m: Node, page: String) -> void:
	EmpireUi.page = page
	m.career_ui.open("staff")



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
	t.at_stage = -1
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


## Puts cars beside and behind the player, these many metres ahead of it, in the lane of your choice.
static func beside(m: Node, places: Array, lane := Route.LANE_INNER) -> void:
	var some: Array = m.traffic.cars.filter(func(c: Dictionary) -> bool: return c.dir == 1 and c.kind != "boda" and not c.has("spare") and not c.has("jam") and not c.has("own"))
	for i in some.size():
		var c: Dictionary = some[i]
		c.s = m.player.s + (float(places[i]) if i < places.size() else 120.0 + i * 25.0)
		if i < places.size():
			c.lane = lane
			c.d = lane
			c.want = 13.0
			c.v = 13.0


## This many people on board; those without a seat stand.
static func fill(m: Node, people: int) -> void:
	var t: Trip = m.trip
	t.aboard.clear()
	for i in people:
		var who := Vehicles.person(t.rng)
		t.aboard.append({"dest": t.last_stage, "late": false, "paid": 60, "seat": i + 1, "look": who.mesh, "size": who.scale.x, "standing": i >= t.seats})
		who.free()


## Coming up to the police, who will want to see you.
static func police(m: Node, people: int) -> void:
	PoliceStop.always = 1
	at(m, Route.POLICE_S - 150.0, 13.0)
	fill(m, people)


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
