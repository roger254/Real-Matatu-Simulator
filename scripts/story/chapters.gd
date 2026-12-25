class_name Chapters
extends RefCounted
## The monthly story. Each month opens a chapter with somebody new and a paint job to earn. Chapters are played in order,
## at any pace, and never close: a player who starts late simply has more to read.
## To add a chapter: add it to ALL with the month it opens, and its paint to Workshop.COLOURS with the chapter's id.

const PAY := 1000
# steps: what is said ([who, words]), an optional choice ([answer, reply]), and what to do: goal (see Story.measure), how many, in words.
const ALL := [
	{"id": "photo", "opens": 202612, "name": "The photographer", "who": "Zuri", "paint": "golden", "steps": [
		{"say": [["Otis", "There is somebody at the stage with a camera bigger than my head. I gave them your number."],
			["Zuri", "Hi! I'm Zuri. I photograph matatus before they are repainted and forgotten. Can I ride with you this week?"]],
			"choice": [["Get in, sit in front", "Front seat! You will regret this. I talk."], ["Only if you pay the fare", "Ha! Fair. I will pay the fare and buy the tea."]],
			"goal": "trips", "need": 1, "do": "Take Zuri along on a trip"},
		{"say": [["Zuri", "Every picture is a blur. It is not you. All right, it is partly you."]],
			"goal": "gentle", "need": 1, "do": "Finish a trip with comfort at 90% or more"},
		{"say": [["Zuri", "Look at this one. The old woman is laughing and nobody knows why. That is the whole city in one seat."],
			["Zuri", "I need faces now. Lots of them."]],
			"goal": "carried", "need": 45, "do": "Carry 45 people"},
		{"say": [["Zuri", "My editor wants the pictures on Friday and wants them prettier. What do I tell her?"]],
			"choice": [["Real is better than pretty", "That is what I hoped you would say. I am sending them as they are."], ["Give her one pretty one", "One. For the cover. The rest stay honest."]],
			"goal": "gentle_evening", "need": 1, "do": "Drive a gentle trip back to town in the evening light"},
		{"say": [["Zuri", "That light! Gold on the windows, gold on the road. I got it. I got all of it."],
			["Zuri", "It is on the cover. Your matatu, page one. I asked the painter to mix that exact gold for you."]]},
	]},
	{"id": "teacher", "opens": 202701, "name": "Back to school", "who": "Mwalimu Okello", "paint": "chalk", "steps": [
		{"say": [["Mama Njeri", "The old man by the kiosk is Mwalimu Okello. He taught half this stage to read, including me."],
			["Mwalimu Okello", "Good morning, driver. My school opens again after the flood, and forty pupils need a way to get there. Punctually."]],
			"choice": [["You can count on me", "I will count on you, and I will also count you. Habit."], ["Punctually is hard here", "It is hard everywhere. That is why we practise."]],
			"goal": "on_time", "need": 4, "do": "Reach 4 stages on time"},
		{"say": [["Mwalimu Okello", "Four out of four. In my class that is an A. Now the pupils, and their metal boxes."]],
			"goal": "carried", "need": 60, "do": "Carry 60 people"},
		{"say": [["Mwalimu Okello", "A small boy asked me if drivers must follow rules when nobody is looking. I told him to watch you."]],
			"goal": "clean", "need": 3, "do": "Finish 3 trips without a fine"},
		{"say": [["Mwalimu Okello", "He watched. He has written it all down, with dates."],
			["Mwalimu Okello", "The last thing is the new blackboard. It is made of slate, and it is older than both of us."]],
			"goal": "spotless", "need": 1, "do": "Bring the blackboard in one piece: a trip without a single knock"},
		{"say": [["Mwalimu Okello", "Not one crack. The first sentence we wrote on it was: The driver came on time."],
			["Mwalimu Okello", "There was slate paint left over. The pupils voted, and it is yours."]]},
	]},
	{"id": "oldroute", "opens": 202702, "name": "The old route", "who": "Mzee Kamande", "paint": "dusk", "steps": [
		{"say": [["Shiro", "You know the bent steering wheel on my wall? Its owner is here, asking who drives his route now."],
			["Mzee Kamande", "So it is you. I drove this road when it had more potholes than cars. Let me sit behind you and say nothing."]],
			"choice": [["Say something, please", "Then I say: your mirrors. Always your mirrors."], ["Sit wherever you like", "Behind you. The driver's seat remembers me and I might not get up again."]],
			"goal": "trips", "need": 2, "do": "Drive 2 trips with Mzee Kamande"},
		{"say": [["Mzee Kamande", "We used to know every passenger by name. If one was sad we drove more slowly."]],
			"goal": "gentle", "need": 3, "do": "Finish 3 trips with comfort at 90% or more"},
		{"say": [["Mzee Kamande", "In my first year I raced another driver to Allsops. I won. I also lost my wing mirror, my hat and my job."]],
			"choice": [["Did you get it back?", "The job, yes. The hat is still at Allsops."], ["Was it worth it?", "For about nine minutes."]],
			"goal": "clean", "need": 3, "do": "Finish 3 trips without a fine"},
		{"say": [["Mzee Kamande", "One more ride, back to town as the sun goes down. I started my last day that way, but I never finished it."]],
			"goal": "punctual", "need": 1, "do": "Reach every stage on time on one trip"},
		{"say": [["Mzee Kamande", "On time, at every stage. Now it is finished."],
			["Shiro", "He left you his old paint tin. The colour is called Last Light. He says it was never the car, it was the road."]]},
	]},
]

