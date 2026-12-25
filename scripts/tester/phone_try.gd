extends Node
## Tries the Android add-on on a real phone or emulator, and says in the log how it went. Only tools/try_on_emulator.sh
## asks for it, with --try-phone. It is in the tester folder, so no public build has it.

var main: Node


func say(what: String) -> void:
	print("PHONE ", what)


func _ready() -> void:
	say("add-on %s" % ("here" if PhoneLink.here() else "missing"))
	if not PhoneLink.here():
		return
	await get_tree().create_timer(5.0).timeout
	if not Words.asked:
		Words.pick("en")          # the game stands still until somebody has chosen a language
	_colours()
	await _notice()
	await _replay()
	say("done")


## Two seconds of plain colours, so that a mix-up of red and blue or of rows would show.
func _colours() -> void:
	var size := ReplayUi.SIZE
	var picture := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	picture.fill(Color(0.9, 0.1, 0.1))
	picture.fill_rect(Rect2i(size.x / 2, 0, size.x / 2, size.y / 2), Color(0.1, 0.8, 0.1))
	picture.fill_rect(Rect2i(0, size.y / 2, size.x, size.y / 2), Color(0.1, 0.1, 0.9))
	var good := PhoneLink.video_start("user://try.mp4", size, ReplayUi.FPS)
	for i in ReplayUi.FPS * 2:
		good = good and PhoneLink.video_frame(picture)
	good = good and PhoneLink.video_finish()
	say("colours %s, gallery %s" % ["ok" if good else "FAILED", PhoneLink.video_to_gallery("user://try.mp4", "try-colours.mp4")])


func _notice() -> void:
	say("asking for notices")
	PhoneLink.ask_for_notices(func(allowed: bool) -> void:
		say("notices %s" % ("allowed" if allowed else "refused"))
		PhoneLink.notice_in(8, "Your earnings are full", "Collect them to put your crews back to work."))
	await get_tree().create_timer(20.0).timeout


func _replay() -> void:
	main.career.licensed = true
	main.career.stage = "driver"
	main.career.opened = true
	main.opening = null           # nothing is remembered during the dream
	main._new_trip()
	main._on_start()
	for i in 60 * 4:
		main.player.speed = 8.0
		await get_tree().physics_frame
	main._pause()
	main.replay_ui.open()
	var long := Replay.length(main.replay_ui._reels[0][1])
	say("reel of %.1f seconds" % long)
	if long < 2.0:
		say("replay FAILED, nothing was remembered")
		return
	var from := Time.get_ticks_msec()
	await main.replay_ui.save()
	say("replay %s in %.1f seconds, %s" % ["FAILED" if main.replay_ui._saved.is_empty() else "ok", (Time.get_ticks_msec() - from) / 1000.0, main.replay_ui._note])
