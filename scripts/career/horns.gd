class_name Horns
extends RefCounted
## Musical horns, played from notes. The little tunes are our own.

## [semitones above A, beats]. "" is the horn every car is born with.
const TUNES := {
	"twotone": [150.0, [[3, 1.0], [8, 1.0], [3, 1.0], [8, 1.6]]],
	"rise": [105.0, [[0, 1.0], [4, 1.0], [7, 1.0], [12, 2.4]]],
	"fall": [120.0, [[12, 1.0], [11, 1.0], [7, 1.0], [4, 1.0], [0, 2.0]]],
	"gallop": [75.0, [[7, 1.0], [7, 1.0], [7, 1.6], [12, 1.0], [12, 1.0], [12, 1.6], [16, 3.0]]],
	"benga": [95.0, [[7, 1.0], [9, 1.0], [12, 1.0], [9, 1.0], [7, 1.0], [4, 1.0], [7, 2.4]]],
	"sunday": [190.0, [[4, 1.0], [7, 1.0], [9, 0.5], [7, 0.5], [12, 2.0]]],
	"cheeky": [110.0, [[0, 1.0], [-5, 1.0], [0, 1.0], [6, 1.6], [5, 0.7], [6, 0.7], [5, 2.0]]],
	"train": [260.0, [[-5, 1.0], [-5, 0.35], [-5, 0.5], [-5, 1.7]]],
	"mixtape": [100.0, [[0, 1.0], [0, 0.5], [3, 1.5], [5, 1.0], [3, 0.5], [7, 1.5], [5, 1.0], [10, 2.4]]],
	"choir": [210.0, [[0, 1.0], [2, 0.5], [4, 1.5], [7, 1.0], [4, 2.0]]],
	"goal": [90.0, [[7, 1.0], [7, 0.6], [7, 1.0], [7, 0.6], [9, 1.0], [7, 0.6], [12, 3.2]]],
}
const CHORD := {"train": [0, 3, 7], "twotone": [0, 4], "choir": [0, 4, 7]}


static func length(id: String) -> float:
	var beats := 0.0
	for n: Array in TUNES[id][1]:
		beats += n[1]
	return beats * TUNES[id][0] / 1000.0 + 0.05


## Plays the horn a car has. Tunes are made the first time they are heard.
static func play(sfx: Sfx, id: String) -> void:
	if not TUNES.has(id):
		sfx.play("horn")
		return
	var key := "horn_" + id
	if not sfx._players.has(key):
		sfx._make(key, length(id), -10.0, wave(id))
	sfx.play(key)


## Air horns: a buzzing reed with a soft start to every note.
static func wave(id: String) -> Callable:
	var beat: float = TUNES[id][0] / 1000.0
	var notes: Array = TUNES[id][1]
	var chord: Array = CHORD.get(id, [0])
	return func(t: float) -> float:
		var at := 0.0
		for n: Array in notes:
			var long: float = n[1] * beat
			if t < at + long:
				var u := t - at
				var x := 0.0
				for c: int in chord:
					var f := 440.0 * pow(2.0, (n[0] + c) / 12.0)
					for h: Array in [[1, 0.5], [2, 0.32], [3, 0.24], [4, 0.13], [5, 0.09]]:
						x += sin(TAU * f * h[0] * t) * h[1]
				return x / sqrt(chord.size()) * 0.62 * minf(u * 90.0, 1.0) * clampf((long - u) * 60.0, 0.0, 1.0)
			at += long
		return 0.0
