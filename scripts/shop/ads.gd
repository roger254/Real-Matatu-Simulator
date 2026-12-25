class_name Ads
extends RefCounted
## The rules for ads, and the player's age, which decides what kind of ads Google may show.
## Two kinds only: an ad the player asks for and is paid for, and at most one full-screen ad between two working days.
## Never while driving, never at the start of a trip, never as a strip on the screen.

## Google's official test ads. The real ones replace them only when ROg's AdMob account exists.
## The app id is in addons/matatu_shop/export_plugin.gd.
const REWARD_AD := "ca-app-pub-3940256099942544/5224354917"
const FULL_AD := "ca-app-pub-3940256099942544/1033173712"

const MOST_A_DAY := 4         # ads that pay, on one date
const QUIET_DAYS := 3         # working days at the start of a career without full-screen ads
const APART := 600            # seconds between a full-screen ad and any ad before it
const YOUNGEST := 13          # below this: no ads and no shop
const GROWN := 18             # below this: Google's settings for teenagers, and no personal ads

static var born := 0          # the year; it stays on the phone
static var seen := 0
static var date := ""
static var last := 0          # when the last ad ended


static func _path() -> String:
	return "user://ads.cfg" if Career.test_path == "" else Career.test_path.replace(".json", "_ads.cfg")


static func load_all() -> void:
	var f := ConfigFile.new()
	f.load(_path())
	born = _whole(f, "born")
	if not possible(born):
		born = 0
	seen = _whole(f, "seen")
	last = _whole(f, "last")
	var d: Variant = f.get_value("ads", "date", "")
	date = d if d is String else ""


static func _whole(f: ConfigFile, key: String) -> int:
	var v: Variant = f.get_value("ads", key, 0)
	return v if v is int else 0


static func store() -> void:
	var f := ConfigFile.new()
	for k: Array in [["born", born], ["seen", seen], ["last", last], ["date", date]]:
		f.set_value("ads", k[0], k[1])
	f.save(_path())


static func _year() -> int:
	return Time.get_date_dict_from_system().year


static func possible(year: int) -> bool:
	return year >= 1900 and year <= _year()


## The youngest age a player born in that year can have today: the birthday may still be ahead.
static func age() -> int:
	return _year() - born - 1


static func asked() -> bool:
	return born > 0


static func allowed() -> bool:
	return asked() and age() >= YOUNGEST


static func teen() -> bool:
	return age() < GROWN


static func answer(year: int) -> bool:
	if not possible(year):
		return false
	born = year
	store()
	return true


static func left_today() -> int:
	return MOST_A_DAY if date != Time.get_date_string_from_system() else maxi(0, MOST_A_DAY - seen)


## An ad the player chose has been watched to the end.
static func count() -> void:
	var today := Time.get_date_string_from_system()
	seen = seen + 1 if date == today else 1
	date = today
	ended()


static func ended() -> void:
	last = int(Time.get_unix_time_from_system())
	store()


## May a full-screen ad come now, with this many working days behind the player?
static func may_fill(days: int) -> bool:
	var since := int(Time.get_unix_time_from_system()) - last
	return allowed() and days > QUIET_DAYS and not Shop.has(Shop.PASS) and (since >= APART or since < 0)
