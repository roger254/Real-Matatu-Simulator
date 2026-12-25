extends SceneTree
## Photographs the thorn tree for use far away: godot -s art_source/acacia_far.gd (writes assets/tex/acacia_far.png)


func _initialize() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.85
	vp.add_child(env)
	for p: String in ["trunk", "leaves"]:
		var mi := MeshInstance3D.new()
		mi.mesh = Vehicles.mesh("acacia", p)
		mi.material_override = Mats.leaves() if p == "leaves" else Mats.bark()
		vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 12.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 5.95, 40), Vector3(0, 5.95, 0))
	for i in 6:
		await process_frame
	var img := vp.get_texture().get_image()
	img.save_png("res://assets/tex/acacia_far.png")
	quit()
