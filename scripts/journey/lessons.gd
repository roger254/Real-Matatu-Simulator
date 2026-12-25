class_name Lessons
## What Otis explains, each thing once, at the moment it first matters. To add one: a line in ALL, a case in now(), and
## when it points at something new, a name in Coach.spot().
##   at     "dream", "shift", "drive", "roam" or "menu": where it can come up
##   say    the words. {names} are filled in by words()
##   spot   what lights up, see Coach.spot()
##   stop   the drive stands still until the player has read it
##   until  the player's own action that ends it, see did(). Without one it ends with the button, or by itself after a while
##   go     for the menu: the page that the second button opens
##   soon   does not wait for the pause between two lessons

const ALL := {
	# The dream: the controls, one at a time, each until it has been done.
	"gas": {"at": "dream", "say": "Hold the green one. She flies!", "spot": "gas", "until": "gas"},
	"steer": {"at": "dream", "say": "{steer}", "spot": "steer", "until": "steer"},
	"brake": {"at": "dream", "say": "Now the red one. Early and gently, that is the whole art.", "spot": "brake", "until": "brake"},
	"horn": {"at": "dream", "say": "Tap the horn. Let Thika Road hear you!", "spot": "horn", "until": "horn"},
	"radio": {"at": "dream", "say": "The note changes the music.", "spot": "radio", "until": "radio"},
	"menu": {"at": "dream", "say": "The yellow button stops everything, at any time.", "spot": "pause"},

	# The first days as a conductor.
	"call": {"at": "shift", "say": "Karibu! I drive, you take the money. First we fill the seats: call out where we are going, with the right fare.", "spot": "fares", "stop": true, "soon": true},
	"fare": {"at": "shift", "say": "{fare}", "spot": "fares", "stop": true, "soon": true},
	"tags": {"at": "shift", "say": "The tags over their heads tell you who still has to pay. Yellow has not paid, green has. Tap anybody to serve them next.", "spot": "tags", "stop": true},
	"owed": {"at": "shift", "say": "That was too little change. The orange tag stays until you give them the rest.", "spot": "owed", "stop": true, "soon": true},
	"paid": {"at": "shift", "say": "Some try to ride for free. Remember who has already given you money.", "spot": "fares", "stop": true, "soon": true},
	"leaving": {"at": "shift", "say": "\"Next stop\" on a tag means they get off soon. Take their money first.", "spot": "leaving", "stop": true},
	"brave": {"at": "shift", "say": "You know the work now, so here are two more buttons. Let people stand, or make me hurry. Both pay you extra, but if the police stop us, you pay.", "spot": "brave", "stop": true},

	# Driving.
	"board": {"at": "drive", "say": "Stand still in the bay and they get in by themselves. Each one pays a fare.", "spot": "seats", "until": "boarded", "soon": true},
	"target": {"at": "drive", "say": "This matatu is not yours. The owner wants KSh {target} from today's fares, and whatever is above that is your pay.", "spot": "money", "stop": true, "soon": true},
	"start": {"at": "drive", "say": "Enough people? Then hold the green one and pull out.", "spot": "gas", "until": "rolling", "soon": true},
	"next": {"at": "drive", "say": "Up here is the next stop and how far it is. Get there before the time runs out and you are paid extra.", "spot": "next", "stop": true},
	"comfort": {"at": "drive", "say": "This bar is how your passengers feel. Hard braking and sharp turns lower it. A calm ride brings tips.", "spot": "comfort", "stop": true},
	"limit": {"at": "drive", "say": "Your speed, and what is allowed here. When the number turns red you can be fined.", "spot": "speed", "stop": true},
	"bay": {"at": "drive", "say": "There is the stage. Slow down, keep left, and stop inside the bay.", "spot": "brake", "stop": true, "soon": true},
	"served": {"at": "drive", "say": "That is the job: some get off, others get in. Drive on when you are ready.", "spot": "seats", "stop": true},
	"bump": {"at": "drive", "say": "A speed bump ahead. Take it under 28, or heads hit the roof.", "spot": "brake", "stop": true, "soon": true},
	"light": {"at": "drive", "say": "Red light. Stop before the line, or it goes on your driving record.", "spot": "brake", "stop": true, "soon": true},
	"signal": {"at": "drive", "say": "Before you move over, tap the arrow for that side. Drivers with enough room let you in. When it says Wait, somebody is too close to stop.", "spot": "signals", "stop": true},
	"missed": {"at": "drive", "say": "You drove past somebody's stop. They get off at the next one, and they are not happy.", "spot": "next", "stop": true},
	"jam": {"at": "drive", "say": "Here you can leave the main road. Read how the traffic is ahead: in a jam the back road is quicker, but it is rough.", "spot": "offer", "stop": true, "soon": true},
	"more": {"at": "drive", "say": "Every seat is taken. The plus lets one more person stand. It pays, but the police count heads.", "spot": "more", "stop": true},
	"wrong": {"at": "drive", "say": "These people want to go somewhere else. Take them and they pay, but it costs you your good name.", "spot": "wrong", "stop": true},
	"ask": {"at": "drive", "say": "A passenger wants something from you. The right answer makes the ride better.", "spot": "ask", "stop": true, "soon": true},
	"wave": {"at": "drive", "say": "Somebody is waving between two stages. Stopping for them pays, but it is not allowed.", "spot": "", "stop": true},
	"police": {"at": "drive", "say": "The police are waving you down. Pull over calmly. When everything is in order, it costs nothing.", "spot": "police", "stop": true, "soon": true},
	"rain": {"at": "drive", "say": "Rain. You need more road to stop, and the puddles hide potholes that damage the car.", "spot": "", "stop": true},
	"music": {"at": "drive", "say": "The passengers want other music at this hour. Tap the note until they like it, and they tip more.", "spot": "radio", "stop": true},
	"place": {"at": "drive", "say": "There is something to do here. You can always drive on.", "spot": "place", "stop": true},
	"map": {"at": "drive", "say": "Tap the small map to see the whole city. You can pick a place there and follow the way to it.", "spot": "map", "stop": true},
	"hand": {"at": "drive", "say": "The P is the hand brake. It stops you at once when you need it, but pull it at speed and everybody shouts at you.", "spot": "hand", "stop": true},
	"engine": {"at": "drive", "say": "Waiting here for a while? Switch the engine off with this button, and it burns no fuel. Tap again to start.", "spot": "engine", "stop": true},
	"fuel": {"at": "drive", "say": "This bar is your fuel, and it is running low. Stop at a stage with a petrol station and fill up. The timetable allows for it.", "spot": "fuel", "stop": true},
	"night": {"at": "drive", "say": "Night work. The fares are higher, but you see less and you get tired.", "spot": "", "stop": true, "soon": true},
	"roam": {"at": "roam", "say": "No passengers and no clock. Go where you like, and look between the houses: old cars are hidden out here.", "spot": "round", "stop": true, "soon": true},

	# At home, between drives.
	"home": {"at": "menu", "say": "You were dreaming! Good morning. This is my couch, and that is your first job. Come, I will show you.", "spot": "objective"},
	"payday": {"at": "menu", "say": "Your first pay! {pay}. Do one more shift with me and I put in the rest for your licence.", "spot": "objective"},
	"exam": {"at": "menu", "say": "You have worked hard. Give what you have and I pay the rest. Go and get that licence.", "spot": "objective"},
	"driver": {"at": "menu", "say": "Look at you, a real driver! The owner lends you his matatu. Drive as if your mother is on board.", "spot": "objective"},
	"hustle": {"at": "menu", "say": "A side job is a promise for one trip. Keep it and you are paid extra. You can also go without.", "spot": ""},
	"wish": {"at": "menu", "say": "Now, what are you saving for? Choose one thing, and after every trip you see how near it is.", "spot": "objective"},
	"phone": {"at": "menu", "say": "Your phone is ringing. Family, friends and small jobs all come in there.", "spot": "tab:phone", "go": "phone"},
	"name": {"at": "menu", "say": "People talk about how you drive. A good name brings discounts and fuller stages. New levels open new roads.", "spot": ""},
	"buy": {"at": "menu", "say": "You have the deposit, and they trust you. You could have a matatu of your own today!", "spot": "", "go": "buy"},
	"garage": {"at": "menu", "say": "Your own matatu! Repair it, make it faster and paint it in the garage. Fuel and the SACCO are yours to pay now.", "spot": "tab:garage", "go": "garage"},
	"worn": {"at": "menu", "say": "Your matatu is getting worn. Repair it before it leaves you standing by the road.", "spot": "tab:garage", "go": "garage"},
	"crew": {"at": "menu", "say": "One of your matatus is standing still. Hire a driver and a conductor, and it earns while you do something else.", "spot": "tab:staff", "go": "staff"},
	"property": {"at": "menu", "say": "You have a little money. A better home brings tips, and a shop at the stage earns while you drive.", "spot": "tab:property", "go": "property"},
	"boost": {"at": "menu", "say": "You have double XP! Every trip and shift counts twice until the clock runs out, and it only runs while you work. Send money home or help people, and you get more.", "spot": "tab:record"},
	"estate": {"at": "menu", "say": "Now you think like a boss. Your own garage, a petrol station, a SACCO office: large things that change what every trip costs you.", "spot": "tab:property", "go": "property"},
	"points": {"at": "menu", "say": "That offence is on your record. Too many points and you lose the licence for a while. Clean trips take them off again.", "spot": "tab:record", "go": "record"},
}


