class_name ReplayUi
extends CanvasLayer
## Watch the last seconds of the drive again in a tall picture, and on Android save them as a video to share.

const SIZE := Vector2i(544, 960)   # whole blocks of 16, which every video encoder takes
const WATCH := Vector2i(360, 640)
const FPS := 24
const FILE := "user://replay.mp4"
const WORDS := "My matatu in Real Matatu Simulator"

var main: Node
var busy := false            # a video is being made
var _root: Control
var _side: VBoxContainer
var _film: SubViewport
var _cam: Camera3D
var _title: Label
var _bar: ProgressBar
var _reels: Array = []
var _shown := 0
var _at := 0.0
var _stop := false
var _away := false           # the phone shows something else, so nothing is drawn
var _saved := {}             # number of a reel: its address in the gallery
var _note := ""


func setup(m: Node) -> void:
	main = m
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = CareerUi.INK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(middle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	middle.add_child(row)
	var frame := TextureRect.new()
	frame.custom_minimum_size = Vector2(374, 660)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(frame)
	_film = SubViewport.new()
	_film.size = WATCH
	_film.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_root.add_child(_film)
	frame.texture = _film.get_texture()
	_cam = Camera3D.new()
	_cam.far = 420.0
	_film.add_child(_cam)
	# The words are laid out for the full size and shrink with the picture.
	_film.size_2d_override = SIZE
	_film.size_2d_override_stretch = true
	_title = _words(34, 40.0)
	_words(26, SIZE.y - 76.0).text = "Real Matatu Simulator"
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 520.0
	_side.alignment = BoxContainer.ALIGNMENT_CENTER
	_side.add_theme_constant_override("separation", 12)
	row.add_child(_side)
	_root.visible = false


func _words(size: int, y: float) -> Label:
	var l := CareerUi.text(_film, "", size, Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size.x = SIZE.x
	return l


## Puts the button on the pause or result screen that has just opened, when there is something to see.
func offer() -> void:
	if not main.replay.reels().is_empty():
		main.hud.corner("Replay", open)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_reels = main.replay.reels()
	if _reels.is_empty():
		return
	_saved.clear()
	_root.visible = true
	_film.msaa_3d = Viewport.MSAA_2X if main.quality.look.msaa > 0 else Viewport.MSAA_DISABLED
	_film.mesh_lod_threshold = main.quality.look.lod
	# The big picture behind the page would only cost time.
	get_tree().root.disable_3d = true
	_film.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# The best moment first; the last seconds are the first in the list.
	show_reel(_reels.size() - 1)


func close() -> void:
	if busy:
		_stop = true
		return
	_root.visible = false
	_film.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_tree().root.disable_3d = false
	main.replay.stop()


func show_reel(n: int) -> void:
	_shown = n
	_at = 0.0
	_note = ""
	main.replay.start(_reels[n][1])
	var car: Dictionary = main.career.active_car()
	var moment: String = "" if n == 0 else _reels[n][0]
	_title.text = moment if car.is_empty() else (main.career.title(car) if moment == "" else "%s\n%s" % [main.career.title(car), moment])
	_draw_side()


func _draw_side() -> void:
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	CareerUi.text(_side, "Replay", 40, CareerUi.YELLOW)
	if busy:
		CareerUi.text(_side, "Making your video. Keep the game open.", 24, Color.WHITE, true)
		_bar = ProgressBar.new()
		_bar.custom_minimum_size.y = 34.0
		_side.add_child(_bar)
		CareerUi.button(_side, "Stop", close)
		return
	if _reels.size() > 1:
		for i in _reels.size():
			CareerUi.button(_side, _reels[i][0], func() -> void: show_reel(i), i == _shown, 24)
	if _saved.has(_shown):
		CareerUi.text(_side, "Saved in your gallery, in Movies.", 24, CareerUi.GOOD, true)
		CareerUi.button(_side, "Share", func() -> void: PhoneLink.video_share(_saved[_shown], WORDS), true, 28)
	elif PhoneLink.can_save_video():
		CareerUi.button(_side, "Save video", save, true, 28)
		CareerUi.text(_side, "A tall video for your status or TikTok. It has no sound, so you can put your own song on it.", 21, CareerUi.SOFT, true)
	elif PhoneLink.here():
		CareerUi.text(_side, "Saving a video needs Android 10 or newer.", 21, CareerUi.SOFT, true)
	else:
		CareerUi.text(_side, "Videos can be saved in the Android app.", 21, CareerUi.SOFT, true)
	if _note != "":
		CareerUi.text(_side, _note, 22, CareerUi.BAD, true)
	CareerUi.button(_side, "Close", close)
	Help.grow(_side, 640.0)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED: _away = true
		NOTIFICATION_APPLICATION_RESUMED: _away = false


func _process(dt: float) -> void:
	if not is_open() or busy:
		return
	_at = fposmod(_at + dt, Replay.length(_reels[_shown][1]) + 0.6)
	main.replay.pose(_at, _cam)


## Draws every picture of the video in turn and gives it to the phone's encoder. It takes as long as the phone needs.
func save() -> void:
	if busy:
		return
	busy = true
	_stop = false
	_draw_side()
	_film.size = SIZE
	var count := int(Replay.length(_reels[_shown][1]) * FPS)
	var good := PhoneLink.video_start(FILE, SIZE, FPS)
	var from := Time.get_ticks_msec()
	for i in count:
		if not good or _stop:
			break
		await get_tree().process_frame
		while _away and not _stop:
			await get_tree().process_frame
		main.replay.pose(float(i) / FPS, _cam)
		_bar.value = 100.0 * i / count
		await RenderingServer.frame_post_draw
		good = PhoneLink.video_frame(_film.get_texture().get_image())
		# People move their arms and legs by the game's clock, so it runs as fast as the video grows.
		var now := Time.get_ticks_msec()
		Engine.time_scale = clampf(1000.0 / FPS / maxf(now - from, 1.0), 0.05, 4.0)
		from = now
	Engine.time_scale = 1.0
	if good and not _stop:
		good = PhoneLink.video_finish()
		var address := PhoneLink.video_to_gallery(FILE, "matatu-%d.mp4" % int(Time.get_unix_time_from_system())) if good else ""
		if address != "":
			_saved[_shown] = address
		good = address != ""
	else:
		PhoneLink.video_stop()
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	_film.size = WATCH
	busy = false
	_note = "" if good or _stop else "The video could not be saved. Check that the phone has room for it."
	_draw_side()
