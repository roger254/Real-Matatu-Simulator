class_name OwnMusic
extends RefCounted
## Songs the player took from their phone, as one more station on the radio. The copies stay in user://.

const MOST := 40
const ROOM := 250 << 20      # bytes for all songs together

static var folder := "user://my_music"
static var _list: Variant = null     # [{file, name, bytes}], null until it has been read


static func songs() -> Array:
	if _list == null:
		_list = []
		var f := FileAccess.open(folder + "/list.json", FileAccess.READ)
		var data: Variant = JSON.parse_string(f.get_as_text()) if f else null
		for d: Variant in data if data is Array else []:
			if d is Dictionary and d.get("file") is String and d.file.is_valid_filename() and FileAccess.file_exists(folder + "/" + d.file):
				_list.append({"file": d.file, "name": str(d.get("name", "Song")), "bytes": int(d.bytes) if d.get("bytes") is float else 0})
	return _list


static func _store() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var f := FileAccess.open(folder + "/list.json.new", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_list))
		f.close()
		DirAccess.rename_absolute(folder + "/list.json.new", folder + "/list.json")


## Takes one song in. Returns what went wrong, or "".
static func add(address: String) -> String:
	if songs().size() >= MOST:
		return "There is room for %d songs." % MOST
	var got := OwnFiles.read(address, OwnFiles.SONG_MOST)
	if got.has("error"):
		return got.error
	var b: PackedByteArray = got.bytes
	var what := OwnFiles.kind(b)
	if not what in ["mp3", "ogg", "wav"]:
		return "The game can't play that kind of file. MP3, OGG and WAV work."
	var used := 0
	for s: Dictionary in songs():
		used += s.bytes
	if used + b.size() > ROOM:
		return "Your songs take up all the room there is for them. Take some out first."
	var stream := _open(b, what)
	if stream == null or stream.get_length() < 1.0:
		return "That song is damaged and can't be played."
	var name := title(b, what, address)
	if name == "":
		name = "Song %d" % (songs().size() + 1)
	if songs().any(func(s: Dictionary) -> bool: return s.name == name and s.bytes == b.size()):
		return "%s is in your music already." % name
	DirAccess.make_dir_recursive_absolute(folder)
	var file := "%d_%d.%s" % [Time.get_unix_time_from_system(), randi() % 100000, what]
	var f := FileAccess.open(folder + "/" + file, FileAccess.WRITE)
	var fine := f != null and f.store_buffer(b)
	if f:
		f.close()
	if not fine:
		DirAccess.remove_absolute(folder + "/" + file)
		return "The phone has no room left for that song."
	songs().append({"file": file, "name": name, "bytes": b.size()})
	_store()
	return ""


static func remove(file: String) -> void:
	_list = songs().filter(func(s: Dictionary) -> bool: return s.file != file)
	DirAccess.remove_absolute(folder + "/" + file)
	_store()


static func _open(b: PackedByteArray, what: String) -> AudioStream:
	match what:
		"mp3": return AudioStreamMP3.load_from_buffer(b)
		"ogg": return AudioStreamOggVorbis.load_from_buffer(b)
		"wav": return AudioStreamWAV.load_from_buffer(b)
	return null


## Opens a song that was taken in. Safe to call away from the main thread. null when it can't be played.
static func open(file: String) -> AudioStream:
	var got := OwnFiles.read(folder + "/" + file, OwnFiles.SONG_MOST)
	if got.has("error"):
		return null
	return _open(got.bytes, OwnFiles.kind(got.bytes))


## The artist and title written in the file, or else the name of the file.
static func title(b: PackedByteArray, what: String, address: String) -> String:
	var t := {}
	if what == "mp3" and OwnFiles._starts(b, 0, "ID3"):
		t = _id3(b)
	elif what == "ogg":
		t = _comments(b)
	var name: String = t.get("title", "")
	if name != "" and t.get("artist", "") != "":
		name = "%s, %s" % [name, t.artist]
	if name == "":
		var last := address.uri_decode().replace(":", "/").get_file()
		if last.get_extension().to_lower() in ["mp3", "ogg", "wav", "oga"]:
			name = last.get_basename().replace("_", " ")
	return _clean(name)


static func _clean(s: String) -> String:
	var out := ""
	for c in s:
		out += c if c.unicode_at(0) >= 32 else " "
	return out.strip_edges().left(48)


static func _id3(b: PackedByteArray) -> Dictionary:
	var out := {}
	var new := b[3] >= 4
	if b[3] < 3:
		return out
	var seven := func(at: int) -> int: return (b[at] & 127) << 21 | (b[at + 1] & 127) << 14 | (b[at + 2] & 127) << 7 | (b[at + 3] & 127)
	var end: int = mini(10 + seven.call(6), b.size())
	var at := 10
	while at + 11 < end and b[at] != 0:
		var id := b.slice(at, at + 4).get_string_from_ascii()
		var n: int = seven.call(at + 4) if new else OwnFiles._be(b, at + 4, 4)
		if n <= 0 or at + 10 + n > end:
			break
		if id in ["TIT2", "TPE1"] and n > 1 and n < 2000:
			var raw := b.slice(at + 11, at + 10 + n)
			var s := ""
			match b[at + 10]:
				0:
					for x in raw:
						if x == 0:
							break
						s += String.chr(x)
				1:
					s = raw.get_string_from_utf16()
				2:
					for i in range(0, raw.size() - 1, 2):
						s += String.chr(raw[i] << 8 | raw[i + 1])
				3:
					s = raw.get_string_from_utf8()
			out["title" if id == "TIT2" else "artist"] = _clean(s)
		at += 10 + n
	return out


static func _comments(b: PackedByteArray) -> Dictionary:
	var out := {}
	var head := b.slice(0, 8192)
	var mark := PackedByteArray([3]) + "vorbis".to_ascii_buffer()
	for i in range(28, head.size() - 64):
		if head[i] != 3 or head.slice(i, i + 7) != mark:
			continue
		var at := i + 7
		at += 4 + head.decode_u32(at)
		if at + 4 > head.size():
			break
		var count := mini(head.decode_u32(at), 50)
		at += 4
		for j in count:
			if at + 4 > head.size():
				break
			var n := head.decode_u32(at)
			if at + 4 + n > head.size():
				break
			var pair := head.slice(at + 4, at + 4 + n).get_string_from_utf8().split("=", true, 1)
			if pair.size() == 2 and pair[0].to_lower() in ["title", "artist"]:
				out[pair[0].to_lower()] = _clean(pair[1])
			at += 4 + n
		break
	return out
