class_name PhoneLink
## The game's own Android add-on (addons/matatu_phone): writes videos, opens the share sheet and sets one notice.
## Elsewhere, and in the plain Android build, there is no add-on and here() is false.

static var stand_in: Object   # tests put something in place of the phone


static func _phone() -> Object:
	if stand_in:
		return stand_in
	return Engine.get_singleton("MatatuPhone") if Engine.has_singleton("MatatuPhone") else null


static func here() -> bool:
	return _phone() != null


static func can_save_video() -> bool:
	return here() and _phone().canSaveVideo()


static func video_start(path: String, size: Vector2i, fps: int) -> bool:
	return here() and _phone().videoStart(ProjectSettings.globalize_path(path), size.x, size.y, fps)


static func video_frame(picture: Image) -> bool:
	if picture.get_format() != Image.FORMAT_RGBA8:
		picture.convert(Image.FORMAT_RGBA8)
	return here() and _phone().videoFrame(picture.get_data())


static func video_finish() -> bool:
	return here() and _phone().videoFinish()


static func video_stop() -> void:
	if here():
		_phone().videoStop()


## The address of the video in the phone's gallery, or "" when it could not be saved.
static func video_to_gallery(path: String, title: String) -> String:
	return _phone().videoToGallery(ProjectSettings.globalize_path(path), title) if here() else ""


static func video_share(address: String, words: String) -> bool:
	return here() and _phone().videoShare(address, words)


## Asks for permission where Android wants that, and tells answer whether notices may be shown.
static func ask_for_notices(answer: Callable) -> void:
	if not here():
		answer.call(false)
		return
	_phone().connect("notices_answered", answer, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	_phone().askForNotices()


static func notices_allowed() -> bool:
	return here() and _phone().noticesAllowed()


static func notice_in(seconds: int, title: String, words: String) -> void:
	if here():
		_phone().noticeIn(seconds, title, words)


static func notice_cancel() -> void:
	if here():
		_phone().noticeCancel()
