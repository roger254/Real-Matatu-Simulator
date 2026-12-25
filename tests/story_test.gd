extends SceneTree
## The phone, story and reasons to come back: godot --headless --fixed-fps 60 --path . -s tests/story_test.gd

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func fresh(money := 0) -> Career:
	PoliceStop.always = 0
	Career.test_path = "user://story_test.json"
	DirAccess.remove_absolute(Career.test_path)
	var c := Career.new()
	c.money = money
	return c


func trip(more := {}) -> Dictionary:
	var r := {"fares": 1700, "tips": 100, "fines": 0, "offences": [], "comfort": 95.0, "target": 1200, "carried": 25, "stages": 4, "stages_on_time": 4, "knocks": 0, "time": 240.0}
	r.merge(more, true)
	return r


func again() -> Career:
	var c := Career.new()
	c.load_save()
	return c


func _initialize() -> void:
	Story.test_now = at(2027, 2, 10)
	_jobs()
	_family()
	_chama()
	_week()
	_calendar()
	_back()
	_titles()
	_chapters()
	_damage()
	await _screens()
	print("%d failed" % bad)
	quit(1 if bad else 0)


func _jobs() -> void:
	var c := fresh()
	c.finish_shift(1.0, 0, 9)
	var j := c.story.jobs
	ok(j.slots.size() == 3 and j.slots.all(func(s: Dictionary) -> bool: return CrewJobs.JOBS[s.id][5] == "shift"), "a conductor gets three conductor jobs after the first shift")
	c.finish_shift(1.0, 0, 9)
	c.finish_shift(1.0, 0, 9)
	ok(j.ready() == 3, "good shifts finish them")
	ok(c.story.summary().size() == 1 and c.story.summary()[0].contains("collect KSh"), "the result screen says so in one line")
	var had := c.money
	var id: String = j.slots[0].id
	var pay: int = j.slots[0].pay
	j.collect(c, id)
	ok(c.money == had + pay and j.slots.size() == 2, "collecting pays once")
	j.collect(c, id)
	ok(c.money == had + pay, "and only once")
	c.finish_shift(0.0, 0, 0)
	ok(j.slots.size() == 3, "a new one comes the next morning")
	c = fresh()
	c.licensed = true
	j = c.story.jobs
	j.morning(c)
	ok(j.slots.size() == 3 and not j.slots.any(func(s: Dictionary) -> bool: return s.id == "explore"), "a hired driver gets driving jobs only")
	j.slots.assign([{"id": "eggs", "done": 0, "pay": 250}, {"id": "clean", "done": 0, "pay": 300}])
	c.finish_trip(trip({"comfort": 60.0}))
	ok(j.slots[0].done == 0 and j.slots[1].done == 1, "each job counts its own thing")
	c.finish_trip(trip({"carried": 0}))
	ok(j.slots[1].done == 1, "driving about empty finishes nothing")
	for i in 20:
		c.finish_trip(trip({"comfort": 60.0}))
	ok(j.slots.any(func(s: Dictionary) -> bool: return s.id == "eggs"), "an unfinished job never runs out")
	var before := j.slots.map(func(s: Dictionary) -> String: return s.id)
	j.swap(c, "eggs")
	ok(j.slots.size() == 3 and not j.slots.any(func(s: Dictionary) -> bool: return s.id == "eggs") and j.swaps == 0, "one can be turned down (%s)" % [before])
	ok(again().story.jobs.save() == j.save(), "jobs come back after saving")


func _family() -> void:
	var c := fresh(5000)
	var f := c.story.family
	ok(not f.calling(c), "Mum gives you time to settle in")
	c.finish_shift(1.0, 0, 5)
	c.finish_shift(1.0, 0, 5)
	ok(f.calling(c), "then she rings")
	var tips := c.tip_factor()
	var had := c.money
	ok(f.send(c, 200) == 200 and f.saved == 200 and c.money == had - 200, "money goes home")
	ok(f.send(c, 5000) == 800 and f.step == 1 and f.saved == 0, "never more than the plan needs")
	ok(is_equal_approx(c.tip_factor(), tips + Family.TIPS), "a finished plan raises tips")
	c.money = 10
	ok(f.send(c, 200) == 0 and c.money == 10, "nothing goes without money")
	ok(again().story.family.save() == f.save(), "home comes back after saving")
	c.money = 999999
	while not f.finished():
		f.send(c, 20000)
	ok(f.sent == Family.PLANS.reduce(func(n: int, p: Array) -> int: return n + p[1], 0) and f.message() != "" and f.send(c, 200) == 0, "it ends when everything is paid for")


