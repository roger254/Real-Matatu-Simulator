extends SceneTree
## The lobby, the way to every page and back, the boot screen and the loading screen:
## godot --headless --fixed-fps 60 --path . -s tests/look_test.gd

const PATH := "user://look_test.json"

var bad := 0
var main: Node
var lobby: Lobby


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func find(id: String) -> Button:
	return lobby.find_child(id, true, false) as Button


func fresh() -> void:
	SafeFile.drop(PATH)
	SafeFile.drop("user://look_test_trip.dat")


## Everything on the page stands within the screen, and no two buttons touch.
func tidy(what: String) -> void:
	await frames(3)
	var screen := Rect2(Vector2.ZERO, lobby.get_viewport_rect().size).grow(1.0)
	var buttons := lobby.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	var fits := lobby.find_children("*", "PanelContainer", true, false).all(func(c: Control) -> bool: return not c.is_visible_in_tree() or screen.encloses(c.get_global_rect()))
	var apart := true
	for i in buttons.size():
		fits = fits and screen.encloses(buttons[i].get_global_rect())
		for j in i:
			apart = apart and not buttons[i].get_global_rect().grow(-1.0).intersects(buttons[j].get_global_rect())
	var board: Control = lobby._in.get_children().filter(func(n: Node) -> bool: return n is PanelContainer)[0]
	ok(fits and apart, "%s: everything fits, and no buttons touch" % what)
	ok(board.get_global_rect().end.y <= screen.size.y - Lobby.NAV - 10.0, "%s: the board ends above the buttons" % what)
	ok(buttons.all(func(b: Button) -> bool: return b.size.y >= 40.0 and b.size.x >= 60.0), "%s: every button is large enough for a thumb" % what)


func _initialize() -> void:
	Career.test_path = PATH
	PoliceStop.always = 0
	Weather.force = 0
	fresh()
	Opening.in_tests = true

	# The first start, behind the boot screen.
	change_scene_to_file("res://boot.tscn")
	var parts: Array[float] = []
	for i in 1200:
		await process_frame
		var screens := root.get_children().filter(func(n: Node) -> bool: return n is Loading)
		if not screens.is_empty() and screens[0].visible:
			if parts.is_empty() or screens[0].part > parts[-1]:
				parts.append(screens[0].part)
		if current_scene and current_scene.get("is_started"):
			break
	main = current_scene
	ok(main != null and main.is_started and parts.size() >= 6, "the boot screen moves in %d steps" % parts.size())
	await create_timer(0.6).timeout
	ok(not main.loading.visible and not paused and not root.disable_3d, "and makes room for the game")
	ok(main.opening != null and main.state == main.DRIVING, "which begins with the dream")
	lobby = main.career_ui.lobby
	var c: Career = main.career
	main.opening = null
	main._new_trip()
	main._menu()
	ok(lobby.on() and lobby.plan().go == "Start shift", "the first job is on the board")
	await tidy("a newcomer")
	for id: String in ["garage", "upgrades", "staff", "property", "phone"]:
		find(id).pressed.emit()
		ok(lobby.on() and lobby._note.text != "", "%s says what opens it" % id)

	# Work begins behind the loading screen.
	find("Go").pressed.emit()
	ok(main.loading.visible and main.state == main.LOADING and paused, "the loading screen covers the road while it is built")
	main._pause()
	main.start_work("drive")
	for i in 600:
		await process_frame
		if main.state != main.LOADING:
			break
	ok(main.state == main.CONDUCTING, "the shift begins, and a second press changed nothing")
	await create_timer(0.6).timeout
	ok(not main.loading.visible and not paused and main.conductor.visible, "with the screen out of the way")
	ok(Warm._held.is_empty(), "nothing extra stays in memory")
	main._pause()
	main.stop_drive()
	ok(lobby.on(), "leaving ends in the lobby")

	# Every step of the career.
	c.licensed = true
	c.stage = "driver"
	c.trips = 6
	c.trust = 9
	c.money = 90000
	main._menu()
	ok(lobby.plan().go == "Drive" and lobby.locked("garage") == "" and lobby.locked("staff") != "", "a hired driver drives, and has no crew yet")
	c.buy_car(CarData.FIRST, false)
	c.waiting_money = 3400
	c.money = 12345678
	main._menu()
	await tidy("an owner")
	ok(find("Collect") != null and find("Collect").text.contains("3,400"), "the crews' money waits on top")
	var had := c.money
	find("Collect").pressed.emit()
	await frames(2)
	ok(c.money > had and find("Collect") == null, "one tap collects it")
	for id: String in ["work", "garage", "staff", "property"]:
		find(id).pressed.emit()
		ok(main.career_ui.visible and main.career_ui.tab == id and not lobby.visible, "%s opens" % id)
		main.career_ui._home.pressed.emit()
		ok(lobby.on(), "and the arrow leads back")
	find("garage").pressed.emit()
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(lobby.on(), "so does the back button of the phone")
	find("map").pressed.emit()
	ok(main.area.is_open(), "the map opens")
	main.area.close()
	ok(lobby.on(), "and closes to the lobby")
	find("upgrades").pressed.emit()
	ok(main.garage.visible, "the workshop opens")
	main.garage.close()
	ok(lobby.on(), "and closes to the lobby as well")
	find("Settings").pressed.emit()
	ok(main.help_ui.is_open(), "the settings open")
	main.help_ui.close()
	c.cars[0].wear = 100.0
	main._menu()
	ok(lobby.plan().go == "Garage" or not c.broken(c.active_car()), "a broken matatu is sent to the garage")
	c.cars[0].wear = 0.0
	Help.big = true
	main._helped()
	main._menu()
	await tidy("larger text")
	Help.big = false
	root.size = Vector2i(2000, 900)
	main._menu()
	await tidy("a long phone")
	root.size = Vector2i(1024, 768)
	main._menu()
	await tidy("a tablet")
	root.size = Vector2i(1280, 720)

	# A trip that waits is the first thing on the board.
	main._on_work("drive")
	await frames(5)
	main.player.shove(Route.STAGE_S[1] + 60.0, Route.LANE_OUTER)
	main.trip.next_stage = 2
	main.trip.fares = 700
	main._pause()
	main.stop_drive()
	ok(lobby.on() and lobby.plan().go == "Carry on" and lobby.plan().about.contains("700"), "a stopped trip waits on the board")
	find("Go").pressed.emit()
	for i in 600:
		await process_frame
		if main.state != main.LOADING:
			break
	ok(main.state == main.DRIVING and main.trip.fares == 700, "and carries on")
	await create_timer(0.6).timeout
	fresh()
	print("%d failed" % bad)
	quit(1 if bad else 0)