## Whether a lesson fits this very moment.
static func now(id: String, m: Node) -> bool:
	var c: Career = m.career
	var t: Trip = m.trip
	var p: Player = m.player
	var g: ConductorGame = m.conductor
	var known: Dictionary = c.journey.known
	match id:
		"gas": return true
		"steer": return known.has("gas")
		"brake": return known.has("steer")
		"horn": return known.has("brake")
		"radio": return known.has("horn")
		"menu": return known.has("radio")

		"call": return g.question.get("kind", "") == "call"
		"fare": return g.question.is_empty() and not g.queue.is_empty() and not g.queue[0].owed and g.queue[0].given > g.queue[0].fare
		"tags": return known.has("fare") and g.question.is_empty() and g.asked >= 2 and not g.queue.is_empty() and g.inside()
		"owed": return g.question.is_empty() and g.queue.any(func(q: Dictionary) -> bool: return q.owed)
		"paid": return g.question.get("kind", "") == "paid"
		"leaving": return known.has("tags") and g.question.is_empty() and t.at_stage < 0 and g.inside() and g.queue.any(func(q: Dictionary) -> bool: return q.dest <= t.next_stage)
		"brave": return c.shifts > 0 and g.question.is_empty() and g.asked >= 2

		"board": return t.at_stage == 0 and p.kmh() < 1.5 and not t.waiting[0].is_empty()
		"target": return t.target > 0 and t.aboard.size() >= 5 and p.kmh() < 1.5
		"start": return c.trips == 0 and t.at_stage == 0 and p.kmh() < 1.5 and (t.waiting[0].is_empty() or t.aboard.size() >= t.seats)
		"next": return t.at_stage < 0 and p.s > Route.STAGE_S[0] + 55.0 and _far(t, p) > 200.0
		"comfort": return known.has("next") and t.at_stage < 0 and p.kmh() > 12.0 and _far(t, p) > 200.0
		"limit": return p.kmh() > Route.limit_at(p.s) - 6.0
		"bay": return t.at_stage < 0 and p.kmh() > 8.0 and _far(t, p) < 135.0 and _far(t, p) > 60.0
		"served": return t.at_stage > 0 and t.at_stage < t.last_stage and p.kmh() < 1.5 and t.next_stage > t.at_stage and not t.aboard.any(func(a: Dictionary) -> bool: return a.dest <= t.at_stage)
		"bump": return p.kmh() > 24.0 and Route.BUMPS.any(func(b: float) -> bool: return b - p.s > 32.0 and b - p.s < 75.0)
		"light": return p.kmh() > 15.0 and m.world.signs.stop_in(p.s + p.length * 0.5, 1, p.speed) < 65.0 and m.world.signs.stop_in(p.s + p.length * 0.5, 1, p.speed) > 25.0
		"signal": return c.trips > 0 and t.at_stage > 0 and t.at_stage < t.last_stage and p.kmh() < 1.5 and t.next_stage > t.at_stage
		"missed": return t.aboard.any(func(a: Dictionary) -> bool: return a.late)
		"jam": return m.hud._offer.visible and m.hud._offer.size.y < 400.0
		"more": return c.trips > 0 and m.hud._pads["more"].visible
		"wrong": return t.riders != null and t.riders._panel != null and t.riders._panel.is_visible_in_tree()
		"ask": return t.extras.any(func(x: TripExtra) -> bool: return x is Requests and x.asking())
		"wave": return c.trips > 0 and known.has("served") and t.aboard.size() < t.seats and p.kmh() > 10.0 and t.hailers.any(func(h: Dictionary) -> bool: return h.s - p.s > 35.0 and h.s - p.s < 80.0)
		"police": return m.police._ask.is_visible_in_tree()
		"rain": return m.weather.raining and p.kmh() > 10.0 and t.at_stage < 0
		"music": return c.trips > 0 and m.radio.station != "off" and m.radio.station != Radio.OWN and not m.radio.fits() and t.aboard.size() > 2 and t.at_stage < 0
		"place": return m.places.card.is_visible_in_tree()
		"map": return c.trips > 1 and known.has("next") and t.at_stage < 0 and p.kmh() > 10.0 and _far(t, p) > 200.0
		"hand": return c.trips > 0 and known.has("served") and t.at_stage < 0 and p.kmh() > 15.0 and _far(t, p) > 200.0
		"engine": return c.trips > 1 and known.has("served") and t.at_stage > 0 and p.kmh() < 1.5 and p.running
		"fuel": return m.places.fuel.counts() and m.places.fuel.share() < 0.3
		"night": return m.night_shift
		"roam": return m.roam != null and p.kmh() > 5.0

		"home": return c.shifts == 0 and not c.licensed
		"payday": return c.shifts == 1 and not c.licensed
		"exam": return c.shifts >= Journey.HELPS_AFTER and not c.licensed
		"driver": return c.licensed and c.trips == 0
		"hustle": return m.career_ui._picking
		"wish": return Journey.step(c) == "dream"
		"phone": return c.trips > 0 and c.story.unread(c) > 0
		"name": return c.trips > 2 and c.standing.rep > 32
		"buy": return c.can_drive() and not c.is_owner() and c.trust >= Career.TRUST_NEEDED and c.money >= c.deposit(CarData.FIRST)
		"garage": return c.is_owner()
		"worn": return known.has("garage") and c.cars.any(func(x: Dictionary) -> bool: return x.wear > 45.0)
		"crew": return c.cars.filter(func(x: Dictionary) -> bool: return c.can_work(x)).size() > 1 and c.staff.is_empty()
		"property": return known.has("wish") and c.trips > 4 and c.money >= Career.HOMES[1][1] and c.home == 0
		"boost": return c.story.boost.on()
		"estate": return c.is_owner() and known.has("property") and Estate.owned(c) == 0 and c.money >= 100000
		"points": return c.points > 0
	return false


