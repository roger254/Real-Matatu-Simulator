extends SceneTree
## Replays, videos and the reminder, with a stand-in for the phone: godot --headless --path . -s tests/share_test.gd

var _bad := 0


class Phone:
	signal notices_answered(allowed: bool)
	var allow := true
	var frames := 0
	var bytes := 0
	var broken := false
	var shared := ""
	var wait := -1
	var asked := 0
	func canSaveVideo() -> bool: return true
	func videoStart(_path: String, _w: int, _h: int, _fps: int) -> bool:
		frames = 0
		return not broken
	func videoFrame(rgba: PackedByteArray) -> bool:
		frames += 1
		bytes = rgba.size()
		return true
	func videoFinish() -> bool: return true
	func videoStop() -> void: pass
	func videoToGallery(_path: String, _name: String) -> String: return "content://video/1"
	func videoShare(address: String, _words: String) -> bool:
		shared = address
		return true
	func noticesAllowed() -> bool: return allow
	func askForNotices() -> void:
		asked += 1
		notices_answered.emit(allow)
	func noticeIn(seconds: int, _title: String, _words: String) -> bool:
		wait = seconds
		return true
	func noticeCancel() -> void: wait = -1


func ok(what: bool, words: String) -> void:
	print(("ok    " if what else "FAIL  ") + words)
	_bad += 0 if what else 1


func _initialize() -> void:
	Career.test_path = "user://share_test.json"
	for f: String in [Career.test_path, Help._path()]:
		DirAccess.remove_absolute(f)
	Help.notice = false
	_when()
	await _game()
	print("share: ", "all good" if _bad == 0 else "%d failed" % _bad)
	quit(1 if _bad else 0)


func _when() -> void:
	var c := Career.new()
	var noon := 1767268800        # 12:00 in universal time
	c.last_seen = noon
	ok(Reminder.due(c, noon) == -1, "nobody works, so there is no reminder")
	c.property = ["shop"] if Career.PROPERTY.has("shop") else [Career.PROPERTY.keys()[0]]
	ok(Reminder.due(c, noon) == 6 * 3600, "full after six hours")
	ok(Reminder.due(c, noon + 3600) == 5 * 3600, "an hour later there are five left")
	ok(Reminder.due(c, noon + 7 * 3600) == -1, "no reminder for what is full already")
	c.last_seen = noon + 5 * 3600      # full at 23:00
	ok(Reminder.due(c, c.last_seen) == 15 * 3600, "full at eleven at night, told at eight in the morning")
	c.last_seen = noon + 14 * 3600     # 02:00, full at 08:00
	ok(Reminder.due(c, c.last_seen) == 6 * 3600, "full at eight in the morning, told at once")
	c.last_seen = noon + 11 * 3600     # 23:00, full at 05:00
	ok(Reminder.due(c, c.last_seen) == 9 * 3600, "full at five in the morning, told at eight")
	c.last_seen = noon + 2 * 3600      # full at 20:00 in universal time, 23:00 in Nairobi
	ok(Reminder.due(c, c.last_seen, 3 * 3600) == 15 * 3600, "night is the night of the player")


func _drive(main: Node, seconds: float) -> void:
	for i in int(seconds * 60.0):
		main.hud.gas = true
		await physics_frame


