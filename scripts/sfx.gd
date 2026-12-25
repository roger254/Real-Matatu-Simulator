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


	# The conductor's two slaps on the side of the matatu: go!
	_make("slap", 0.42, -5.0, func(t: float) -> float:
		var u := t if t < 0.19 else t - 0.19
		return (sin(TAU * 165.0 * u) * 0.5 + sin(TAU * 410.0 * u) * 0.25 + (randf() - 0.5) * 0.8 * exp(-u * 60.0)) * exp(-u * 26.0))
	_make("slide", 0.45, -17.0, func(t: float) -> float:
		return (randf() - 0.5) * 0.7 * sin(PI * minf(1.0, t / 0.36)) + (sin(TAU * 95.0 * t) * exp(-(t - 0.36) * 40.0) if t > 0.36 else 0.0))
	_make("lose", 0.5, -13.0, func(t: float) -> float: return sin(TAU * (330.0 if t < 0.2 else 247.0) * t) * exp(-fmod(t, 0.2 if t < 0.2 else 1.0) * 5.0) * 0.6)
	_make("skid", 0.7, -9.0, func(t: float) -> float:
		var f := 900.0 - 260.0 * t + 35.0 * sin(TAU * 31.0 * t)
		return (sin(TAU * f * t) * 0.35 + (randf() - 0.5) * 0.8) * minf(1.0, t * 30.0) * minf(1.0, (0.7 - t) * 5.0) * 0.7)
	_make("ratchet", 0.22, -14.0, func(t: float) -> float: return (randf() - 0.5) * exp(-fmod(t, 0.05) * 160.0))
	# The starter turns over, then the engine catches.
	_make("starter", 0.8, -9.0, func(t: float) -> float:
		if t < 0.52:
			return (signf(sin(TAU * 62.0 * t)) * 0.2 + sin(TAU * 210.0 * t) * 0.3) * (0.55 + 0.45 * sin(TAU * 11.0 * t))
		return (sin(TAU * 48.0 * t) * 0.6 + sin(TAU * 96.0 * t) * 0.3) * exp(-(t - 0.52) * 5.0))
	_make("engine_off", 0.5, -12.0, func(t: float) -> float: return sin(TAU * (42.0 - 30.0 * t) * t) * exp(-t * 6.0) * 0.8)
	_make("pump", 0.16, -20.0, func(t: float) -> float: return (sin(TAU * 118.0 * t) * 0.5 + sin(TAU * 236.0 * t) * 0.25 + (randf() - 0.5) * 0.15) * minf(1.0, (0.16 - t) * 40.0))
	_make("tick", 0.05, -18.0, func(t: float) -> float: return sin(TAU * 1500.0 * t) * exp(-t * 90.0))
	_make("blink", 0.04, -20.0, func(t: float) -> float: return (sin(TAU * 900.0 * t) * 0.6 + (randf() - 0.5) * 0.5) * exp(-t * 130.0))
	# One note higher for every step of the smooth driving streak.
	for i in Streak.MOST:
		var note: float = 523.25 * pow(2.0, [0, 2, 4, 7, 12][i] / 12.0)
		_make("smooth%d" % (i + 1), 0.4, -13.0, func(t: float) -> float: return (sin(TAU * note * t) + 0.3 * sin(TAU * note * 2.0 * t)) * exp(-t * 9.0) * 0.6)


## Shakes the phone. Does nothing on a computer.
func buzz(ms: int, strength: float) -> void:
	if Help.shake and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, clampf(strength, 0.1, 1.0))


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
