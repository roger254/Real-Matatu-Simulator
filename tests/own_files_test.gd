extends SceneTree
## The player's own picture and songs: godot --headless --path . -s tests/own_files_test.gd
## The file picker itself is never opened; tests answer in its place.

const DIR := "user://own_files_test"

## The upper edge of the number plate on the back of each model. Above it the picture may begin.
const PLATE := {"matatu": 0.8, "nyota": 0.575, "sungura": 0.615, "mzee": 0.715, "shamba": 0.775, "kifaru": 0.715, "umeme": 0.615}

var _bad := 0


func ok(what: bool, words: String) -> void:
	print(("ok    " if what else "FAIL  ") + words)
	_bad += 0 if what else 1


func write(name: String, b: PackedByteArray) -> String:
	var f := FileAccess.open(DIR + "/" + name, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	return DIR + "/" + name


func clean(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)


func _initialize() -> void:
	PoliceStop.always = 0
	Career.test_path = "user://own_files_test.json"
	OwnMusic.folder = "user://own_files_test_music"
	DirAccess.remove_absolute(Career.test_path)
	DirAccess.make_dir_recursive_absolute(DIR)
	for d: String in [DIR, OwnMusic.folder, "user://own_files_test_pictures"]:
		clean(d)
	_pictures()
	_songs()
	await _game()
	print("own files: ", "all good" if _bad == 0 else "%d failed" % _bad)
	quit(1 if _bad else 0)


## Red on the left, blue on the right.
static func sample(w: int, h: int) -> Image:
	var i := Image.create(w, h, false, Image.FORMAT_RGB8)
	i.fill(Color.RED)
	i.fill_rect(Rect2i(w / 2, 0, w / 2, h), Color.BLUE)
	return i


## A photo with a note that says which way up it is.
static func turned(jpg: PackedByteArray, turn: int) -> PackedByteArray:
	var out := jpg.slice(0, 2)
	out.append_array(PackedByteArray([0xFF, 0xE1, 0, 34]))
	out.append_array("Exif".to_ascii_buffer())
	out.append_array(PackedByteArray([0, 0, 0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 1, 1, 0x12, 0, 3, 0, 0, 0, 1, 0, turn, 0, 0, 0, 0, 0, 0]))
	out.append_array(jpg.slice(2))
	return out


func _pictures() -> void:
	var photo := sample(800, 600)
	var jpg := photo.save_jpg_to_buffer(0.9)
	for f: Array in [["a.jpg", jpg], ["b", photo.save_png_to_buffer()], ["c.txt", photo.save_webp_to_buffer()], ["d.webp", photo.save_webp_to_buffer(true)]]:
		var got := OwnFiles.picture(write(f[0], f[1]))
		ok(got.has("image") and got.image.get_width() == 800, "%s opens, whatever its name says" % OwnFiles.kind(f[1]))
	var up := OwnFiles.picture(write("turn.jpg", turned(jpg, 6)))
	ok(up.has("image") and up.image.get_width() == 600 and up.image.get_pixel(300, 100).r > 0.8 and up.image.get_pixel(300, 700).b > 0.8, "a photo taken upright stands upright")
	up = OwnFiles.picture(write("turn.jpg", turned(jpg, 3)))
	ok(up.has("image") and up.image.get_pixel(100, 300).b > 0.8, "and one taken upside down is turned over")
	ok(OwnFiles.picture(write("half.jpg", jpg.slice(0, 200))).has("error"), "half a picture is refused")
	ok(OwnFiles.picture(write("half.png", photo.save_png_to_buffer().slice(0, 300))).has("error"), "half a PNG too")
	ok(OwnFiles.picture(write("words.jpg", "This is not a picture at all, only a few words.".to_utf8_buffer())).error.contains("kind"), "words are not a picture")
	ok(OwnFiles.picture(write("empty.jpg", PackedByteArray())).has("error") and OwnFiles.picture(DIR + "/nothing").has("error"), "nor is an empty or missing file")
	ok(OwnFiles.picture(write("tiny.png", sample(8, 8).save_png_to_buffer())).error.contains("small"), "or a tiny one")
	var huge := photo.save_png_to_buffer()
	huge[17] = 1        # says it is over 65,000 wide
	ok(OwnFiles.picture(write("huge.png", huge)).error.contains("too large"), "a huge one is refused before it is unpacked")
	ok(OwnFiles.read(write("big", jpg), 1000).error.contains("too big"), "so is a big file")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 60:
		var b := turned(jpg, 6).slice(0, 4000)
		for j in 12:
			b[rng.randi_range(3, 700)] = rng.randi() % 256
		OwnFiles.picture(write("junk.jpg", b))
	ok(true, "sixty broken pictures do no harm")

	var c := Career.new()
	c.home = 3
	var car := c._add_car("matatu_14", 0.0)
	ok(c.picture.put(car.uid, DIR + "/a.jpg") == "" and c.picture.has(car.uid), "a car takes the picture")
	var first := c.picture.file(car.uid)
	var kept := Image.load_from_file(first)
	ok(kept.get_size() == Vector2i(OwnPicture.WIDE, OwnPicture.HIGH), "as a small copy of the game's own")
	DirAccess.remove_absolute(DIR + "/a.jpg")
	ok(not c.picture.shown(car.uid).is_empty(), "which stays when the photo is gone")
	ok(c.picture.put(car.uid, DIR + "/words.jpg") != "" and c.picture.file(car.uid) == first, "a bad file leaves the old picture")
	c.picture.move(car.uid, "back")
	c.store()
	var again := Career.new()
	again.load_save()
	ok(again.picture.shown(car.uid) == {"file": first, "place": "back"}, "it is saved")
	ok(c.picture.put(car.uid, DIR + "/b") == "" and not FileAccess.file_exists(first) and c.picture.place(car.uid) == "back", "a new picture replaces it")
	var code := LiveryCode.write(c.workshop.fit(car))
	var last := c.picture.file(car.uid)
	c.sell_car(car.uid)
	ok(not FileAccess.file_exists(last) and not c.picture.has(car.uid), "selling the car takes the picture off the phone")
	ok(LiveryCode.read(code).keys().all(func(k: String) -> bool: return k != "picture"), "a design code never holds it")
	c.picture.restore({"1": 4, str(car.uid): {"place": "moon", "stamp": 1}}, c.cars)
	ok(c.picture.save().is_empty(), "a broken save does no harm")


## Silence, as a real MP3.
static func mp3(seconds: float) -> PackedByteArray:
	var frame := PackedByteArray([0xFF, 0xFB, 0x90, 0x00])
	frame.resize(417)
	var out := PackedByteArray()
	for i in int(seconds * 38.28):
		out.append_array(frame)
	return out


static func tag(title: String, artist: String) -> PackedByteArray:
	var body := PackedByteArray()
	var wide := PackedByteArray([1]) + PackedByteArray([0xFF, 0xFE]) + title.to_utf16_buffer()
	for f: Array in [["TIT2", wide], ["TPE1", PackedByteArray([0]) + artist.to_ascii_buffer()]]:
		body.append_array(f[0].to_ascii_buffer() + PackedByteArray([0, 0, 0, f[1].size(), 0, 0]) + f[1])
	return "ID3".to_ascii_buffer() + PackedByteArray([3, 0, 0, 0, 0, body.size() >> 7, body.size() & 127]) + body


func _songs() -> void:
	ok(OwnMusic.songs().is_empty(), "no songs at first")
	ok(OwnMusic.add(write("one.mp3", tag("Safari Njema", "Otis") + mp3(4.0))) == "" and OwnMusic.songs()[0].name == "Safari Njema, Otis", "an MP3 goes in under its own title")
	ok(OwnMusic.add(DIR + "/one.mp3").contains("already"), "but not twice")
	ok(OwnMusic.add(write("two_words.mp3", mp3(3.0))) == "" and OwnMusic.songs()[1].name == "two words", "one without a title is called after its file")
	var ogg := FileAccess.get_file_as_bytes("res://assets/music/gospel/stand_in.ogg")
	ok(OwnMusic.add(write("three.ogg", ogg)) == "", "an OGG goes in")
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data.resize(22050 * 4)
	var quiet := PackedByteArray()
	quiet.resize(22050 * 4)
	w.data = quiet
	w.save_to_wav(DIR + "/four.wav")
	ok(OwnMusic.add(DIR + "/four.wav") == "", "and a WAV")
	ok(OwnMusic.title(mp3(1.0), "mp3", "content://com.android.externalstorage.documents/document/primary%3AMusic%2FMy%20song.mp3") == "My song", "the phone's address gives a name too")
	ok(OwnMusic.title(mp3(1.0), "mp3", "content://media/document/audio%3A1234") == "", "unless it is only a number")
	var n := OwnMusic.songs().size()
	var m4a := PackedByteArray([0, 0, 0, 32]) + "ftypM4A ".to_ascii_buffer()
	m4a.resize(5000)
	ok(OwnMusic.add(write("five.m4a", m4a)).contains("kind"), "an M4A can't be played, and it says so")
	ok(OwnMusic.add(write("six.ogg", ogg.slice(0, 3000))) != "" and OwnMusic.add(write("seven.mp3", tag("x", "y") + "nothing here".to_ascii_buffer())) != "", "damaged songs stay out")
	ok(OwnMusic.songs().size() == n, "only the good ones are kept")
	OwnMusic._list = null
	ok(OwnMusic.songs().size() == n, "the list is still there next time")
	ok(FileAccess.file_exists(OwnMusic.folder + "/" + OwnMusic.songs()[0].file), "with the songs")


func _game() -> void:
	Weather.force = 0
	DirAccess.remove_absolute(Career.test_path)
	OwnFiles.stand_in = func(_many: bool) -> PackedStringArray: return PackedStringArray([DIR + "/b"])
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var c: Career = main.career
	c.licensed = true
	c.home = 3
	c.trips = 4
	for id: String in CarData.CARS:
		var car: Dictionary = c._add_car(id, 0.0) if c.cars.all(func(x: Dictionary) -> bool: return x.id != id) else c.cars[0]
		main.garage.open(car.uid)
		main.garage._pick_group("graphics")
		OwnFiles.pick(OwnFiles.PICTURES, false, main.garage.use_picture)
		c.picture.move(car.uid, "all")
		main.garage._pictured(car)
		var sheets: Array = main.player._body.get_node("parts").get_children().filter(func(n: Node) -> bool: return n.is_in_group("own_picture"))
		ok(sheets.size() == 6 and sheets.all(func(n: MeshInstance3D) -> bool: return n.get_aabb().size.length() < 4.0), "%s wears it on both sides and the back" % id)
		var low: float = sheets.filter(func(n: MeshInstance3D) -> bool: return n.get_aabb().size.z < n.get_aabb().size.x).map(func(n: MeshInstance3D) -> float: return n.get_aabb().position.y).min()
		ok(low > PLATE[CarData.CARS[id].model], "%s: the number plate stays in sight below it" % id)
		main.garage.close()
	var r: Radio = main.radio
	r.station = "benga"
	r.next()
	ok(r.station == Radio.OWN and r.label().contains("your music"), "your music is one more station")
	main._on_work("drive")
	for i in 200:
		await process_frame
		if r._player.stream != null:
			break
	ok(r._player.stream != null and r._player.playing, "and plays while you drive")
	for s: Dictionary in OwnMusic.songs():
		write("../own_files_test_music/" + s.file, PackedByteArray([1, 2, 3]))
	r._queue.clear()
	r._next_track()
	for i in 200:
		await process_frame
	ok(r._player.stream == null and r._loading == null, "songs that broke later end in silence")
	main._menu()
	main.music_ui.open()
	await main.music_ui.take(PackedStringArray([DIR + "/three.ogg", DIR + "/five.m4a"]))
	ok(main.music_ui._note.contains("kind"), "the page says what went wrong")
	for s: Dictionary in OwnMusic.songs().duplicate():
		OwnMusic.remove(s.file)
	main.music_ui.close()
	ok(r.station == "off" and DirAccess.get_files_at(OwnMusic.folder).size() == 1, "taking the songs out empties the folder")
	r.station = "benga"
	r.next()
	ok(r.station == "off", "without songs the station is skipped")
	OwnFiles.stand_in = Callable()
