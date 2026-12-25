extends CanvasLayer
## Starts the game again while it runs, with another career, and hands the plan to the new tester menu.


func run(main: Node, plan: Dictionary) -> void:
	layer = 50
	var dark := ColorRect.new()
	dark.color = Hud.INK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	var l := CareerUi.text(dark, plan.get("name", "One moment"), 34, Color.WHITE)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	var parent := main.get_parent()
	var first := tree.current_scene == main
	# The old streets go first, so that a phone never holds two cities.
	parent.remove_child(main)
	main.free()
	await tree.process_frame
	var fresh: Node = load("res://main.tscn").instantiate()
	parent.add_child(fresh)
	if first:
		tree.current_scene = fresh
	fresh.tester.arrive(plan)
	await tree.process_frame
	queue_free()