## The player has done what the lesson asked for.
static func did(what: String, m: Node) -> bool:
	match what:
		"gas": return m.hud.gas
		"steer": return absf(m.hud.steer) > 0.25
		"brake": return m.hud.brake
		"boarded": return m.trip.aboard.size() >= 5 or m.trip.at_stage < 0
		"rolling": return m.player.kmh() > 12.0
	return false        # "horn" and "radio" are told to the coach by their buttons


static func words(id: String, m: Node) -> String:
	var say: String = ALL[id].say
	match id:
		"steer":
			return {"arrows": "The arrows steer. Go round them all!", "wheel": "Slide your thumb on the wheel to steer. Go round them all!",
				"tilt": "Turn the phone like a steering wheel. Go round them all!"}[Controls.working()]
		"fare":
			var q: Dictionary = m.conductor.queue[0]
			var back: int = q.given - q.fare
			if Help.fares == "easy":
				return "The fare is KSh %d and they gave you %d. Tap the button, and %d goes back to them." % [q.fare, q.given, back]
			if Help.fares == "normal":
				return "The fare is KSh %d and they gave you %d. Make up %d from notes and coins, then \"Give change\". You can make this easier or harder in Settings." % [q.fare, q.given, back]
			return "The fare is KSh %d and they gave you %d, so %d goes back. Tap notes until your change is right, then \"Give change\"." % [q.fare, q.given, back]
		"target": return say.format({"target": Career.cash(m.trip.target)})
		"payday": return say.format({"pay": CareerUi.ksh(m.career.money)})
	return say


static func _far(t: Trip, p: Player) -> float:
	return Route.STAGE_S[mini(t.next_stage, Route.STAGE_S.size() - 1)] - p.s