func _circle(c: Career, pay: bool) -> void:
	var g := c.story.chama
	while g.on:
		if pay:
			g.pay(c)
		var told: Array[String] = []
		g.after_work(c, told)


func _chama() -> void:
	var c := fresh(1000)
	var g := c.story.chama
	ok(not g.join(c, 300), "big pots need trust")
	ok(g.join(c, 100), "the small one is open")
	_circle(c, true)
	ok(c.money == 1040 and g.trust == 3 and g.circles == 1, "paying every round gives it all back and a little more")
	for i in 30:
		c.money = 5000
		g.trust = 3
		g.join(c, 300)
		_circle(c, false)
		var worst := c.money + g.trust * 0 - g.owed
		if worst != 5000 or g.trust != 0:
			ok(false, "never paying is no way to get rich: %d, owed %d" % [c.money, g.owed])
		g.settle(c)
	ok(not g.on and g.owed == 0 and c.money == 5000, "never paying gains nothing in 30 circles, and costs all the trust")
	ok(g.join(c, 100), "trust can be earned back from nothing")
	g.pay(c)
	ok(again().story.chama.save() == g.save(), "the group comes back after saving")



## Noon in Nairobi.
func at(y: int, m: int, d: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 9, "minute": 0, "second": 0}))


func _week() -> void:
	var mon := at(2027, 2, 8)
	ok(Weekly.number(mon) == Weekly.number(at(2027, 2, 14)) and Weekly.number(mon) == Weekly.number(at(2027, 2, 7)) + 1, "a week runs from Monday to Sunday")
	ok(Weekly.days_left(mon) == 7 and Weekly.days_left(at(2027, 2, 14)) == 1, "and says how many days are left")
	var seen := {}
	for n in range(Weekly.number(mon), Weekly.number(mon) + 15):
		seen["%d %d" % [n % 5, Weekly.direction(n)]] = true
	ok(seen.size() == 15, "fifteen weeks without a repeat")
	var c := fresh()
	c.licensed = true
	var w := c.story.weekly
	while Weekly.number(Story.test_now) % 5 != 0 or Weekly.direction(Weekly.number(Story.test_now)) != 0:
		Story.test_now += 7 * Weekly.DAY
	c.finish_trip(trip({"comfort": 94.0}))
	ok(w.best == 94 and w.stars == 2, "a gentle trip wins two stars")
	var bill: Array = c.finish_trip(trip({"comfort": 100.0})).bill
	ok(w.stars == 3 and bill.any(func(b: Array) -> bool: return b[0] == "Weekly challenge stars" and b[1] == 1200), "a better one wins and pays the third")
	bill = c.finish_trip(trip({"comfort": 100.0})).bill
	ok(not bill.any(func(b: Array) -> bool: return b[0] == "Weekly challenge stars"), "stars pay once")
	ok(w.share_text().contains("100% comfort ★★★"), "the result can be shared")
	ok(again().story.weekly.save() == w.save(), "it comes back after saving")
	Story.test_now += 7 * Weekly.DAY
	w.turn_page()
	ok(w.best == 0 and w.stars == 0 and w.total == 3, "a new week starts fresh and won stars stay")
	Story.test_now = at(2027, 2, 10)


func _calendar() -> void:
	var want := {[2026, 12, 25]: "christmas", [2026, 12, 18]: "home", [2027, 1, 1]: "new_year", [2027, 1, 4]: "school", [2027, 3, 9]: "idd", [2027, 3, 26]: "easter", [2027, 3, 29]: "easter",
		[2027, 3, 30]: "payday", [2027, 5, 1]: "labour", [2027, 5, 3]: "school", [2027, 6, 1]: "madaraka", [2027, 8, 30]: "school", [2027, 10, 10]: "mazingira", [2027, 10, 20]: "mashujaa", [2027, 12, 12]: "jamhuri", [2027, 2, 10]: "", [2028, 4, 14]: "easter"}
	for d: Array in want:
		ok(KenyaCalendar.on(d[0], d[1], d[2]) == want[d], "%d-%02d-%02d is %s" % [d[0], d[1], d[2], want[d] if want[d] != "" else "an ordinary day"])
	ok(KenyaCalendar.today(int(Time.get_unix_time_from_datetime_string("2027-05-31T21:30:00"))) == "madaraka", "the day begins at midnight in Nairobi")
	Story.test_now = at(2027, 6, 1)
	var c := fresh()
	c.licensed = true
	var bill: Array = c.finish_trip(trip()).bill
	ok(bill.any(func(b: Array) -> bool: return b[0].begins_with("Madaraka Day") and b[1] == 255), "a holiday pays on the bill")
	Story.test_now = at(2027, 2, 10)
	ok(not c.finish_trip(trip()).bill.any(func(b: Array) -> bool: return b[0].begins_with("Madaraka Day")), "and an ordinary day does not")


