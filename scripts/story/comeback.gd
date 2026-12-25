class_name Comeback
extends RefCounted
## After a few days away Otis says what happened and has one easy, well-paid job ready. Nothing is lost by being away.

const DAYS := 3
const GOSSIP := [
	"Kevo tried to grow a beard. Do not mention it.",
	"Shiro fixed the stage kettle, so there is tea again.",
	"Somebody painted the wall at the stage and spelt it wrong.",
	"Mama Njeri now sells eggs in trays of thirty. You know who has to carry them.",
	"A goat rode to Roysambu yesterday. It paid more politely than most.",
]
const JOBS := ["a choir going to sing at a wedding", "a class of quiet accountants", "Mama Njeri's cousins from upcountry", "a football team that won and will clap at anything"]

var seen := 0                # when the game was last saved
var away := 0                # full days, for the visit that is on now
var job := 0                 # what the waiting job pays, 0 for none
var pick := 0


static func pay(level: int) -> int:
	return mini(500 + 100 * level, 2000)


## Called once when the game opens. earned is what the crews made meanwhile, which can be a loss.
func arrive(c: Career, earned: int) -> void:
	var now := Story.now()
	away = (now - seen) / Weekly.DAY if seen > 0 else 0
	if away >= DAYS and Story.work_done(c) > 0:
		job = pay(c.standing.level())
		pick = now / Weekly.DAY
		if earned < 0:
			c.waiting_money -= earned
		c._done()


func message(c: Career) -> String:
	var text := "Look who is back! %s " % ("I kept your seat warm." if away == 0 else "%d days, and your seat is still warm." % away)
	if c.waiting_money > 0 and not c.staff.is_empty():
		text += "Your crews kept working. The money is here. "
	return text + GOSSIP[pick % GOSSIP.size()]


func offer() -> String:
	return "I also kept a job for you: %s. They pay well, and any trip or shift will do." % JOBS[pick % JOBS.size()]


## The first work after coming back earns the extra pay.
func after_work(w: Dictionary) -> int:
	if job == 0 or (w.kind == "trip" and w.carried == 0):
		return 0
	var n := job
	job = 0
	return n


func save() -> Dictionary:
	seen = maxi(seen, Story.now())
	return {"seen": seen, "job": job, "pick": pick}


func restore(data: Variant) -> void:
	seen = mini(Story.number(data, "seen", 0, 0, 1 << 40), Story.now())
	job = Story.number(data, "job", 0, 0, 2000)
	pick = Story.number(data, "pick", 0)
