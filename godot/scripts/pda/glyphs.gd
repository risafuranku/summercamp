extends RefCounted

## The little 1-bit marks of the PDA's lists and bar (22. 12.; tools/artgen/pda_art.py GLYPHS
## makes the sheet, in this order): a job is known by its mark before its words are read.

const SHEET := "res://assets/textury/pda/glyphs.png"
const SIZE := 11
const ORDER := [
	"map", "tasks", "inbox", "clock", "snake", "guest", "bill", "clean", "bed", "toilet", "shower",
	"lamp", "wood", "crate", "pub", "rest", "vecerka", "stand", "wages", "someone", "van", "sewer",
	"frozen", "litter", "raccoons", "lost_kid", "noise", "tree", "fix", "flag", "sun", "wind", "fog",
	"drizzle", "rain", "storm", "anomaly", "camp", "bus", "town",
]
## Kinds of the live board and groups of the messages that share another's mark.
const SAME := {
	"mail": "inbox", "note": "crate", "parcel": "crate", "delivery": "van", "breaker": "bill",
	"corn": "stand", "repair": "fix", "arrivals": "guest", "vera": "flag", "night_jobs": "fix",
	"day_events": "flag", "room": "clean", "guests": "guest", "mended": "fix", "job": "bill",
	"found": "stand", "came_alone": "stand",
}
## The weather's, by its state (weather_system.gd).
const WEATHER := ["sun", "wind", "fog", "drizzle", "rain", "storm", "anomaly"]
## The same kinds in colour, off the camp's own pictures: the corner of the view (pda.gd).
const PICTURES := {
	"guest": "arrive_bell", "van": "post_van", "crate": "post_parcel", "fix": "trouble_breaker",
	"flag": "trouble_mail", "inbox": "trouble_mail", "bill": "trouble_bill",
}


static func name_of(kind: String) -> String:
	var known := str(SAME.get(kind, kind))
	return known if ORDER.has(known) else "inbox"


static func index(kind: String) -> int:
	return ORDER.find(name_of(kind))


static func picture(kind: String) -> Texture2D:
	var known := name_of(kind)
	var path := "res://assets/textury/ui/%s.png" % str(PICTURES.get(known, "trouble_" + known))
	return load(path) if ResourceLoader.exists(path) else null
