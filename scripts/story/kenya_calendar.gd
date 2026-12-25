class_name KenyaCalendar
## What day it is in Kenya, and what that does to the road. Dates follow the phone's clock, in Nairobi time.
## Idd follows the moon, so its dates are listed year by year. Add new years to IDD.

# id -> [name, what people do, fares in percent on top, more people at each stage, decorations: "", "flags" or "lights"]
const DAYS := {
	"home": ["December travel", "Half of Nairobi is going upcountry with bags, blankets and a new radio.", 15, 3, "lights"],
	"christmas": ["Christmas", "Everyone is visiting someone. Heri ya Krismasi!", 20, 2, "lights"],
	"new_year": ["New Year", "Last year's stories, this year's plans. Heri ya Mwaka Mpya!", 15, 2, "lights"],
	"school": ["Back to school", "Metal boxes, new shoes and long faces at every stage.", 10, 3, ""],
	"easter": ["Easter weekend", "Church in the morning, family in the afternoon.", 15, 2, ""],
	"idd": ["Idd", "Visits, new clothes and plates of food. Idd Mubarak!", 15, 2, "lights"],
	"labour": ["Labour Day", "The workers rest. You don't, but they tip.", 10, 1, "flags"],
	"madaraka": ["Madaraka Day", "Flags on every street, and parades to get to.", 15, 2, "flags"],
	"mazingira": ["Mazingira Day", "People are out planting trees. Expect seedlings on laps.", 10, 1, "flags"],
	"mashujaa": ["Mashujaa Day", "A day for heroes. A driver who is on time counts.", 15, 2, "flags"],
	"jamhuri": ["Jamhuri Day", "Happy birthday, Kenya. The whole city wants to be somewhere.", 15, 2, "flags"],
	"payday": ["End-month", "Salaries are in. People smile, shop and take a matatu home.", 10, 2, ""],
}
const IDD := {2027: [[3, 9], [5, 16]]}


## The id of today's event, or "" on an ordinary day.
static func today(unix: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(unix + Weekly.NAIROBI)
	return on(d.year, d.month, d.day)


static func on(year: int, month: int, day: int) -> String:
	var md := month * 100 + day
	for i: Array in IDD.get(year, []):
		if md == i[0] * 100 + i[1]:
			return "idd"
	var good_friday := easter(year) - 2 * Weekly.DAY
	var here := int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 0, "minute": 0, "second": 0}))
	if here >= good_friday and here <= good_friday + 3 * Weekly.DAY:
		return "easter"
	match md:
		501: return "labour"
		601: return "madaraka"
		1010: return "mazingira"
		1020: return "mashujaa"
		1212: return "jamhuri"
	if md >= 1215 and md <= 1223:
		return "home"
	if md >= 1224 and md <= 1226:
		return "christmas"
	if md >= 1227 or md == 101:
		return "new_year"
	# Terms open in the first days of January and May and at the end of August.
	if (md >= 102 and md <= 108) or (md >= 502 and md <= 506) or (md >= 827 and md <= 902):
		return "school"
	return "payday" if day >= 28 or day <= 2 else ""


## Easter Sunday as unix time, by the anonymous Gregorian method.
static func easter(year: int) -> int:
	var a := year % 19
	var b := year / 100
	var c := year % 100
	var h := (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
	var l := (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
	var m := (a + 11 * h + 22 * l) / 451
	var n := h + l - 7 * m + 114
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": n / 31, "day": n % 31 + 1, "hour": 0, "minute": 0, "second": 0}))
