class_name CarData
extends RefCounted
## Every car a player can own: its look and its base stats. The career code reads this and saves only the ids.
## Speeds are m/s, accel and brake m/s2. grip, comfort and fuel are relative to the first matatu (1.0).
## comfort: higher means passengers mind bumps less. fuel: higher burns more.
## axles: front z, rear z, half the distance between the wheels, wheel radius. Models face -Z.

const FIRST := "matatu_14"

const CARS := {
	"matatu_14": {
		"name": "The 14-seater", "kind": "psv", "hidden": false, "price": 25000, "seats": 14,
		"top_speed": 27.8, "accel": 4.2, "brake": 8.5, "grip": 1.0, "comfort": 1.0, "fuel": 1.0,
		"length": 4.9, "width": 1.9, "axles": [-1.47, 1.27, 0.735, 0.325],
		"model": "matatu", "paint": "livery_player", "tint": Color.WHITE,
		"about": "Loud, red and always hungry for passengers.",
	},
	"nyota": {
		"name": "Nyota", "kind": "psv", "hidden": false, "price": 68000, "seats": 29,
		"top_speed": 25.5, "accel": 3.1, "brake": 7.4, "grip": 0.85, "comfort": 1.2, "fuel": 1.8,
		"length": 7.1, "width": 2.2, "axles": [-2.10, 1.86, 0.90, 0.42],
		"model": "nyota", "paint": "pan_nyota", "tint": Color(1.08, 1.08, 1.06),
		"about": "A 29-seat minibus. Twice the fares, if you can keep it full.",
	},
	"sungura": {
		"name": "Sungura", "kind": "private", "hidden": true, "price": 28000, "seats": 3,
		"top_speed": 23.5, "accel": 3.4, "brake": 7.5, "grip": 1.25, "comfort": 0.9, "fuel": 0.5,
		"length": 3.5, "width": 1.5, "axles": [-1.08, 1.06, 0.63, 0.27],
		"model": "sungura", "paint": "pan_sungura", "tint": Color("8fb3a6"),
		"about": "A tiny round city car from the sixties. Slow, but it turns on a coin and sips fuel.",
	},
	"mzee": {
		"name": "Mzee", "kind": "private", "hidden": true, "price": 60000, "seats": 4,
		"top_speed": 30.0, "accel": 3.6, "brake": 7.2, "grip": 0.9, "comfort": 1.6, "fuel": 1.3,
		"length": 4.8, "width": 1.8, "axles": [-1.45, 1.38, 0.72, 0.32],
		"model": "mzee", "paint": "pan_mzee", "tint": Color("d8cba6"),
		"about": "A cream saloon that carried ministers once. Nothing on this road rides softer.",
	},
	"shamba": {
		"name": "Shamba", "kind": "private", "hidden": true, "price": 52000, "seats": 1,
		"top_speed": 26.0, "accel": 3.9, "brake": 7.8, "grip": 1.05, "comfort": 0.7, "fuel": 1.1,
		"length": 4.7, "width": 1.75, "axles": [-1.42, 1.36, 0.70, 0.34],
		"model": "shamba", "paint": "pan_shamba", "tint": Color("3f6f86"),
		"about": "A farm pickup with a sun-bleached bonnet. It has never once refused to start.",
	},
	"kifaru": {
		"name": "Kifaru", "kind": "private", "hidden": true, "price": 95000, "seats": 6,
		"top_speed": 29.0, "accel": 3.8, "brake": 8.4, "grip": 1.15, "comfort": 1.25, "fuel": 1.7,
		"length": 4.6, "width": 1.9, "axles": [-1.32, 1.36, 0.77, 0.41],
		"model": "kifaru", "paint": "pan_kifaru", "tint": Color("7c8053"),
		"about": "A square old safari 4x4. Heavy and thirsty, and potholes are afraid of it.",
	},
	"umeme": {
		"name": "Umeme", "kind": "private", "hidden": true, "price": 180000, "seats": 1,
		"top_speed": 41.5, "accel": 7.0, "brake": 10.5, "grip": 1.45, "comfort": 0.6, "fuel": 1.5,
		"length": 4.4, "width": 1.85, "axles": [-1.28, 1.26, 0.77, 0.33],
		"model": "umeme", "paint": "pan_umeme", "tint": Color("d9a400"),
		"about": "A low coupe someone built in secret. The quickest thing between town and Kasarani.",
	},
	"dhahabu": {
		"name": "Dhahabu", "kind": "psv", "hidden": true, "price": 150000, "seats": 14,
		"top_speed": 31.5, "accel": 5.0, "brake": 9.2, "grip": 1.1, "comfort": 1.35, "fuel": 1.15,
		"length": 4.9, "width": 1.9, "axles": [-1.47, 1.27, 0.735, 0.325],
		"model": "matatu", "paint": "livery_dhahabu", "tint": Color.WHITE,
		"about": "The black and gold nganya people still tell stories about. Fourteen seats, zero shame.",
	},
}

## Where each hidden car waits. evening: on the trip back to town. stage: just past this stage's bay.
## route: on the road to Kasarani unless it says otherwise.
## trips: how many trips the player must have finished before it shows up.
const SPOTS := {
	"sungura": {"evening": false, "stage": 1, "trips": 2},
	"shamba": {"evening": true, "stage": 1, "trips": 5},
	"mzee": {"evening": false, "stage": 3, "trips": 8},
	"kifaru": {"route": "rongai", "evening": true, "stage": 1, "trips": 13},
	"umeme": {"evening": true, "stage": 3, "trips": 21},
	"dhahabu": {"evening": false, "stage": 2, "trips": 30},
}


## Unknown ids, for example from an old save, give the first matatu.
static func of(id: String) -> Dictionary:
	return CARS[id] if CARS.has(id) else CARS[FIRST]


static func hidden_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in CARS:
		if CARS[id].hidden:
			out.append(id)
	return out
