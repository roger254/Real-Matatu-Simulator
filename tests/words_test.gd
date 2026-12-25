extends SceneTree
## The Swahili of the game: every text has some, nothing to fill in gets lost, and labels show it by themselves.
## godot --headless --fixed-fps 60 --path . -s tests/words_test.gd

const PATH := "user://words_test.json"
const LEFT_OUT := ["res://scripts/tester", "res://scripts/words"]     # testers read English
const FEW := 60              # new texts may wait a little for their Swahili, but not for ever
## Pieces of code that look like words.
const NOT_WORDS := ["Exif", "Who", "is a road here", "which road is this beside"]

var bad := 0


func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		bad += 1


func _files(dir: String, out: Array[String]) -> Array[String]:
	if dir not in LEFT_OUT:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd") and f != "auto_driver.gd" and f != "mats.gd":
				out.append(dir + "/" + f)
		for d in DirAccess.get_directories_at(dir):
			_files(dir + "/" + d, out)
	return out


## Every text in the code that a player may see.
func _texts() -> Dictionary:
	var quoted := RegEx.create_from_string("(?<![&^$\\w])\"((?:[^\"\\\\]|\\\\.)*)\"")
	var note := RegEx.create_from_string("\\s#\\s[^\"]*$")
	var id := RegEx.create_from_string("\\.name (==|=) \"[^\"]*\"")
	var code := RegEx.create_from_string("res://|user://|^--|%Y|/root|^\\w+/[\\w/%]+$|\\(\\?:")
	var word := RegEx.create_from_string("^[A-Z][a-z]+[!?.,:]?$")
	var letters := RegEx.create_from_string("[A-Za-z]{2}")
	var out := {}
	for f in _files("res://scripts", []):
		for line in FileAccess.get_file_as_string(f).split("\n"):
			if line.strip_edges().begins_with("#") or line.contains("preload(") or line.contains("push_") or line.contains("print("):
				continue
			for m in quoted.search_all(id.sub(note.sub(line, ""), "", true)):
				var t := m.get_string(1)
				if letters.search(t) and not code.search(t) and (t.strip_edges().contains(" ") or word.search(t)) and t not in NOT_WORDS:
					out[t.c_unescape()] = f.trim_prefix("res://scripts/")
	return out


