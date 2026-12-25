class_name ShopUi
extends CanvasLayer
## The shop page, the question about age, and the ads a player may choose.
## The other end is Google's, in addons/matatu_shop. Without it, as in a public build made without Gradle, there is no shop and no
## ad anywhere in the game. Testers get a pretend one from scripts/tester, where no money moves.

const LINK := "MatatuShop"
const PRETEND := "res://scripts/tester/pretend_store.gd"

static var try_out := false   # tests that want the pretend shop say so

var main: Node
var store: Object             # Google's shop and ads, the pretend one, or null
var goods := {}               # product id -> price, as Google Play writes it
var state := "wait"           # "wait", "open", or "away" when Google Play can't be reached
var _open: Button
var _root: Control
var _list: VBoxContainer
var _page := ""               # "shop", "age"
var _year := 0                # typed, not yet confirmed
var _note := ""
var _good := true
var _then := Callable()       # what an ad gives when it has been watched


func setup(m: Node) -> void:
	main = m
	layer = 5
	if Engine.has_singleton(LINK):
		store = Engine.get_singleton(LINK)
	elif ResourceLoader.exists(PRETEND) and (Career.test_path == "" or try_out) and not "--autodrive" in OS.get_cmdline_user_args():
		store = load(PRETEND).new()
		add_child(store)
		Shop.pretend = true
	Shop.load_all()
	Ads.load_all()
	_open = CareerUi.button(self, "Shop", func() -> void: open(), false, 24)
	_open.anchor_left = 1.0
	_open.anchor_right = 1.0
	_open.offset_left = -204.0
	_open.offset_right = -24.0
	# Under "Your music", and lower still when the tester menu has its button there.
	_open.offset_top = 316.0 if ResourceLoader.exists(main.TESTER) else 242.0
	_open.offset_bottom = _open.offset_top + 64.0
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 0.7)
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
	_list.custom_minimum_size.x = 860.0
	_list.add_theme_constant_override("separation", 10)
	pc.add_child(_list)
	_root.visible = false
	if store == null:
		return
	store.connect("goods_in", _goods_in)
	store.connect("owned_in", _owned_in)
	store.connect("shop_said", _shop_said)
	store.connect("ad_over", _ad_over)
	_begin()


## Nothing is sent anywhere before the age is known, and nothing at all for a child.
func _begin() -> void:
	if not Ads.allowed():
		return
	store.openStore(",".join(Shop.GOODS.keys()))
	store.startAds(Ads.teen(), Ads.REWARD_AD, "" if Shop.has(Shop.PASS) else Ads.FULL_AD)


## Is there a shop for this player?
func on() -> bool:
	return store != null and Ads.allowed()


func _process(_dt: float) -> void:
	var menu: bool = main.career_ui.visible and not main.area.is_open() and not main.help_ui.is_open() and not main.music_ui.is_open()
	_open.visible = on() and menu and not is_open()
	if store != null and menu and not is_open() and not Ads.asked():
		_ask()


func is_open() -> bool:
	return _root.visible


func open(note := "") -> void:
	if not on():
		return
	_note = note
	_good = true
	_page = "shop"
	_root.visible = true
	_draw_page()
	if state != "open":
		store.openStore(",".join(Shop.GOODS.keys()))


## The question about age has to be answered, so it can't be closed.
func close() -> void:
	if _page == "age":
		return
	_root.visible = false
	if main.garage.visible:
		main.garage._draw_page()


func _draw_page() -> void:
	for n in _list.get_children():
		_list.remove_child(n)
		n.queue_free()
	if _page == "age":
		_age_page()
	else:
		_shop_page()
	Help.grow(_list)


# ---- The age. It asks without saying what the answer changes, and suggests no year.

func _ask() -> void:
	_page = "age"
	_year = 0
	_note = ""
	_root.visible = true
	_draw_page()


func _age_page() -> void:
	if _year > 0:
		CareerUi.text(_list, "You were born in %d. Is that right?" % _year, 34, Color.WHITE)
		var r := _feet()
		_wide(r, "No, change it", _ask, false)
		_wide(r, "Yes", func() -> void:
			Ads.answer(_year)
			_page = ""
			close()
			_begin(), true)
		return
	CareerUi.text(_list, "Which year were you born?", 34, Color.WHITE)
	CareerUi.text(_list, "The year stays on this phone.", 21, CareerUi.SOFT)
	var line := LineEdit.new()
	line.placeholder_text = "Year"
	line.max_length = 4
	line.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	line.custom_minimum_size = Vector2(0, 70)
	line.add_theme_font_size_override("font_size", 34)
	_list.add_child(line)
	if _note != "":
		CareerUi.text(_list, _note, 21, CareerUi.BAD)
	line.text_submitted.connect(typed)
	_wide(_feet(), "Next", func() -> void: typed(line.text), true)


func typed(words: String) -> void:
	var y := words.strip_edges()
	if y.is_valid_int() and Ads.possible(int(y)):
		_year = int(y)
		_note = ""
	else:
		_note = "Write the year with four numbers."
	_draw_page()


# ---- The shop

