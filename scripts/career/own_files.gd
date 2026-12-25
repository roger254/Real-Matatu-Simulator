class_name OwnFiles
extends RefCounted
## Pictures and songs of the player's own. The phone's file picker gives an address, the file is read once and checked,
## and the game keeps its own copy in user://. Nothing here is ever sent anywhere, and no permission is needed.

const CHUNK := 1 << 20
const PICTURE_MOST := 25 << 20       # bytes
const PIXELS_MOST := 30000000        # more would not fit in the memory of a cheap phone
const SONG_MOST := 20 << 20

const PICTURES := ["*.jpg,*.jpeg,*.png,*.webp;Pictures;image/jpeg,image/png,image/webp"]
const SONGS := ["*.mp3,*.ogg,*.wav;Music;audio/mpeg,audio/ogg,audio/x-wav"]

static var stand_in := Callable()    # tests answer in place of the picker: gets (many), returns the addresses


## Whether this device has a file picker.
static func can_pick() -> bool:
	return stand_in.is_valid() or DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


## Opens the picker. done gets the addresses; it is not called when the player changes their mind.
static func pick(filters: Array, many: bool, done: Callable) -> void:
	if stand_in.is_valid():
		done.call(stand_in.call(many))
		return
	if not can_pick():
		return
	var mode := DisplayServer.FILE_DIALOG_MODE_OPEN_FILES if many else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var answer := func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if ok and not paths.is_empty() and done.is_valid():
			done.call_deferred(paths)
	DisplayServer.file_dialog_show("", "", "", false, mode, PackedStringArray(filters), answer)


## Reads a whole file. {bytes} or {error}. It stops at the limit, because some addresses don't tell how long the file is.
static func read(address: String, most: int) -> Dictionary:
	var f := FileAccess.open(address, FileAccess.READ)
	if f == null:
		return {"error": "That file could not be opened."}
	if f.get_length() > most:
		return {"error": "That file is too big. The most is %d MB." % (most >> 20)}
	var out := PackedByteArray()
	while true:
		var part := f.get_buffer(CHUNK)
		out.append_array(part)
		if out.size() > most:
			return {"error": "That file is too big. The most is %d MB." % (most >> 20)}
		if part.size() < CHUNK:
			break
	return {"bytes": out} if not out.is_empty() else {"error": "That file is empty."}


static func _starts(b: PackedByteArray, at: int, word: String) -> bool:
	return b.size() >= at + word.length() and b.slice(at, at + word.length()).get_string_from_ascii() == word


## "jpg", "png", "webp", "mp3", "ogg", "wav" or "". By what is inside, since addresses often have no ending.
static func kind(b: PackedByteArray) -> String:
	if b.size() < 32:
		return ""
	if b[0] == 0xFF and b[1] == 0xD8 and b[2] == 0xFF:
		return "jpg"
	if b[0] == 0x89 and _starts(b, 1, "PNG"):
		return "png"
	if _starts(b, 0, "RIFF"):
		return "webp" if _starts(b, 8, "WEBP") else "wav" if _starts(b, 8, "WAVE") else ""
	if _starts(b, 0, "OggS"):
		return "ogg" if _starts(b, 29, "vorbis") else ""
	# Layer 3 only: the same mark with layer 0 is an AAC file.
	if _starts(b, 0, "ID3") or (b[0] == 0xFF and (b[1] & 0xE6) == 0xE2):
		return "mp3"
	return ""


static func _be(b: PackedByteArray, at: int, n: int) -> int:
	var v := 0
	for i in n:
		v = (v << 8) | (b[at + i] if at + i < b.size() else 0)
	return v


## How large a picture is and which way up, read from its head without unpacking it. [width, height, turn as in EXIF]
static func measure(b: PackedByteArray, what: String) -> Array:
	match what:
		"png":
			return [_be(b, 16, 4), _be(b, 20, 4), 1]
		"webp":
			if _starts(b, 12, "VP8X"):
				return [1 + (b[24] | b[25] << 8 | b[26] << 16), 1 + (b[27] | b[28] << 8 | b[29] << 16), 1]
			if _starts(b, 12, "VP8L"):
				var v := b.decode_u32(21)
				return [1 + (v & 0x3FFF), 1 + ((v >> 14) & 0x3FFF), 1]
			return [b.decode_u16(26) & 0x3FFF, b.decode_u16(28) & 0x3FFF, 1]
		"jpg":
			var turn := 1
			var at := 2
			while at + 9 < b.size() and b[at] == 0xFF:
				var mark := b[at + 1]
				if mark == 0xFF:
					at += 1
					continue
				if mark >= 0xC0 and mark <= 0xCF and not mark in [0xC4, 0xC8, 0xCC]:
					return [_be(b, at + 7, 2), _be(b, at + 5, 2), turn]
				if mark == 0xE1 and _starts(b, at + 4, "Exif"):
					turn = _turn(b, at + 10)
				at += 2 + maxi(2, _be(b, at + 2, 2))
	return [0, 0, 1]


## Phones store photos lying down, with a note that says how to turn them.
static func _turn(b: PackedByteArray, tiff: int) -> int:
	if tiff + 8 > b.size():
		return 1
	var little := b[tiff] == 0x49
	var num := func(at: int, n: int) -> int:
		if not little:
			return _be(b, at, n)
		var v := 0
		for i in n:
			v |= (b[at + i] if at + i < b.size() else 0) << (8 * i)
		return v
	var dir: int = tiff + num.call(tiff + 4, 4)
	for i in mini(num.call(dir, 2), 64):
		var e := dir + 2 + i * 12
		if num.call(e, 2) == 0x0112:
			var t: int = num.call(e + 8, 2)
			return t if t >= 1 and t <= 8 else 1
	return 1


## Unpacks a picture. {image} or {error}
static func picture(address: String) -> Dictionary:
	var got := read(address, PICTURE_MOST)
	if got.has("error"):
		return got
	var b: PackedByteArray = got.bytes
	var what := kind(b)
	if not what in ["jpg", "png", "webp"]:
		return {"error": "The game can't read that kind of file. Pick a JPG, PNG or WebP picture."}
	var size := measure(b, what)
	if size[0] * size[1] > PIXELS_MOST:
		return {"error": "That picture is too large to open. Take a screenshot of it and pick that."}
	var image := Image.new()
	var err := ERR_FILE_CORRUPT
	if size[0] > 0 and size[1] > 0:
		match what:
			"jpg": err = image.load_jpg_from_buffer(b)
			"png": err = image.load_png_from_buffer(b)
			"webp": err = image.load_webp_from_buffer(b)
	if err != OK or image.is_empty():
		return {"error": "That picture is damaged and can't be opened."}
	if minf(size[0], size[1]) < 32:
		return {"error": "That picture is too small."}
	# A smaller copy first: turning a whole photo takes long on a phone.
	var most := maxi(image.get_width(), image.get_height())
	if most > 1024:
		image.resize(maxi(1, image.get_width() * 1024 / most), maxi(1, image.get_height() * 1024 / most), Image.INTERPOLATE_BILINEAR if most < 2048 else Image.INTERPOLATE_TRILINEAR)
	image.clear_mipmaps()
	match size[2]:
		2: image.flip_x()
		3: image.rotate_180()
		4: image.flip_y()
		5:
			image.rotate_90(CLOCKWISE)
			image.flip_x()
		6: image.rotate_90(CLOCKWISE)
		7:
			image.rotate_90(COUNTERCLOCKWISE)
			image.flip_x()
		8: image.rotate_90(COUNTERCLOCKWISE)
	return {"image": image}