var done: Array = []
var step := 0
var got := 0
var chosen := -1             # the answer given at this step
var read := false            # this step has been opened on the phone


static func month(unix: int) -> int:
	var d := Time.get_datetime_dict_from_unix_time(unix + Weekly.NAIROBI)
	return d.year * 100 + d.month


static func by_id(id: String) -> Dictionary:
	for ch: Dictionary in ALL:
		if ch.id == id:
			return ch
	return {}


## The chapter to play, or nothing when all that are out have been finished.
func current() -> Dictionary:
	var now := month(Story.now())
	for i in ALL.size():
		# The first is always open, so a phone with a wrong date still has a story.
		if not ALL[i].id in done and (i == 0 or ALL[i].opens <= now):
			return ALL[i]
	return {}


func beat() -> Dictionary:
	return current().steps[step]


func must_choose() -> bool:
	return beat().has("choice") and chosen < 0


func waiting(c: Career) -> bool:
	return c.licensed and not current().is_empty() and not read


func choose(c: Career, i: int) -> void:
	if must_choose() and i >= 0 and i < beat().choice.size():
		chosen = i
		c._done()


func after_work(c: Career, w: Dictionary, told: Array[String]) -> void:
	# Work done before the message is read, or before the question is answered, does not count.
	if not c.licensed or current().is_empty() or not read or must_choose():
		return
	var was := got
	got = mini(got + Story.measure(beat().goal, w), beat().need)
	if got < beat().need:
		if got > was:
			told.append("%s: %d of %d" % [current().name, got, beat().need])
		return
	told.append("%s has a new message for you" % current().who)
	step += 1
	got = 0
	chosen = -1
	read = false


## The last message of a chapter gives the paint and opens the next chapter.
func at_end() -> bool:
	return not current().is_empty() and step == current().steps.size() - 1


func finish(c: Career) -> void:
	if not at_end():
		return
	done.append(current().id)
	step = 0
	got = 0
	chosen = -1
	read = false
	c.money += PAY
	c.story.boost.add(Boost.CHAPTER)
	c._done()


## Paint that no chapter gives is never locked.
func has_paint(id: String) -> bool:
	var ch: Dictionary = {}
	for x: Dictionary in ALL:
		if x.paint == id:
			ch = x
	return ch.is_empty() or ch.id in done


func save() -> Dictionary:
	return {"done": done, "step": step, "got": got, "chosen": chosen, "read": read}


func restore(data: Variant) -> void:
	done.clear()
	var list: Variant = data.get("done") if data is Dictionary else null
	if list is Array:
		for id: Variant in list:
			if id is String and not by_id(id).is_empty() and not id in done:
				done.append(id)
	step = 0
	got = 0
	chosen = -1
	read = false
	if current().is_empty():
		return
	step = Story.number(data, "step", 0, 0, current().steps.size() - 1)
	got = Story.number(data, "got", 0, 0, beat().get("need", 1) - 1)
	chosen = Story.number(data, "chosen", -1, -1, beat().choice.size() - 1) if beat().has("choice") else -1
	read = Story.flag(data, "read")
