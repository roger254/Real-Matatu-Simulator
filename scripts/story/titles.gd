class_name Titles
extends RefCounted
## Titles earned for what the player has done. One can be worn; it shows by the player's level and on the radio.

# id -> [title, or the forms to choose from; how to earn it; how many]
const ALL := {
	"road": [["King of Thika Road", "Queen of Thika Road", "Legend of Thika Road"], "Drive 50 trips on Thika Road", 50],
	"langata": ["Lion of Langata Road", "Drive 20 trips to and from Rongai", 20],
	"highland": ["Highlander", "Drive 20 trips to and from Limuru", 20],
	"dust": ["Dust Eater", "Drive 20 trips to and from Magadi", 20],
	"change": ["Never Short of Change", "Work 20 shifts as a conductor", 20],
	"gentle": ["Smooth Operator", "Finish 25 trips with comfort at 90% or more", 25],
	"clean": ["Clean Sheet", "Drive 10 trips in a row without a fine", 10],
	"people": ["The People's Driver", "Reach a reputation of 85", 85],
	"fleet": ["Fleet Commander", "Own five matatus", 5],
	"hidden": ["Treasure Hunter", "Find every hidden car", 0],
	"landlord": ["Landlord", "Own every kind of property", 0],
	"family": ["Mum's Pride", "Finish every plan for home", 0],
	"chama": ["Chama Treasurer", "Finish five chama circles without missing", 5],
	"story": ["Storyteller", "Finish three story chapters", 3],
	"stars": ["Weekly Star", "Win 15 stars in weekly challenges", 15],
}

var earned: Array = []
var worn := ""
var form := 0                # which form of a title with several
var gentle := 0
var clean_run := 0
var best_run := 0


static func forms(id: String) -> Array:
	return ALL[id][0] if ALL[id][0] is Array else [ALL[id][0]]


func label(id: String) -> String:
	var f := forms(id)
	return f[form % f.size()]


## The title being worn, or "".
func shown() -> String:
	return label(worn) if worn != "" else ""


static func need(id: String) -> int:
	match id:
		"hidden": return CarData.hidden_ids().size()
		"landlord": return Career.PROPERTY.size()
		"family": return Family.PLANS.size()
	return ALL[id][2]


func progress(c: Career, id: String) -> int:
	var n := 0
	match id:
		"road":
			n = c.trips - c.rongai_trips if c.city == "nairobi" else 0
			for r: String in c.far_trips:
				n -= int(c.far_trips[r])
		"langata": n = c.rongai_trips
		"highland": n = c.far_trips.get("limuru", 0)
		"dust": n = c.far_trips.get("magadi", 0)
		"change": n = c.shifts
		"gentle": n = gentle
		"clean": n = best_run
		"people": n = c.standing.rep
		"fleet": n = c.cars.filter(func(x: Dictionary) -> bool: return c.is_psv(x)).size()
		"hidden": n = c.found.size()
		"landlord": n = c.property.size()
		"family": n = c.story.family.step
		"chama": n = c.story.chama.circles
		"story": n = c.story.chapters.done.size()
		"stars": n = c.story.weekly.total
	return clampi(n, 0, need(id))


func after_work(w: Dictionary) -> void:
	if w.kind != "trip" or w.carried == 0:
		return
	gentle += int(w.comfort >= 90.0)
	clean_run = clean_run + 1 if w.clean else 0
	best_run = maxi(best_run, clean_run)


## Gives out what has been earned since last time. The first title is worn at once.
func check(c: Career) -> Array[String]:
	var new: Array[String] = []
	for id: String in ALL:
		if not id in earned and progress(c, id) >= need(id):
			earned.append(id)
			if worn == "":
				worn = id
			new.append("New title: %s" % label(id))
	return new


func wear(c: Career, id: String, which := 0) -> void:
	if id == "" or id in earned:
		worn = id
		form = which
		c._done()


func save() -> Dictionary:
	return {"earned": earned, "worn": worn, "form": form, "gentle": gentle, "clean_run": clean_run, "best_run": best_run}


func restore(data: Variant) -> void:
	earned.clear()
	var list: Variant = data.get("earned") if data is Dictionary else null
	if list is Array:
		for id: Variant in list:
			if ALL.has(id) and not id in earned:
				earned.append(id)
	worn = data.worn if data is Dictionary and data.get("worn") in earned else ""
	form = Story.number(data, "form", 0, 0, 2)
	gentle = Story.number(data, "gentle", 0)
	clean_run = Story.number(data, "clean_run", 0)
	best_run = Story.number(data, "best_run", 0)
