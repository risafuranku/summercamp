extends "res://scripts/pda/apps/pda_app.gd"

## Clock and weather (Richard 24. 11.): the time big, the day, how far the day has got (the
## night's hours dark, a mark where it is now), the weather now and how long it holds, what comes
## after it when the sky already says (a storm building), and how long until the office's
## Builder shuts for the night at 20:00 (its licence: 06:30-20:00).

const GLYPHS := preload("res://scripts/pda/glyphs.gd")
const LOCK_MIN := 20 * 60
const OPEN_MIN := 6 * 60 + 30
const DAWN_MIN := 6 * 60
const BIG: FontFile = preload("res://assets/fonts/jersey10.fnt")
const BIG_SIZE := 20


func draw(r: Rect2) -> void:
	var now: int = os.minute_of_day()
	# The room to spare between the time, the strip, the weather and the Builder.
	var gap := floorf(maxf(0.0, r.size.y - 112.0) / 4.0)
	r.position.y += gap
	var x := r.position.x
	var t := "%02d:%02d" % [now / 60, now % 60]
	var tw := BIG.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG_SIZE).x
	os.draw_string(BIG, Vector2(x + floorf((r.size.x - tw) * 0.5), r.position.y + 25), t, HORIZONTAL_ALIGNMENT_LEFT, -1, BIG_SIZE, os.ink())
	os.text_c(Rect2(x, r.position.y + 30, r.size.x, 9), os.clip(Season.date_long(os.day()), r.size.x - 6), os.dim())
	# The day as a strip: night, day, night.
	var strip := Rect2(x + 5, r.position.y + 45 + gap, r.size.x - 10, 7)
	os.frame(strip)
	var inner := strip.size.x - 2
	var from := roundf(inner * float(LOCK_MIN) / 1440.0)
	os.fill(Rect2(strip.position + Vector2.ONE, Vector2(roundf(inner * float(DAWN_MIN) / 1440.0), 5)))
	os.fill(Rect2(strip.position + Vector2(1 + from, 1), Vector2(inner - from, 5)))
	var at := strip.position.x + 1 + roundf((inner - 1) * float(now) / 1440.0)
	os.fill(Rect2(at - 1, strip.position.y - 2, 3, 11), os.glass())
	os.fill(Rect2(at, strip.position.y - 2, 1, 11))
	var y := strip.end.y + 7 + gap
	var ws = os.main.get("weather_system") if os.main != null else null
	if ws != null:
		# ("Clear" alone is the Czech "Vymazat" elsewhere: the sky's own word.)
		var wn := str(ws.get_weather_name())
		var known := maxi(0, WORDS.find("Clear skies" if wn == "Clear" else wn))
		y = _line(r, y, str(GLYPHS.WEATHER[known]), os.tr("Clear skies" if wn == "Clear" else wn), _span(int(ws.get_minutes_left())))
		var up := int(ws.get("upcoming")) if ws.get("upcoming") != null else -1
		if up >= 0:
			up = clampi(up, 0, 6)
			y = _line(r, y, str(GLYPHS.WEATHER[up]), os.tr("Then:") + " " + os.tr(WORDS[up]), "")
	os.hline(x + 5, r.end.x - 5, y, os.mid())
	y += 3 + floorf(gap * 0.5)
	var open := now >= OPEN_MIN and now < LOCK_MIN
	_line(r, y, "camp", "Builder 98", os.tr("Shuts in %s" if open else "Opens in %s") % _span(LOCK_MIN - now if open else (OPEN_MIN - now + 1440) % 1440), true)


const WORDS := ["Clear skies", "Windy", "Fog", "Drizzle", "Rain", "Storm", "Anomaly"]


## A mark, its word, what holds for it at the right (or `under` it).
func _line(r: Rect2, y: float, mark: String, word: String, value: String, under := false) -> float:
	os.glyph(mark, Vector2(r.position.x + 5, y + 1))
	var room := r.size.x - 26
	if not under:
		room -= os.text_w(value) + 4
		os.text_r(r.end.x - 5, y + 3, value, os.dim())
	os.text(r.position.x + 20, y + (0 if under else 3), os.clip(word, room))
	if under:
		os.text(r.position.x + 20, y + 9, os.clip(value, room), os.dim())
	return y + (20.0 if under else 15.0)


## "2 h 05" / "35 min".
func _span(minutes: int) -> String:
	minutes = maxi(0, minutes)
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %02d" % [minutes / 60, minutes % 60]
