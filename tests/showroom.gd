extends SceneTree
## Photographs models in the game's own light, to check them close up:
## godot -s tests/showroom.gd -- OUT.png [--eve] car hatch p0 p1 ... (car models, or people parts)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var eve := "--eve" in args
	var names := Array(args.slice(1)).filter(func(a: String) -> bool: return not a.begins_with("--"))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := PanoramaSkyMaterial.new()
	sky.panorama = Mats.tex("sky_eve" if eve else "sky_day")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ambient_light_energy = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, -150, 0)
	sun.light_color = Color("fff1dd")
	sun.light_energy = 1.05
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := Mats.surface("asphalt").duplicate() as StandardMaterial3D
	gm.uv1_scale = Vector3(16, 16, 16)
	gm.vertex_color_use_as_albedo = false
	ground.material_override = gm
	root.add_child(ground)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var person_like := names.all(func(a: String) -> bool: return a.begins_with("p") or a == "rider")
	var gap := 0.85 if person_like else 5.2
	var i := 0
	for n: String in names:
		for view in (1 if person_like else 2):
			var node: Node3D
			if CarData.CARS.has(n):
				node = Vehicles.player_car(n)
			elif n == "boda":
				node = Vehicles.traffic(n, rng).node
			elif person_like:
				var mi := MeshInstance3D.new()
				mi.mesh = Vehicles.mesh("people", n)
				mi.material_override = Mats.people()
				node = mi
			else:
				node = Node3D.new()
				node.add_child(Vehicles.model(n, Vehicles.body_paint("pan_" + n, Vehicles.PAINTS[i % 7])))
				node.add_child(Vehicles.ground_shadow(4.5, 1.8))
			node.position = Vector3((i - (names.size() - 1) * 0.5) * gap, 0, 0.0 if view == 0 else -7.0)
			node.rotation.y = (PI + (0.5 if i % 2 else -0.3)) if person_like else (PI - 0.7 if view == 0 else 0.7)
			root.add_child(node)
			var tris := 0
			for m: MeshInstance3D in ([node] if node is MeshInstance3D else node.get_children()):
				for k in m.mesh.get_surface_count():
					tris += m.mesh.surface_get_array_index_len(k) / 3
			if view == 0:
				print(n, " triangles ", tris)
		i += 1
	var wide := names.size() * gap
	cam.fov = 40
	if person_like:
		cam.position = Vector3(0, 1.45, wide * 0.85 + 1.0)
		cam.look_at(Vector3(0, 0.92, 0))
	else:
		cam.position = Vector3(0, 1.9 + wide * 0.10, wide * 0.62 + 2.6)
		cam.look_at(Vector3(0, 0.5, -1.6))
	for k in 6:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
