extends SceneTree
## The menu behind the pause button, in every kind of drive:
## godot --headless --fixed-fps 60 --path . -s tests/menu_test.gd     (with a screen and "-- DIR" it takes pictures)

const PATH := "user://menu_test.json"

var bad := 0
var main: Node
var dir := ""


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func snap(id: String) -> void:
	if dir == "":
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, id], 0.9)


func item(head: String) -> Button:
	for b: Button in main.menu._box.find_children("*", "Button", true, false):
		if b.text == head or b.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == head):
			return b
	return null


func press(head: String) -> void:
	var b := item(head)
	ok(b != null and not b.disabled, "%s can be pressed" % head)
	if b:
		b.pressed.emit()
	await frames(3)


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	Career.test_path = PATH
	PoliceStop.always = 0
	SafeFile.drop(PATH)
	SafeFile.drop("user://menu_test_trip.dat")
	Weather.force = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(3)
	var c: Career = main.career
	c.opened = true
	c.new_hopefuls()
	main._menu()

	# A conductor's shift: nothing of the business is open yet, and leaving costs the pay.
	main._on_work("conduct")
	await frames(30)
	await snap("shift")
	main.conductor.menu_pressed.emit()
	ok(main.state == main.PAUSED and main.menu.is_open(), "the shift has a menu too")
	await snap("shift_menu")
	ok(item("Garage and workshop").disabled and item("Free roam").disabled and item("Map and destination").disabled, "what is not open yet is locked")
	await press("Career")
	ok(main.menu.is_open() and item("Stay") != null, "leaving a shift asks first")
	await snap("shift_ask")
	await press("Stay")
	await press("Carry on")
	ok(main.state == main.CONDUCTING and main.conductor.visible, "and the shift goes on")
	main._pause()
	await press("Career")
	await press("Leave")
	ok(main.state == main.MENU and main.career_ui.visible and c.shifts == 0 and not is_instance_valid(main.conductor.cabin), "or ends without pay")

	# A trip waits while you look at the rest of the game.
	c.licensed = true
	c.stage = "driver"
	c.trips = 12
	c.trust = 9
	c.money = 90000
	main._on_work("drive")
	await frames(5)
	main.player.shove(Route.STAGE_S[1] + 60.0, Route.LANE_OUTER)
	main.trip.next_stage = 2
	main.trip.fares = 700
	main._fill_road()
	await frames(5)
	await snap("drive")
	main._pause()
	await snap("trip_menu")
	ok(item("Crews and fleet").disabled and not item("Property").disabled, "a hired driver sees property, and not yet crews")
	var view: int = main.cam_mode
	await press("Change the view")
	ok(main.cam_mode == view + 1 and main.menu.is_open(), "the view changes behind the menu")
	main.cam_mode = view
	await press("Settings and help")
	ok(main.help_ui.is_open(), "the settings open on top")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not main.help_ui.is_open() and main.menu.is_open(), "and the back button returns to the menu")
	await press("Property")
	ok(main.career_ui.visible and main.career_ui.tab == "property" and TripSave.peek(c).fares == 700, "property opens and the trip waits")
	await snap("property")
	c.buy_car(CarData.FIRST, false)
	await frames(2)
	main.career_ui.open()
	ok(TripSave.keeps(c, TripSave.peek(c)), "also after buying a matatu")
	await snap("waits")
	main._wanted("night")
	ok(item("Keep it") != null, "a night shift asks before it ends the trip")
	await snap("trip_ask")
	await press("Keep it")
	ok(main.career_ui.visible and not main.menu.is_open() and not TripSave.peek(c).is_empty(), "the trip is kept")

	# Free roam while the trip waits.
	main._on_work("roam")
	await frames(5)
	main._pause()
	await snap("roam_menu")
	ok(item("Free roam") == null, "no free roam within a free roam")
	await press("Map and destination")
	ok(main.area.is_open() and not main.menu.is_open(), "the map opens from the menu")
	await snap("map")
	main.area.close()
	await frames(2)
	ok(main.state == main.DRIVING, "and closes back to the road")
	main._pause()
	await press("Garage and workshop")
	await snap("roam_ask")
	await press("Leave")
	ok(main.career_ui.visible and main.career_ui.tab == "garage" and main.roam == null and main.state == main.MENU, "leaving a free roam goes on to the garage")
	ok(not TripSave.peek(c).is_empty(), "and the trip still waits")

	main.places.tests.start(1)
	await frames(3)
	main._pause()
	await press("Phone")
	await press("Leave")
	ok(main.career_ui.tab == "phone" and main.places.tests.running == -1, "a driving test can be left as well")
	Help.big = true
	main._on_work("drive")
	await frames(3)
	main._pause()
	await create_timer(0.4).timeout
	ok(main.menu._box.get_combined_minimum_size().y <= 720.0, "large text still fits")
	await snap("large")
	Help.big = false
	print("%d failed" % bad)
	quit(1 if bad else 0)
