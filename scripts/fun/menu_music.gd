class_name MenuMusic
extends AudioStreamPlayer
## The music behind the menus. It fades out when a drive starts, where the radio takes over, and carries on from the same place.
## Tracks are whatever lies in assets/music/menu/, in the same way as the stations of the Radio.

const LOUD := -14.0
const SILENT := -50.0

var main: Node
var _queue: Array = []


func setup(m: Node) -> void:
	main = m
	volume_db = SILENT
	finished.connect(_next)


func wanted() -> bool:
	return Help.music and main.state in [main.MENU, main.RESULT] and not main.replay.playing


func _process(dt: float) -> void:
	var on := wanted()
	if on and stream == null:
		_next()
	volume_db = move_toward(volume_db, LOUD if on else SILENT, dt * (30.0 if on else 60.0))
	stream_paused = not on and volume_db <= SILENT


func _next() -> void:
	if _queue.is_empty():
		_queue = Radio.tracks("menu")
		_queue.shuffle()
	if _queue.is_empty():
		return
	stream = load(Radio.FOLDER + "menu/" + _queue.pop_front())
	play()