func _back() -> void:
	var c := fresh()
	c.licensed = true
	c.finish_trip(trip())
	Story.test_now += 2 * Weekly.DAY
	var d := again()
	d.story.arrive(d, 0)
	ok(d.story.comeback.job == 0, "two days away is nothing special")
	d.store()
	Story.test_now += 9 * Weekly.DAY
	d = again()
	d.waiting_money = -500
	d.story.arrive(d, -300)
	ok(d.story.comeback.away == 9 and d.story.comeback.job > 0 and d.waiting_money == -200, "after nine days Otis has a job, and covers what the crews lost")
	ok(again().story.comeback.job > 0, "the job waits if you close the game")
	d.finish_trip(trip({"carried": 0}))
	ok(d.story.comeback.job > 0, "an empty drive does not use it up")
	ok(d.finish_trip(trip()).bill.any(func(b: Array) -> bool: return b[0] == "Otis's welcome back job"), "the next trip pays it")
	ok(d.story.comeback.job == 0, "once")
	var n := Career.new()
	n.story.arrive(n, 0)
	ok(n.story.comeback.job == 0, "a new player is not welcomed back")
	Story.test_now = at(2027, 2, 10)


func _titles() -> void:
	var c := fresh()
	c.licensed = true
	var t := c.story.titles
	for i in 9:
		c.finish_trip(trip())
	ok(t.earned.is_empty(), "nine clean trips earn nothing yet")
	c.finish_trip(trip())
	ok("clean" in t.earned and t.shown() == "Clean Sheet" and c.story.told.has("New title: Clean Sheet"), "the tenth earns a title, worn at once")
	c.trips = 60
	t.check(c)
	t.wear(c, "road", 1)
	ok(t.shown() == "Queen of Thika Road", "a title can have more than one form")
	t.wear(c, "fleet")
	ok(t.worn == "road", "only earned ones can be worn")
	ok(again().story.titles.save() == t.save(), "titles come back after saving")
	for id: String in Titles.ALL:
		ok(Titles.need(id) > 0 and t.progress(c, id) >= 0, "%s can be earned" % Titles.forms(id)[0])



## A trip that meets every goal, so the story can be played through.
func _chapters() -> void:
	for ch: Dictionary in Chapters.ALL:
		ok(Workshop.COLOURS[ch.paint][2] == ch.id and not ch.steps[-1].has("goal"), "%s has a paint and an end" % ch.name)
		for i in ch.steps.size() - 1:
			ok(ch.steps[i].need > 0 and ch.steps[i].do != "", "    part %d has something to do" % (i + 1))
	Story.test_now = at(2026, 12, 25)
	var c := fresh(50000)
	var s := c.story.chapters
	ok(not s.waiting(c), "the story waits for the licence")
	c.licensed = true
	c.trust = 9
	c.buy_car(CarData.FIRST, false)
	ok(s.waiting(c), "then the first message comes")
	c.finish_trip(trip())
	ok(s.step == 0, "work before reading it does not count")
	s.read = true
	c.finish_trip(trip())
	ok(s.step == 0, "nor before answering")
	s.choose(c, 1)
	c.finish_trip(trip())
	ok(s.step == 1 and not s.read, "then one trip moves the story on")
	ok(again().story.chapters.save() == s.save(), "it comes back after saving")
	ok(not c.paint(c.cars[0].uid, "golden"), "the paint is locked until the end")
	var shop := c.workshop
	ok(not shop.open_colour("golden") and shop.open_colour("blue"), "and the workshop hides it, but not the ones for sale")
	ok(not c.fit_parts(c.cars[0].uid, {"accent": "golden"}), "it is refused as a second colour too")
	_play_chapter(c)
	ok(s.done == ["photo"] and s.current().is_empty(), "the next chapter waits for its month")
	var had := c.money
	ok(c.paint(c.cars[0].uid, "golden") and c.money == had and not c.paint(c.cars[0].uid, "chalk"), "the earned paint is free")
	ok(shop.open_colour("golden") and shop.cost(c.cars[0], "accent", "golden") == 0 and c.fit_parts(c.cars[0].uid, {"accent": "golden"}) and c.money == had, "in every place a colour goes")
	ok(shop.cost(c.cars[0], "paint", "blue") > 0, "other colours still cost money")
	ok(again().cars[0].paint == "golden" and again().workshop.open_colour("golden"), "and it stays earned after saving")
	Story.test_now = at(2027, 9, 1)
	ok(s.current().id == "teacher", "a player who comes late finds the old chapters open")
	_play_chapter(c)
	_play_chapter(c)
	ok(s.done.size() == 3 and s.current().is_empty(), "every chapter can be finished")
	ok(again().story.chapters.save() == s.save(), "and that is saved too")
	Story.test_now = at(2027, 2, 10)


