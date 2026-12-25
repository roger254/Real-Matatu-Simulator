class_name FareRun
extends TripExtra
## The chosen fare on one trip: what each person pays, and who argues and walks away.

const ARGUE := ["\"%d bob? Yesterday it was less!\"", "\"%d? Wacha nitembee, I'll walk.\"", "\"%d! Are we flying there?\"", "\"Eh, %d? I'll wait for the next one.\""]

var board: FareBoard
var value := 1.0              # what people think it is worth
var argued := 0


func fare(paid: int) -> int:
	return maxi(10, int(round(paid * board.factor() / 10.0)) * 10)


func turns_away(w: Dictionary) -> bool:
	if trip.rng.randf() >= board.leaving(value):
		return false
	argued += 1
	trip.message.emit(ARGUE[argued % ARGUE.size()] % trip.price(Trip.fare(maxi(1, w.dest - trip.at_stage))), false)
	trip.sound.emit("door")
	var n: MeshInstance3D = w.node
	Vehicles.act(n, "walk", 1.4)
	var away := trip.route.point(player.s - 14.0, -14.6, 0.16)
	n.rotation.y = trip.route.yaw_at(player.s) + PI
	var tw := trip.create_tween()
	tw.tween_property(n, "position", away, maxf(1.0, n.position.distance_to(away) / 1.4))
	tw.tween_callback(n.queue_free)
	return true


func result() -> Dictionary:
	return {"argued": argued, "overpriced": argued > 0 and board.factor() > value * 1.05, "cheap": board.factor() < 1.0}
