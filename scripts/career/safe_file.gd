class_name SafeFile
## Writes a file so that a phone dying, or running out of space, halfway through can't lose what was there.
## The version before the last one stays beside it, for when the newest cannot be read.


static func put(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	var good := f.get_error() == OK
	f.close()
	# A full phone writes only a part without a word.
	if not good or FileAccess.get_file_as_bytes(path + ".new").size() != bytes.size():
		DirAccess.remove_absolute(path + ".new")
		return false
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".old")
	return DirAccess.rename_absolute(path + ".new", path) == OK


## The files to try, best first. Without the file itself there is nothing: the older version alone was left by somebody who started over.
static func copies(path: String) -> Array[String]:
	var out: Array[String] = []
	if FileAccess.file_exists(path):
		out.append(path)
		if FileAccess.file_exists(path + ".old"):
			out.append(path + ".old")
	return out


static func drop(path: String) -> void:
	for p: String in [path, path + ".old", path + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
