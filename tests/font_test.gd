extends SceneTree
## Every sign the game writes is in its own letters, so none is missing in a browser: godot --headless --path . -s tests/font_test.gd


func _initialize() -> void:
	Career.test_path = "user://font_test.json"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var missing := {}
	var escaped := RegEx.create_from_string("\\\\u([0-9a-fA-F]{4})")
	var folders: Array[String] = ["res://scripts"]
	while not folders.is_empty():
		var d: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(d):
			folders.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd"):
				continue
			var words := FileAccess.get_file_as_string(d + "/" + f)
			for m in escaped.search_all(words):
				words += String.chr(m.get_string(1).hex_to_int())
			for i in words.length():
				var u := words.unicode_at(i)
				if u > 126 and not _known(u):
					missing["%s in %s" % [String.chr(u), f]] = true
	print("ok    every sign has a letter shape" if missing.is_empty() else "FAIL  no letter shape for %s" % ", ".join(missing.keys()))
	quit(0 if missing.is_empty() else 1)


func _known(u: int) -> bool:
	return ThemeDB.fallback_font.has_char(u) or ThemeDB.fallback_font.fallbacks.any(func(f: Font) -> bool: return f.has_char(u))
