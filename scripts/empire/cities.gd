class_name Cities
extends RefCounted
## Starting again: the empire stays behind in good hands and the player begins in another city with one skill mastered.

signal moved

const FLEET := 5             # matatus before the player may leave
const ROADS := 2             # and roads won
const POCKET := 5000
const SENDS := 200           # what every city left behind sends after each round of work
const ESTATE := 400          # and as much more for each large thing owned there

var behind: Array = []       # cities already built up
var estates := {}            # city -> large things left there


static func why_not(c: Career) -> String:
	var fleet := c.cars.filter(c.can_work).size()
	var needs: Array[String] = []
	if fleet < FLEET:
		needs.append("run %d matatus (you have %d)" % [FLEET, fleet])
	if c.empire.turf.won.size() < ROADS:
		needs.append("win %d roads (you have %d)" % [ROADS, c.empire.turf.won.size()])
	return "" if needs.is_empty() else "First " + " and ".join(needs) + "."


func sends() -> int:
	var sum := behind.size() * SENDS
	for id: String in behind:
		sum += estates.get(id, 0) * ESTATE
	return sum


## Writes a new career in the other city over this one, and reads it back.
func move(c: Career, to: String, skill: String) -> bool:
	if why_not(c) != "" or to == c.city or not Route.CITIES.has(to) or not DriverSkills.ALL.has(skill):
		return false
	TripSave.drop(c)
	if not c.city in behind:
		behind.append(c.city)
	behind.erase(to)
	estates[c.city] = Estate.owned(c)
	estates.erase(to)
	var skills := c.empire.skills.kept.duplicate()
	if not skill in skills:
		skills.append(skill)
	var cities := behind.duplicate()
	c._in_city(to)
	var fresh := Career.new(c.path)
	fresh.licensed = true
	fresh.stage = "driver"
	fresh.opened = true
	fresh.money = POCKET
	fresh.station = c.station
	fresh.last_seen = c.last_seen
	fresh.story.restore(JSON.parse_string(JSON.stringify(c.story.save())))
	fresh.empire.skills.kept = skills
	fresh.empire.cities.behind = cities
	fresh.empire.cities.estates = estates.duplicate()
	fresh.news.append("Karibu %s! A friend of Otis has a matatu that needs a driver. This time you know how it is done." % Route.CITIES[to][0])
	fresh.new_hopefuls()
	fresh.store()
	c.load_save()
	moved.emit()
	return true


func save() -> Dictionary:
	return {"behind": behind, "estates": estates}


func restore(data: Variant) -> void:
	behind = Route.CITIES.keys().filter(func(id: String) -> bool: return data is Dictionary and data.get("behind") is Array and id in data.behind)
	estates.clear()
	if data is Dictionary and data.get("estates") is Dictionary:
		for id: String in behind:
			estates[id] = Story.number(data.estates, id, 0, 0, Estate.LARGE)
