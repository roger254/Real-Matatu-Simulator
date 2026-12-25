class_name Reminder
## One notice when the crews' earnings are full. Off until the player asks for it, set when the game is left, and
## taken back when the game is opened. One for each time the game is left, and none at night.

const MORNING := 8            # no notice comes before this hour
const NIGHT := 21             # or from this one on


## Seconds from now until the crews stop earning, or -1 when nothing is being earned or it is full already.
static func due(c: Career, now: int, hour_offset := 0) -> int:
	if not works(c) or c.last_seen <= 0:
		return -1
	var left := c.last_seen + Career.HOLD_LIMIT * 3600 - now
	if left <= 0:
		return -1
	# A notice that would come at night waits for the morning.
	var day := posmod(now + left + hour_offset, 86400)
	if day >= NIGHT * 3600:
		left += 86400 - day + MORNING * 3600
	elif day < MORNING * 3600:
		left += MORNING * 3600 - day
	return left


static func works(c: Career) -> bool:
	return not c.property.is_empty() or c.cars.any(func(car: Dictionary) -> bool:
		return car.uid != c.active and not c.broken(car) and not c.crew(car.uid, "driver").is_empty())


static func leave(c: Career) -> void:
	if not Help.notice or not PhoneLink.here():
		return
	var wait := due(c, int(Time.get_unix_time_from_system()), int(Time.get_time_zone_from_system().bias) * 60)
	if wait > 0:
		PhoneLink.notice_in(wait, TranslationServer.translate("Your earnings are full"), TranslationServer.translate("Collect them to put your crews back to work."))


static func back() -> void:
	PhoneLink.notice_cancel()
