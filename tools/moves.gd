extends SceneTree
## Turns art_source/out/moves.bin into the picture of poses that the people shader reads:
## godot --headless --path . -s tools/moves.gd


func _initialize() -> void:
	var b := FileAccess.get_file_as_bytes("res://art_source/out/moves.bin")
	var img := Image.create_from_data(b.decode_s32(0), b.decode_s32(4), false, Image.FORMAT_RGBAH, b.slice(8))
	print("saved ", error_string(ResourceSaver.save(ImageTexture.create_from_image(img), "res://assets/models/people_moves.res", ResourceSaver.FLAG_COMPRESS)), " ", img.get_size())
	quit()
