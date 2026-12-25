class_name Radio
extends Node
## Music in the matatu, and the time of day on the road. Each kind of music fits some hours, and passengers tip more for it.
## Tracks are whatever lies in assets/music/<station>/, see the README there. A station without any is silent.

# id -> [name, from hour, to hour]
const STATIONS := {
	"gospel": ["Gospel", 5.0, 9.0],
	"rnb": ["R&B", 9.0, 12.0],
	"hiphop": ["Hip-hop", 12.0, 18.0],
	"benga": ["Benga", 18.0, 24.0],
}
const OWN := "own"             # the player's own songs, see OwnMusic
const ORDER := ["gospel", "rnb", "hiphop", "benga", OWN, "off"]
const OUT := [6.5, 11.0]      # the clock on the way out of town
const HOME := [15.5, 20.0]    # and on the way back
const TIP := 5                # more from each passenger who likes the music

const FOLDER := "res://assets/music/"
const STAND_IN := "stand_in.ogg"
const VOLUMES := [-26.0, -13.0, -7.0]       # quiet, normal, loud

signal message(text: String, good: bool)

var station := "gospel"
var hour := 8.0
var auto := false:           # Otis picks the music during a conductor shift
	set(v):
		auto = v
		_tune()
var _on := false
var _player: AudioStreamPlayer
var _playing := ""
var _said := ""
var _queue: Array = []        # files still to play before the station starts over
var _last := ""
var volume := 1               # which of VOLUMES
var _loading: Thread          # opens a song of the player's own, so a long one doesn't stop the game
var _broken := 0              # songs in a row that would not play


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = VOLUMES[volume]
	_player.finished.connect(_next_track)
	add_child(_player)


static func clock(part: float, evening: bool) -> float:
	var day: Array = HOME if evening else OUT
	return lerpf(day[0], day[1], clampf(part, 0.0, 1.0))


static func best_at(h: float) -> String:
	for id: String in STATIONS:
		if h >= STATIONS[id][1] and h < STATIONS[id][2]:
			return id
	return "benga"


static func clock_text(h: float) -> String:
	var minutes := int(h * 12.0) * 5
	var hh := minutes / 60
	return "%d:%02d %s" % [(hh + 11) % 12 + 1, minutes % 60, "am" if hh < 12 else "pm"]


## The music files of a station. The stand-in only counts while there is nothing else.
static func tracks(id: String) -> Array:
	var out: Array = []
	for f: String in ResourceLoader.list_directory(FOLDER + id):
		if f.get_extension() in ["ogg", "mp3", "wav"]:
			out.append(f)
	if out.size() > 1:
		out.erase(STAND_IN)
	return out


## A passenger asks for less or more. Returns false when it is already as quiet or loud as it gets.
func turn(up: bool) -> bool:
	var was := volume
	volume = clampi(volume + (1 if up else -1), 0, VOLUMES.size() - 1)
	_player.volume_db = VOLUMES[volume]
	return volume != was and station != "off"


func fits() -> bool:
	return station == best_at(hour)


func label() -> String:
	return "%s, %s" % [clock_text(hour), "radio off" if station == "off" else "your music" if station == OWN else STATIONS[station][0]]


func next() -> void:
	station = ORDER[(ORDER.find(station) + 1) % ORDER.size()]
	if station == OWN and OwnMusic.songs().is_empty():
		station = "off"
	_said = best_at(hour)
	_tune()
	if station == "off":
		message.emit("Radio off", true)
	elif station == OWN:
		message.emit("Your music", true)
	else:
		message.emit("%s. %s" % [STATIONS[station][0], "The passengers love it" if fits() else "Not at this hour..."], fits())


## Every moment of a trip. The first time the music stops fitting, somebody says so.
func step(h: float, riders: int) -> void:
	hour = h
	var best := best_at(h)
	if best != _said and riders > 0:
		if _said != "" and station != best and not station in [OWN, "off"]:
			message.emit("Dereva, now is the time for %s!" % STATIONS[best][0], true)
		_said = best


## On while driving, silent behind menus. It carries on from the same place.
func on_air(on: bool) -> void:
	if on != _on:
		_on = on
		_tune()


func _tune() -> void:
	if _player == null:
		return
	if station == OWN and OwnMusic.songs().is_empty():
		station = "off"
	var want := best_at(hour) if auto else station
	if want != _playing:
		_playing = want
		_player.stop()
		_player.stream = null
		_queue.clear()
		_broken = 0
		_next_track()
	if _player.stream:
		if _on and not _player.playing:
			_player.play()
		_player.stream_paused = not _on


func _next_track() -> void:
	if _queue.is_empty() and _playing != "off":
		_queue = OwnMusic.songs().map(func(s: Dictionary) -> String: return s.file) if _playing == OWN else tracks(_playing)
		_queue.shuffle()
		if _queue.size() > 1 and _queue[0] == _last:
			_queue.push_back(_queue.pop_front())
	if _queue.is_empty():
		_player.stream = null
		return
	_last = _queue.pop_front()
	if _playing == OWN:
		_player.stream = null
		_fetch()
		return
	_player.stream = load(FOLDER + _playing + "/" + _last)
	if _on:
		_player.play()


# ---- The player's own songs

func _fetch() -> void:
	if _loading == null:
		_loading = Thread.new()
		_loading.start(_read_song.bind(_last))


static func _read_song(file: String) -> Array:
	return [file, OwnMusic.open(file)]


func _process(_dt: float) -> void:
	if _loading == null or _loading.is_alive():
		return
	var got: Array = _loading.wait_to_finish()
	_loading = null
	if _playing != OWN:
		return
	if got[0] != _last:
		_fetch()
	elif got[1] == null:
		_broken += 1
		if _broken < maxi(1, OwnMusic.songs().size()):
			_next_track()
	else:
		_broken = 0
		_player.stream = got[1]
		if _on:
			_player.play()


## Songs were added or taken out.
func songs_changed() -> void:
	if station == OWN and OwnMusic.songs().is_empty():
		station = "off"
		_tune()
	if _playing == OWN and (_player.stream == null or not OwnMusic.songs().any(func(s: Dictionary) -> bool: return s.file == _last)):
		_player.stop()
		_queue.clear()
		_broken = 0
		_next_track()


func _exit_tree() -> void:
	if _loading:
		_loading.wait_to_finish()
		_loading = null
