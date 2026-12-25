class_name MusicUi
extends CanvasLayer
## The page for the player's own songs. Its button stands on the menu under the help options.

var main: Node
var _open: Button
var _root: Control
var _list: VBoxContainer
var _note := ""
var _good := true
var busy := false


func setup(m: Node) -> void:
	main = m
	layer = 4
	_open = CareerUi.button(self, "Your music", func() -> void: open(), false, 24)
	_open.anchor_left = 1.0
	_open.anchor_right = 1.0
	_open.offset_left = -204.0
	_open.offset_right = -24.0
	# The tester menu has its button in this place when it is there.
	_open.offset_top = 242.0 if ResourceLoader.exists(main.TESTER) else 168.0
	_open.offset_bottom = _open.offset_top + 64.0
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.55)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dark)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(middle)
	var pc := PanelContainer.new()
	var st := CareerUi.box(Color(CareerUi.INK, 0.97), 10)
	st.set_content_margin_all(24)
	pc.add_theme_stylebox_override("panel", st)
	middle.add_child(pc)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 760.0
	_list.add_theme_constant_override("separation", 10)
	pc.add_child(_list)
	_root.visible = false


func _process(_dt: float) -> void:
	_open.visible = OwnFiles.can_pick() and not is_open() and not main.area.is_open() and not main.help_ui.is_open() and not main.menu.is_open() and main.career_ui.visible


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_note = ""
	_root.visible = true
	_draw_page()


func close() -> void:
	if busy:
		return
	_root.visible = false
	main.radio.songs_changed()


func _draw_page() -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	var songs := OwnMusic.songs()
	CareerUi.text(_list, "Your music", 34, Color.WHITE)
	CareerUi.text(_list, "Songs from your phone play as one more station: tap the note button while you drive. They stay on this phone. Passengers don't tip extra for them.", 20, CareerUi.SOFT, true)
	if _note != "":
		CareerUi.text(_list, _note, 21, CareerUi.GOOD if _good else CareerUi.BAD, true)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = clampf(songs.size() * 64.0, 60.0, 300.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.add_child(scroll)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(all)
	if songs.is_empty():
		CareerUi.text(all, "No songs yet. MP3, OGG and WAV work.", 21, CareerUi.SOFT)
	for s: Dictionary in songs:
		var h := HBoxContainer.new()
		all.add_child(h)
		var l := CareerUi.text(h, s.name, 22, Color.WHITE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		CareerUi.button(h, "Take out", func() -> void:
			OwnMusic.remove(s.file)
			_say("%s is out." % s.name, true), false, 20).disabled = busy
	var feet := HBoxContainer.new()
	feet.add_theme_constant_override("separation", 10)
	_list.add_child(feet)
	for b: Button in [CareerUi.button(feet, "Add songs", func() -> void: OwnFiles.pick(OwnFiles.SONGS, true, take), songs.is_empty(), 26), CareerUi.button(feet, "Done", close, not songs.is_empty(), 26)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = busy


func _say(words: String, good: bool) -> void:
	_note = words
	_good = good
	_draw_page()


## One song each frame, so the page can show how far it is.
func take(addresses: PackedStringArray) -> void:
	if busy:
		return
	busy = true
	var added := 0
	var trouble := ""
	for i in addresses.size():
		_say("Copying %d of %d..." % [i + 1, addresses.size()], true)
		await get_tree().process_frame
		await get_tree().process_frame
		var wrong := OwnMusic.add(addresses[i])
		if wrong == "":
			added += 1
		else:
			trouble = wrong
	busy = false
	var words := "" if added == 0 else "1 song added." if added == 1 else "%d songs added." % added
	_say((words + " " + trouble).strip_edges(), trouble == "")