func _initialize() -> void:
	Career.test_path = PATH
	Words.use("sw")
	var w: Words = Words._swahili

	var texts := _texts()
	var missing := texts.keys().filter(func(t: String) -> bool: return not w._whole.has(t))
	for t: String in missing:
		print("no Swahili yet, %s: %s" % [texts[t], t.c_escape()])
	print("%d texts, %d without Swahili" % [texts.size(), missing.size()])
	ok(texts.size() > 2000, "the texts of the game are found")
	ok(missing.size() <= FEW, "nearly every text has its Swahili (add lines in scripts/words)")

	# What the Swahili fills in must exist in the English.
	var fills := RegEx.create_from_string("%\\+?0?[0-9]*(?:\\.[0-9])?[sdf]|\\{[a-z_]+\\}")
	var holes := RegEx.create_from_string("\\{([0-9]+)\\}")
	var wrong: Array[String] = []
	for english: String in w._whole:
		var most := fills.search_all(english.replace("%%", "")).size()
		var swahili: String = w._whole[english]
		if swahili.strip_edges() == "" or RegEx.create_from_string("%[sd](?![a-z])").search(swahili):
			wrong.append(english)
		for m in holes.search_all(swahili):
			if int(m.get_string(1)) > most or int(m.get_string(1)) < 1:
				wrong.append(english)
	ok(wrong.is_empty(), "nothing is filled in that the English does not have %s" % [wrong])

	for pair: Array in [
		["Garage", "Gereji"],
		["Seats: 9 / 14, 2 standing", "Viti: 9 / 14, 2 wamesimama"],
		["3 days left", "Siku 3 zimebaki"],
		["1 day left", "Siku 1 zimebaki"],
		["Now: tilt the phone", "Sasa: inamisha simu"],
		["Burns 10% less fuel", "Inachoma mafuta 10% kidogo"],
		["Pay all of it with KSh", "Pay all of it with KSh"],
		["17B", "17B"],
		["Achieng, driver", "Achieng, dereva"],
		["Colour: brown", "Rangi: kahawia"],
		["Esther, 4 stars: \"My tea stayed in the cup. All the way.\"", "Esther, nyota 4: \"Chai yangu ilibaki kwa kikombe. Safari yote.\""],
		["", ""],
		["Garage\nBuy", "Gereji\nNunua"],
		["Drive on. Nothing to pay", "Endelea. Hakuna cha kulipa"],
		["The fines came to KSh 500. The fuel cost KSh 1,200.", "Faini zilifika KSh 500. Mafuta yaligharimu KSh 1,200."],
		["The free roam ends here. The fuel comes to KSh 300 and the fines to KSh 500.", "Safari huru inaishia hapa. Mafuta yanafika KSh 300 na faini KSh 500."],
	]:
		var got := String(w._get_message(pair[0], &""))
		ok(got == pair[1], "\"%s\" becomes \"%s\"%s" % [pair[0].c_escape(), pair[1].c_escape(), "" if got == pair[1] else ", not \"%s\"" % got])

	ok(w._get_message(&"Go", &"") == "Gesi" and w._get_message(&"Go", &"indicator") == "Nenda", "a word with two meanings has two words")

	# A label changes by itself, and the code still reads English.
	var l := Label.new()
	l.text = "Garage and workshop"
	root.add_child(l)
	await process_frame
	ok(l.get_total_character_count() == "Gereji na karakana".length() and l.text == "Garage and workshop", "a label shows Swahili and keeps its English")
	Words.use("en")
	await process_frame
	ok(l.get_total_character_count() == l.text.length(), "and goes back to English")
	l.queue_free()

	# The choice is kept with the other settings.
	SafeFile.drop(Help._path())
	Help.load_all()
	ok(Words.language == "en" and Words.asked, "a test begins in English and is not asked")
	Words.in_tests = true
	Help.load_all()
	ok(not Words.asked, "somebody new is asked")
	Help.store()
	Help.load_all()
	ok(not Words.asked, "and still is after other settings were kept")
	Words.pick("sw")
	Words.use("en")
	Help.load_all()
	ok(Words.asked and Words.language == "sw", "the answer is remembered")
	Words.use("en")
	DirAccess.remove_absolute(Help._path())

	# Words change many times a second while driving, so finding them must be quick.
	Words.use("sw")
	var from := Time.get_ticks_usec()
	for i in 1000:
		w._get_message("On time, %d:%02d left" % [i / 60, i % 60], &"")
	var each := (Time.get_ticks_usec() - from) / 1000.0
	print("%.0f microseconds for a new line" % each)
	ok(each < 3000.0, "a new line is found quickly")

	await _first_start()
	print("FAILED %d" % bad if bad else "all good")
	quit(bad)


## Somebody who has never played is asked behind the boot screen, before the dream begins.
func _first_start() -> void:
	Words.use("en")
	SafeFile.drop(PATH)
	DirAccess.remove_absolute(Help._path())
	Words.in_tests = true
	Opening.in_tests = true
	change_scene_to_file("res://boot.tscn")
	var button: Button = null
	for i in 1200:
		await process_frame
		button = root.find_child("sw", true, false) as Button
		if button:
			break
	ok(button != null and paused, "a new player is asked for the language first")
	if button == null:
		return
	button.pressed.emit()
	for i in 60:
		await process_frame
	ok(Words.language == "sw" and not paused and current_scene.opening != null, "the answer starts the game in Swahili")
	ok(root.find_child("sw", true, false) == null, "and the question is gone")
	current_scene.queue_free()
	await process_frame
	Words.use("en")
	DirAccess.remove_absolute(Help._path())
	SafeFile.drop(PATH)