func _shop_page() -> void:
	CareerUi.text(_list, "Shop", 34, Color.WHITE)
	CareerUi.text(_list, "Extras for how your cars look and sound. Every road, job and level is yours without them." + (" TEST SHOP: no money is taken." if Shop.pretend else ""), 20, CareerUi.SOFT, true)
	if _note != "":
		CareerUi.text(_list, _note, 21, CareerUi.GOOD if _good else CareerUi.BAD, true)
	if state == "away":
		CareerUi.text(_list, "Google Play can't be reached now, so nothing can be bought. What you own keeps working.", 21, CareerUi.BAD, true)
	# On a small screen, or with bigger text, the list moves and the buttons below stay in sight.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y - 305.0, 200.0, 440.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	_list.add_child(scroll)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", 10)
	scroll.add_child(all)
	for id: String in Shop.GOODS:
		_good_card(all, id)
	var r := _feet()
	_wide(r, "Restore purchases", restore, false)
	if store.privacyNeeded():
		_wide(r, "Ad choices", func() -> void: store.showPrivacy(), false)
	_wide(r, "Done", close, true)


func _good_card(all: Control, id: String) -> void:
	var g: Array = Shop.GOODS[id]
	var p := PanelContainer.new()
	var st := CareerUi.box(Color(1, 1, 1, 0.06), 8)
	st.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	all.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	CareerUi.text(v, g[0], 25, CareerUi.YELLOW)
	CareerUi.text(v, g[1], 19, CareerUi.SOFT, true)
	var earned: bool = id == Shop.LEGEND and main.career.trips >= Shop.LEGEND_TRIPS
	if id == Shop.LEGEND and not earned and not Shop.has(id):
		CareerUi.text(v, "Or drive %d trips and get it for nothing. You have %d." % [Shop.LEGEND_TRIPS, main.career.trips], 19, Color.WHITE, true)
	var words: String = "Earned" if earned and not Shop.has(id) else "Yours" if Shop.has(id) else "Payment on its way" if id in Shop.waiting else goods.get(id, "Not now")
	var b := CareerUi.button(h, words, func() -> void: buy(id), true)
	b.custom_minimum_size = Vector2(190, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = earned or Shop.has(id) or id in Shop.waiting or not goods.has(id) or state != "open"


func _feet() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_list.add_child(h)
	return h


func _wide(h: HBoxContainer, words: String, action: Callable, first: bool) -> void:
	CareerUi.button(h, words, action, first, 25).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func buy(id: String) -> void:
	if on() and state == "open" and not Shop.has(id):
		store.buy(id)


func restore() -> void:
	_say("Asking Google Play what you own...", true)
	store.restore()


func _say(words: String, good: bool) -> void:
	_note = words
	_good = good
	if _root.visible and _page == "shop":
		_draw_page()


func _goods_in(json: String) -> void:
	var d: Variant = JSON.parse_string(json)
	if not d is Dictionary:
		return
	state = "open"
	goods.clear()
	for id: String in Shop.GOODS:
		if d.get(id) is String:
			goods[id] = d[id]
	_say(_note, _good)


## Comes at the start of the game, after a purchase, and when the player restores.
func _owned_in(have: String, paying: String) -> void:
	var asked := _note.begins_with("Asking")
	var fresh := Shop.take(have.split(",", false), paying.split(",", false))
	if not fresh.is_empty():
		main.sfx.play("win")
		_say("Asante! %s: ready to use%s." % [", ".join(fresh.map(func(id: String) -> String: return Shop.GOODS[id][0])), ", in the workshop" if fresh.size() > 1 or fresh[0] != Shop.PASS else ""], true)
	elif asked:
		_say("Everything you bought is here." if not Shop.owned.is_empty() else "Google Play knows of no purchases on this account.", true)
	elif not Shop.waiting.is_empty():
		_say("Google Play is waiting for your payment. The shop opens it by itself when it arrives.", true)
	else:
		_say(_note, _good)
	if main.career_ui.visible:
		main.career_ui._draw_page()


func _shop_said(what: String) -> void:
	match what:
		"away":
			if state != "open" or _note.begins_with("Asking"):
				state = "away"
			_say("", true)
		"cancelled":
			_say("Nothing was bought.", true)
		_:
			_say("That did not work, and nothing was bought. Try again later.", false)


# ---- Ads

func reward_ready() -> bool:
	return on() and Ads.left_today() > 0 and store.rewardReady()


## On the bill after a trip or a shift: earn the pay once more, or get the fines back, whichever is worth more.
func offer(net: int, fines := 0) -> void:
	var sum := maxi(net, fines)
	if sum <= 0 or not reward_ready():
		return
	var b: Button = main.hud.panel_offer(("Watch an ad and double your pay: + %s" if net >= fines else "Watch an ad and get your fines back: + %s") % CareerUi.ksh(sum))
	b.pressed.connect(func() -> void:
		if b.disabled:
			return
		b.disabled = true
		watch(func() -> void:
			main.career.gift(sum)
			main.sfx.play("coin")
			if is_instance_valid(b):
				b.text = "Asante! %s added to your savings" % CareerUi.ksh(sum)))


func watch(then: Callable) -> void:
	if reward_ready():
		_then = then
		store.showReward()


## Between two working days. Nothing waits for it: the menu is already there underneath.
func day_break(days: int) -> void:
	if on() and Ads.may_fill(days) and store.fullReady():
		store.showFull()


func _ad_over(kind: String, earned: bool) -> void:
	if kind == "reward" and earned:
		Ads.count()
		if _then.is_valid():
			_then.call()
	else:
		Ads.ended()
	_then = Callable()