func _play_chapter(c: Career) -> void:
	var s := c.story.chapters
	var id: String = s.current().id
	var n := 0
	while not id in s.done and n < 60:
		s.read = true
		s.choose(c, 0)
		if s.at_end():
			s.finish(c)
		else:
			c.finish_trip(trip())
		n += 1


func _damage() -> void:
	for junk: String in ["7", "[]", "null", '{"slots":[{"id":"eggs","done":-9},{"id":"eggs"},{"id":3},4],"swaps":"x"}', '{"step":99,"saved":-4,"read":"a"}', '{"on":true,"stake":7,"order":[0,0,1,2],"turn":44,"trust":-1}']:
		var f := FileAccess.open(Career.test_path, FileAccess.WRITE)
		f.store_string('{"version":2,"trips":20,"shifts":6,"crew_jobs":%s,"family":%s,"chama":%s,"weekly":%s,"comeback":%s,"titles":%s,"chapters":%s,"radio":%s}' % [junk, junk, junk, junk, junk, junk, junk, junk])
		f.close()
		var c := again()
		c.licensed = true
		c.finish_trip(trip())
		ok(c.story.family.message() != "" and c.story.jobs.slots.size() == 3 and not c.story.chama.on, "a damaged phone is mended: " + junk.left(30))


func _screens() -> void:
	fresh()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await physics_frame
	var c: Career = main.career
	var ui: CareerUi = main.career_ui
	ok(PhoneUi.tab(c).is_empty(), "no phone before the first shift")
	c.licensed = true
	c.money = 9000
	for i in 6:
		c.finish_trip(trip())
	for a: Array in PhoneUi.APPS:
		PhoneUi.app = a[0]
		ui.open("phone")
		await process_frame
		ok(ui._list.get_child_count() > 1, "the %s app opens" % a[1])
	c.story.chama.join(c, 100)
	ui.open("phone")
	await process_frame
	ok(ui._list.get_child_count() > 1, "and a running chama")
	Story.test_now = at(2027, 6, 1)
	c.story.comeback.job = 700
	ui.open("work")
	await process_frame
	main.career_ui.work_pressed.emit("drive")
	await process_frame
	ok(main.world.get_children().any(func(n: Node) -> bool: return n is Decorations), "flags are up on Madaraka Day")
	ok(main.trip.more_waiting == 2 + main.career.standing.tier()[3], "and more people wait")
	var r: TownRadio = main.town
	Story.test_now = at(2027, 2, 10)
	c.story.comeback.job = 0
	main.trip.at_stage = -1
	r.begin()
	r.step(TownRadio.FIRST - 1.0)
	ok(r.recent.is_empty(), "the radio waits a little")
	r.step(2.0)
	ok(r.recent.size() == 1 and r._box.visible and r._words.text.contains("new driver"), "then greets you: " + r.recent[0])
	main.rules.caught.append({"id": "red", "label": "x", "fine": 1, "points": 0})
	r.step(TownRadio.SHOWN)
	r.step(0.1)
	ok(r.recent[0].contains("Thika Road"), "news of a fine comes at once: " + r.recent[0])
	var lines := {}
	for i in 60:
		r.step(TownRadio.GAP)
		r.step(0.1)
		lines[r.recent[0]] = true
	ok(lines.size() >= TownRadio.CHAT.size() + 1 and r.recent.size() == 4, "it does not repeat itself (%d lines)" % lines.size())
	c.story.radio_on = false
	r.begin()
	var last: String = r.recent[0]
	r.step(100.0)
	ok(not r._box.visible and r.recent[0] == last, "and can be switched off")
	c.store()
	ok(not again().story.radio_on, "for good")
