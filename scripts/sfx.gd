class_name Sfx
extends Node
## All sounds are made in code, so there is nothing to license.

const RATE := 22050

var _players := {}
var _engine: AudioStreamPlayer


func _ready() -> void:
	_engine = AudioStreamPlayer.new()
	_engine.stream = _wav(1.0, func(t: float) -> float:
		var x := 0.0
		for h: Array in [[40, 0.5], [80, 0.4], [120, 0.22], [160, 0.16], [240, 0.08]]:
			x += sin(TAU * h[0] * t) * h[1]
		return x * (0.75 + 0.25 * sin(TAU * 20.0 * t)) * 0.5, true)
	_engine.volume_db = -14.0
	add_child(_engine)
	_make("coin", 0.22, -10.0, func(t: float) -> float: return sin(TAU * (1320.0 if t > 0.06 else 990.0) * t) * exp(-t * 16.0))
	_make("horn", 0.55, -9.0, func(t: float) -> float:
		var f := 440.0 if fmod(t, 0.28) < 0.14 else 554.0
		return (signf(sin(TAU * f * t)) * 0.3 + sin(TAU * f * 0.5 * t) * 0.3) * minf(1.0, (0.55 - t) * 20.0))
	_make("crash", 0.4, -6.0, func(t: float) -> float: return (randf() * 2.0 - 1.0) * exp(-t * 13.0) * 0.6 + sin(TAU * 70.0 * t) * exp(-t * 9.0) * 0.5)
	_make("door", 0.16, -12.0, func(t: float) -> float: return (sin(TAU * 120.0 * t) + (randf() - 0.5) * 0.6) * exp(-t * 26.0))
	_make("whistle", 0.5, -14.0, func(t: float) -> float: return sin(TAU * (2100.0 + 60.0 * sin(TAU * 28.0 * t)) * t) * minf(1.0, (0.5 - t) * 12.0) * 0.6)
	_make("win", 0.9, -9.0, func(t: float) -> float:
		var f: float = [523.0, 659.0, 784.0, 1047.0][mini(3, int(t / 0.14))]
		return sin(TAU * f * t) * exp(-maxf(0.0, t - 0.42) * 5.0) * 0.6)


func _wav(length: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


func _make(id: String, length: float, db: float, f: Callable) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _wav(length, f)
	p.volume_db = db
	add_child(p)
	_players[id] = p


func play(id: String) -> void:
	_players[id].play()


func engine(on: bool, speed := 0.0, gas := false) -> void:
	if on and not _engine.playing:
		_engine.play()
	elif not on:
		_engine.stop()
	# Four gears: pitch climbs, then drops at each change.
	var gear := clampf(speed / 7.2, 0.0, 3.9)
	_engine.pitch_scale = 0.75 + fmod(gear, 1.0) * 0.75 + floorf(gear) * 0.14 + (0.08 if gas else 0.0)
