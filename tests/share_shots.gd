extends SceneTree
## Pictures of the replay page, and the pictures of one video: godot --path . -s tests/share_shots.gd -- DIR


class Phone:
	signal notices_answered(allowed: bool)
	var dir := ""
	var n := 0
	func canSaveVideo() -> bool: return true
	func videoStart(_path: String, _w: int, _h: int, _fps: int) -> bool: return true
	func videoFrame(rgba: PackedByteArray) -> bool:
		Image.create_from_data(ReplayUi.SIZE.x, ReplayUi.SIZE.y, false, Image.FORMAT_RGBA8, rgba).save_jpg("%s/f_%03d.jpg" % [dir, n], 0.9)
		n += 1
		return true
	func videoFinish() -> bool: return true
	func videoStop() -> void: pass
	func videoToGallery(_path: String, _name: String) -> String: return "content://video/1"
	func noticesAllowed() -> bool: return true
	func askForNotices() -> void: notices_answered.emit(true)
	func noticeCancel() -> void: pass


func _shot(path: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.9)


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	Career.test_path = "user://share_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = 0
	PoliceStop.always = 0
	var phone := Phone.new()
	phone.dir = dir
	PhoneLink.stand_in = phone
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.career.licensed = true
	main.career.stage = "driver"
	main.career.opened = true
	main.career.money = 900000
	main.career.active = main.career._add_car("nyota", 0.0).uid
	main._new_trip()
	main.career_ui.close()
	main._on_start()
	var hand := AutoDriver.new()
	hand.main = main
	main.add_child(hand)
	main._auto = hand
	# The driver of the tests does not keep replays by itself.
	root.disable_3d = true     # only the pictures below need drawing
	while not main.replay.moments.has("Full load") and main.trip.time < 90.0:
		await physics_frame
		main.replay.step(1.0 / 60.0)
	root.disable_3d = false
	main._pause()
	await _shot(dir + "/page_pause.jpg")
	main.replay_ui.open()
	await _shot(dir + "/page_replay.jpg", 60)
	main.replay_ui.save()
	await _shot(dir + "/page_busy.jpg", 60)
	while main.replay_ui.busy:
		await process_frame
	await _shot(dir + "/page_saved.jpg")
	main.replay_ui.close()
	main.help_ui.open()
	main.help_ui.show_tab("phone")
	await _shot(dir + "/page_reminder.jpg")
	quit()
