extends Node
## Stands in for Google Play and AdMob in tester versions, so the shop can be tried in a browser or on a computer. No money moves
## and nothing goes over the internet. It has the same calls and signals as addons/matatu_shop.
## Tests can switch its internet off, or let a payment wait.

signal goods_in(json: String)
signal owned_in(have: String, paying: String)
signal shop_said(what: String)
signal ad_over(kind: String, earned: bool)

const SECONDS := 3.0

var online := true
var slow_pay := false         # the next purchase waits for its payment
var quick := false            # ads end at once
var teen := false
var ads := false
var full := false
var have: Array = []
var paying: Array = []
var calls: Array[String] = []
var _cover: CanvasLayer


func openStore(_ids: String) -> void:
	calls.append("open")
	if have.is_empty():
		have = Shop.owned.duplicate()
	_later(func() -> void:
		if not online:
			shop_said.emit("away")
			return
		var prices := {}
		for id: String in Shop.GOODS:
			prices[id] = Shop.GOODS[id][2]
		goods_in.emit(JSON.stringify(prices))
		restore())


func buy(id: String) -> void:
	if not online:
		shop_said.emit("failed")
		return
	(paying if slow_pay else have).append(id)
	restore()


func restore() -> void:
	if online:
		owned_in.emit(",".join(have), ",".join(paying))
	else:
		shop_said.emit("away")


func startAds(is_teen: bool, _reward: String, full_ad: String) -> void:
	calls.append("ads")
	teen = is_teen
	ads = true
	full = full_ad != ""


func rewardReady() -> bool:
	return ads and online


func fullReady() -> bool:
	return ads and online and full


func showReward() -> void:
	_show("reward")


func showFull() -> void:
	_show("full")


func privacyNeeded() -> bool:
	return false


func showPrivacy() -> void:
	pass


func _later(what: Callable) -> void:
	what.call_deferred()


func _show(kind: String) -> void:
	calls.append(kind)
	if quick:
		ad_over.emit(kind, kind == "reward")
		return
	_cover = CanvasLayer.new()
	_cover.layer = 50
	add_child(_cover)
	var c := ColorRect.new()
	c.color = Color("10131a")
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(c)
	var l := CareerUi.text(c, "TEST AD\nThe real one would play here", 44, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	await get_tree().create_timer(SECONDS).timeout
	_cover.queue_free()
	ad_over.emit(kind, kind == "reward")
