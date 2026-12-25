extends Node
## The first thing that runs: puts the name of the game on the screen, then loads everything else behind it.


func _ready() -> void:
	var tree := get_tree()
	if "--autodrive" in OS.get_cmdline_user_args():
		tree.change_scene_to_file.call_deferred("res://main.tscn")
		return
	Board.begin()
	var screen := Loading.new(true)
	tree.root.add_child.call_deferred(screen)
	await tree.process_frame
	await tree.process_frame
	get_viewport().disable_3d = true
	var main: Node = load("res://main.tscn").instantiate()
	main.loading = screen
	tree.paused = true
	tree.root.add_child(main)
	tree.current_scene = main
	if main.state == main.LOADING or not main.is_started:
		await main.started
	if not Words.asked and main.opening:
		await Words.ask(screen)
	get_viewport().disable_3d = false
	screen.show_part(1.0)
	for i in 2:
		await tree.process_frame
	tree.paused = false
	screen.close()
	queue_free()
