extends SceneTree
## Pictures of the workshop and its parts: godot --path . -s tests/workshop_shots.gd -- DIR [name ...]

const SETS := {
	"nganya": ["matatu_14", "paint", {"paint": "purple", "graphic": "flames", "accent": "orange", "third": "yellow", "rims": "dish", "rim_colour": "gold", "front": "nudge", "rear": "wing", "roof": "bar", "skirts": "match", "lamps": "ice", "under": "purple", "strips": "blue", "exhaust": "twin", "flaps": "red", "slogan": "wivu", "covers": "velvet", "board": "wood", "grip_cover": "red", "mirror": "dice", "toy": "dog", "cabin_glow": "purple"}],
	"wave": ["matatu_14", "graphics", {"paint": "teal", "graphic": "sweep", "accent": "night", "third": "white", "rims": "five", "front": "bull", "roof": "luggage", "rear": "ladder", "flaps": "white", "slogan": "late", "covers": "leopard", "board": "fur", "grip_cover": "wood", "mirror": "beads", "toy": "herd"}],
	"factory": ["matatu_14", "wheels", {"paint": "blue", "rims": "mesh", "callipers": "red"}],
	"nyota": ["nyota", "graphics", {"paint": "cream", "graphic": "beads", "accent": "red", "third": "night", "rims": "turbine", "strips": "green", "rear": "wing", "skirts": "chrome", "roof": "rack", "slogan": "baraka", "covers": "beads", "board": "beads", "mirror": "ball", "toy": "rhino", "cabin_glow": "green"}],
	"sungura": ["sungura", "graphics", {"paint": "sky", "graphic": "stripes", "accent": "white", "third": "red", "rims": "steel", "roof": "rack", "rear": "lip", "front": "lip", "slogan": "chai", "covers": "tartan", "mirror": "shoes", "toy": "flowers", "grip_cover": "leopard"}],
	"mzee": ["mzee", "paint", {"slogan": "pothole", "paint": "maroon", "finish": "pearl", "accent": "gold", "rims": "ten", "rear": "wing", "exhaust": "sport"}],
	"shamba": ["shamba", "graphics", {"slogan": "pothole", "paint": "orange", "graphic": "twotone", "accent": "cream", "third": "night", "rims": "trail", "springs": "raised", "front": "bull", "roof": "bar", "rear": "lip"}],
	"kifaru": ["kifaru", "chassis", {"slogan": "pothole", "paint": "yellow", "graphic": "zebra", "accent": "night", "rims": "trail", "front": "nudge", "roof": "luggage", "springs": "raised", "tread": "trail", "rear": "ladder"}],
	"umeme": ["umeme", "engine", {"paint": "white", "graphic": "bolt", "accent": "blue", "third": "sky", "rims": "ten", "rim_colour": "blue", "callipers": "yellow", "rear": "wing", "under": "blue", "exhaust": "side", "turbo": "big", "springs": "low", "slogan": "pole", "covers": "quilt", "board": "chrome", "mirror": "mirrorball", "toy": "giraffe", "cabin_glow": "blue"}],
	"dhahabu": ["dhahabu", "paint", {"finish": "mirror", "graphic": "checks", "paint": "gold", "accent": "night", "third": "white", "rims": "dish", "rim_colour": "gold"}],
	"splash": ["matatu_14", "graphics", {"paint": "lime", "graphic": "splash", "accent": "pink", "third": "navy", "finish": "metallic", "rims": "turbine", "rim_colour": "white"}],
}

var main: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	Career.test_path = "user://workshop_shots.json"
	DirAccess.remove_absolute(Career.test_path)
	Weather.force = int(OS.get_environment("RAIN"))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.money = 900000
	c.home = 3
	c.garages = ["lockup", "yard", "depot"]
	for n: String in SETS:
		if args.size() > 1 and not n in args:
			continue
		c._add_car(SETS[n][0], 0.0)
		var ui: WorkshopUi = main.garage
		ui.open(c.cars[-1].uid)
		for slot: String in SETS[n][2]:
			ui.try_on(slot, SETS[n][2][slot])
		ui._pick_group(SETS[n][1])
		for view: String in OS.get_environment("VIEWS").split(",") if OS.has_environment("VIEWS") else ["side", "back"]:
			ui._look_from(view)
			for i in 45:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/w_%s_%s.jpg" % [args[0], n, view], 0.9)
		if OS.has_environment("DRIVE"):
			ui.buy()
		ui.close()
		if OS.has_environment("DRIVE"):
			main.career.active = main.career.cars[-1].uid
			main._on_work("drive")
			main.cam_mode = 3
			for i in 30:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/w_%s_zdrive.jpg" % [args[0], n], 0.9)
			main.cam_mode = 0
			main._menu()
	quit()