func _game() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var c: Career = main.career
	c.licensed = true
	c.stage = "driver"
	c.opened = true
	main._new_trip()
	main._on_start()
	var r: Replay = main.replay
	ok(r.reels().is_empty(), "nothing to see before the drive")
	for i in 60 * 20:
		main.player.speed = 6.0
		main.player.s = minf(main.player.s, Route.STAGE_S[1] - 60.0)
		await physics_frame
	ok(absf(Replay.length(r._samples) - 15.0) < 0.3, "the last 15 seconds are kept (%.1f)" % Replay.length(r._samples))
	ok(r._samples.size() < 260, "with %d places" % r._samples.size())
	var t: Trip = main.trip
	while t.aboard.size() < t.seats:
		t.aboard.append({"dest": 4, "paid": 0, "seat": t.aboard.size()})
	for i in 60 * 7:
		await physics_frame
	ok(r.moments.has("Full load"), "a full load is kept")
	# Somebody who gets in and leaves the road is still there in the replay.
	var who: MeshInstance3D = r._near[0] if not r._near.is_empty() else null
	var gone := who.get_instance_id() if who else 0
	main._pause()
	var buttons: Array = main.hud._panel_box.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Replay")
	ok(buttons.size() == 1, "the pause screen offers the replay")
	var there: Transform3D = main.player.global_transform
	var cars: Array = main.traffic.cars.map(func(k: Dictionary) -> Transform3D: return k.node.global_transform)
	if who:
		who.free()
	PhoneLink.stand_in = null
	buttons[0].pressed.emit()
	ok(main.replay_ui.is_open() and r.playing, "it opens")
	ok(_texts(main.replay_ui).contains("saved in the Android app"), "without the phone it says where videos can be saved")
	r.pose(0.0, main.replay_ui._cam)
	ok(main.player.global_position.distance_to(there.origin) > 3.0, "the matatu is back where it was")
	if gone:
		r.start(r.reels()[0][1])
		r.pose(14.0, main.replay_ui._cam)
		ok(not r._reel[-1].people.has(gone) or not r._extras.is_empty(), "someone who is gone has a stand-in")
	for i in 30:
		await process_frame
	var phone := Phone.new()
	PhoneLink.stand_in = phone
	main.replay_ui.show_reel(1)
	ok(main.replay_ui._reels[1][0] == "Full load", "the full load can be chosen")
	phone.broken = true
	await main.replay_ui.save()
	ok(_texts(main.replay_ui).contains("could not be saved"), "a video that fails says so")
	phone.broken = false
	if DisplayServer.get_name() != "headless":
		await main.replay_ui.save()
		ok(phone.frames > 300 and phone.bytes == ReplayUi.SIZE.x * ReplayUi.SIZE.y * 4, "a video of %d pictures" % phone.frames)
		ok(_press(main.replay_ui, "Share") and phone.shared != "", "it can be shared")
	ok(Engine.time_scale == 1.0, "the clock runs as before")
	main.replay_ui.close()
	ok(not main.replay_ui.is_open() and not r.playing and not root.disable_3d, "it closes")
	ok(main.player.global_transform.is_equal_approx(there), "the matatu stands where the drive stopped")
	var same := true
	for i in cars.size():
		same = same and main.traffic.cars[i].node.global_transform.is_equal_approx(cars[i])
	ok(same, "and so does the traffic")
	main._panel_pressed()
	for i in 30:
		await physics_frame
	ok(main.state == main.DRIVING, "the drive goes on")
	r._watch()
	# Passing close, without touching.
	r._marked.clear()
	r.moments.clear()
	var car: Dictionary = main.traffic.cars[0]
	main.player.speed = 9.0
	car.node.visible = true
	car.s = main.player.s
	car.push = 0.0
	car.d = main.player.d + (car.width + main.player.width) * 0.5 + 0.3
	r._watch()
	car.s = main.player.s - 20.0
	r._watch()
	ok(r._marked.has("Tight squeeze"), "a tight squeeze is noticed")
	t.knocks += 1
	r._watch()
	ok(not r._marked.has("Tight squeeze"), "but not after a knock")
	main._build_world()
	ok(r.reels().is_empty(), "a new road starts afresh")
	await _reminder(main, phone)


func _reminder(main: Node, phone: Phone) -> void:
	var c: Career = main.career
	c.property = [Career.PROPERTY.keys()[0]]
	c.last_seen = int(Time.get_unix_time_from_system())
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(phone.wait == -1 and phone.asked == 0, "off by default, and nobody is asked")
	main.help_ui.open()
	main.help_ui.show_tab("phone")
	phone.allow = false
	main.help_ui._pick("notice", true)
	await process_frame
	await process_frame
	ok(phone.asked == 1 and not Help.notice, "it stays off when the phone says no")
	ok(_texts(main.help_ui).contains("does not allow"), "and the page says so")
	phone.allow = true
	main.help_ui._pick("notice", true)
	await process_frame
	await process_frame
	ok(Help.notice, "it can be turned on")
	Help.notice = false
	Help.load_all()
	ok(Help.notice, "and stays on")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(phone.wait > 0, "leaving the game sets one notice, in %.1f hours" % (phone.wait / 3600.0))
	c.last_seen -= 2 * 3600
	var had := c.waiting_money
	main.state = main.MENU
	main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	ok(phone.wait == -1, "coming back takes it away")
	ok(c.waiting_money != had, "and the crews have earned meanwhile")
	main.help_ui._pick("notice", false)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok(phone.wait == -1, "turned off again, nothing is set")
	PhoneLink.stand_in = null
	main.help_ui.show_tab("driving")
	ok(not _texts(main.help_ui).contains("Reminder"), "without the phone the page is not there")


func _texts(n: Node) -> String:
	var out := ""
	for t in n.find_children("*", "Control", true, false):
		if (t is Label or t is Button) and not t.is_queued_for_deletion():
			out += t.text + "\n"
	return out


func _press(n: Node, words: String) -> bool:
	for b in n.find_children("*", "Button", true, false):
		if b.text == words and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return false
