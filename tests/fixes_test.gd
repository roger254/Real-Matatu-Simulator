extends SceneTree
## Things that went wrong in 0.8.0: godot --headless --fixed-fps 60 --path . -s tests/fixes_test.gd

var bad := 0
var main: Node


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	Career.test_path = "user://fixes_test.json"
	Opening.in_tests = true
	DirAccess.remove_absolute(Career.test_path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	var c: Career = main.career

	# A driving test without a car of your own. tools/test.sh also fails on any script error on the way.
	c.stage = "driver"
	c.licensed = true
	c.money = 1000
	ok(c.active_car().is_empty(), "a hired driver has no car")
	main.places.tests.start(0)
	await frames(90)
	ok(main.places.tests.running == 0 and main.state == main.DRIVING, "the driving test runs")
	ok(c.roam_fuel(2300.0) == 0, "the owner pays for the fuel")
	main.places.tests._end(0)
	await frames(5)
	ok(c.money == 1000, "it costs nothing")

	# The road is built twice in one moment, as when turning round quickly. The hidden car can still be claimed.
	var id: String = CarData.SPOTS.keys()[0]
	var spot: Dictionary = CarData.SPOTS[id]
	var road := Route.new(spot.evening, spot.get("route", Route.FIRST))
	var cars := HiddenCars.new()
	root.add_child(cars)
	cars.setup(road, spot.trips, [])
	cars.setup(road, spot.trips, [])
	var claimed: Array = []
	cars.car_found.connect(func(i: String) -> void: claimed.append(i))
	var p := Player.new()
	p.s = cars.placed[id]
	p.d = -6.2
	for i in 120:
		cars.step(1.0 / 60.0, p)
	await frames(3)
	ok(claimed == [id], "the hidden car is claimed")
	ok(cars.get_child_count() == cars.placed.size(), "and it leaves the road")
	p.free()
	print("%d failed" % bad)
	quit(1 if bad else 0)
