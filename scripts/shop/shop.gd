class_name Shop
extends RefCounted
## What is for sale for real money, and what the player has bought. Looks and sounds only: nothing here earns more,
## drives better or opens a road, and there is no game money and no luck for sale.
## Purchases belong to the player's Google account and not to a career, so they are kept in a file of their own.

const PASS := "owners_pass"
const PACK := "paint_sound_pack"
const LEGEND := "legend_edition"

## Product id in Play Console -> [name, about, price in the pretend shop]. An id can never be changed once it is made there.
## The real price always comes from Google Play, in the player's own money.
const GOODS := {
	PASS: ["Owner's Pass", "No more full-screen ads between working days. The Owner's Crown design for every car, and one extra parking place. Ads you choose to watch stay, because they give you something.", "KSh 350"],
	PACK: ["Paint and sound pack", "Three designs: Leso, Kitenge and Loud speakers. Three horns, two light colours and two sets of seat covers. For every car you own, now and later.", "KSh 150"],
	LEGEND: ["Legend edition", "Turns your 14-seater or minibus into a chrome classic from the seventies. It drives just as before.", "KSh 250"],
}
const LEGEND_TRIPS := 100     # or drive this many trips and get it for nothing
const EXTRA_PLACES := 1

static var owned: Array[String] = []
static var waiting: Array[String] = []      # chosen, but the payment has not arrived yet
static var pretend := false                 # the tester's shop, where no money moves


static func _path() -> String:
	return ("user://shop_pretend.cfg" if pretend else "user://shop.cfg") if Career.test_path == "" else Career.test_path.replace(".json", "_shop.cfg")


static func load_all() -> void:
	var f := ConfigFile.new()
	f.load(_path())
	owned = _known(f.get_value("shop", "owned", []))
	waiting = []


static func _known(ids: Variant) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in (ids if ids is Array or ids is PackedStringArray else []):
		if id is String and GOODS.has(id) and not id in out:
			out.append(id)
	return out


static func has(id: String) -> bool:
	return id in owned


## What Google Play says the player owns. This is the truth, so what was refunded goes away too.
## Without internet nobody calls this, and what was known last time stays. Returns what is new.
static func take(have: PackedStringArray, paying: PackedStringArray) -> Array[String]:
	var before := owned
	owned = _known(have)
	waiting = _known(paying)
	var f := ConfigFile.new()
	f.set_value("shop", "owned", owned)
	f.save(_path())
	return owned.filter(func(id: String) -> bool: return not id in before)
