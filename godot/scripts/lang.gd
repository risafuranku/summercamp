extends Translation

## The game's languages: English (the code's own) and Czech (locale/cs.po, made and merged
## by tools/i18n/extract.py; the English text is the msgid). The language is the warden's
## (scripts/profiles.gd "lang", chosen by the flags on the WARDEN page): apply() sets it.
##
## The catalogue is read here, not imported: the .po is kept as a plain file
## (cs.po.import: "keep"), and this Translation answers every lookup the engine makes
## (Controls and Label3D translate their own text; drawn text goes through tr()) and
## more than a plain one would:
##   - the exact msgid;
##   - an UPPER-CASE copy of a msgid (the menus upper-case their rows), answered upper-case;
##   - a formatted msgid ("%d CAMPS" answers "3 CAMPS"): the values are carried over in
##     order, or by {0} {1}... in the translation where Czech wants them in another order;
##     a %s value is itself looked up; {jeden|dva|pět} picks the form for the number
##     before it (1, 2-4, else); {g:zemřel|zemřela} the warden's grammatical gender
##     (Czech past tense talks to you as a man or a woman, by the head the warden wears:
##     set_figure());
##   - a line wrapped in what is not a word ("<  Windbreaker  >", "- Done -"), and text of
##     several lines line by line;
##   - money in crowns (the user, 21. 10.): the game counts in dollars, Czech shows
##     crowns at CROWNS_PER_DOLLAR, "$1,250" -> "12 500 Kč" in whatever passes through
##     the lookup (translated or not), "$%d" in a format string -> "%d0 Kč" (crowns()).
## A miss answers nothing and the engine shows the English. Results are kept (the HUD
## asks for the same strings every frame).

const PO := "res://locale/cs.po"
const SCRIPT_PATH := "res://scripts/lang.gd"
const LANGS := ["en", "cs"]
## How each language names itself (the WARDEN page).
const NAMES := {"en": "English", "cs": "Čeština"}
const FLAGS := {"en": "res://assets/textury/ui/flag_en.png", "cs": "res://assets/textury/ui/flag_cs.png"}

const WARDROBE := preload("res://scripts/coop/looks/warden_wardrobe.gd")

static var current := "en"
## The audit (`-- --lang-audit`, the tools): every text asked for in Czech that found no
## translation, with what asked for it first, kept till dump_missing() writes them out.
static var audit := false
static var missing: Dictionary = {}
## The warden playing is a woman: {g:...|...} takes its second form.
static var feminine := false
static var _cs = null

var _exact: Dictionary = {}
var _upper: Dictionary = {}
var _plural: Dictionary = {}
var _templates: Array = []
var _memo: Dictionary = {}
var _re_wrap: RegEx
var _re_spec: RegEx
var _re_forms: RegEx
var _re_money: RegEx
var _re_digit: RegEx
var _re_spec_up: RegEx

## Crowns to the dollar (1998: a beer 10 Kč, a pack of Start 20 Kč, the electrician 600 Kč).
const CROWNS_PER_DOLLAR := 10


## The language for this machine from now: "en" or "cs".
static func apply(lang: String) -> void:
	# `-- --lang=cs` on the command line wins (tools and shots in either language,
	# whatever the warden's).
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			lang = arg.substr(7)
	if not lang in LANGS:
		lang = "en"
	current = lang
	if lang != "en":
		_ensure()
	TranslationServer.set_locale(lang)


## The warden's look (its gender for the Czech past tense: the head's, whatever they have
## on); -1 when never chosen.
static func set_figure(model: int) -> void:
	var f := model >= 0 and WARDROBE.she(model)
	if f == feminine:
		return
	feminine = f
	if _cs != null:
		_cs._memo.clear()
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and current != "en":
			tree.root.propagate_notification(Node.NOTIFICATION_TRANSLATION_CHANGED)


## The language a new warden starts in: the system's, if the game has it.
static func system_default() -> String:
	return "cs" if OS.get_locale_language() in ["cs", "sk"] else "en"


static func is_czech() -> bool:
	return current == "cs"


## Translated outside a Node (static code): the same lookup as tr().
static func t(text: String) -> String:
	return TranslationServer.translate(text)


## A format string translated and filled: f("%d night%s, $%d paid", [n, s, paid]). Drawn
## text wants this, not tr(text) % vals: a lookup picks the translation's forms
## ({noc|noci|nocí}) before the numbers are in, and a slot the code fills with an English
## ending ({noc|noci|nocí|%s}: a fourth form never chosen) would be gone before the
## values come. Here the values go in first, then the forms are chosen by them.
static func f(text: String, vals = []) -> String:
	var args: Array = vals if vals is Array else [vals]
	var raw := ""
	if current != "en":
		_ensure()
		raw = _cs._raw(text)
	if raw == "":
		var plain := text % args if not args.is_empty() else text
		return TranslationServer.translate(plain) if current != "en" else plain
	# Each value written as the English asks (%02d, %.1f), then put in as a filled lookup
	# does: in order or by {k}, what the Czech leaves out left out.
	var strs: Array[String] = []
	for m in _cs._re_spec.search_all(text):
		if m.get_string(1) == "%":
			continue
		if strs.size() >= args.size():
			break
		strs.append(("%" + m.get_string(1)) % args[strs.size()])
	var out: String = _cs._fill(raw, strs)
	return _cs.crowns(out) if out.contains("$") else out


## A count with its noun: t_n(3, "%d guest", "%d guests") -> "3 hosté". The catalogue
## holds the plural as msgid / msgid_plural with Czech's three forms.
static func t_n(n: int, one: String, many: String) -> String:
	var form := TranslationServer.translate_plural(one, many, n)
	return form % n if form.contains("%") else form


static func _ensure() -> void:
	if _cs != null:
		return
	audit = OS.get_cmdline_user_args().has("--lang-audit")
	_cs = (load(SCRIPT_PATH) as GDScript).new()
	_cs.locale = "cs"
	_cs._read(PO)
	TranslationServer.add_translation(_cs)


## Let go of the catalogue as the game shuts: the server holds it, an object of a script,
## past the end of the scripting, and letting go of it there brought every Czech game down
## as it closed (exit 139; English never makes one). GameSettings, on its way out.
static func release() -> void:
	if _cs == null:
		return
	TranslationServer.remove_translation(_cs)
	_cs = null


## Read again (after the catalogue changed on disk, the tools' reload).
static func reload() -> void:
	if _cs == null:
		return
	TranslationServer.remove_translation(_cs)
	_cs = null
	if current != "en":
		_ensure()


## Dollars in `text` as crowns: "$1,250" -> "12 500 Kč", "-$5" -> "-50 Kč", "$3-5" ->
## "30-50 Kč", "$%d" (a
## format string still to be filled) -> "%d0 Kč". Drawn text that does not go through
## tr() can call it (LANG.money(text) when Czech).
func crowns(text: String) -> String:
	text = text.replace("$%d", "%d0 Kč")
	var out := ""
	var last := 0
	for m in _re_money.search_all(text):
		var v := roundi(float(m.get_string(1).replace(",", "")) * CROWNS_PER_DOLLAR)
		var amount := group_thousands(v)
		# A range: "$3-5" -> "30-50 Kč".
		if m.get_string(2) != "":
			amount += "-" + group_thousands(roundi(float(m.get_string(2).replace(",", "")) * CROWNS_PER_DOLLAR))
		out += text.substr(last, m.get_start() - last) + amount + " Kč"
		last = m.get_end()
	return out + text.substr(last)


## 12500 -> "12 500" (Czech groups thousands with a space).
static func group_thousands(v: int) -> String:
	var digits := str(absi(v))
	var out := ""
	while digits.length() > 3:
		out = " " + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if v < 0 else "") + digits + out


## Money for drawn text that does not go through tr(): crowns in Czech, as it is in English.
static func money(text: String) -> String:
	if current == "en" or _cs == null:
		return text
	return _cs.crowns(text)


# ── the catalogue ──────────────────────────────────────────────────────────────

func _init() -> void:
	_re_wrap = RegEx.create_from_string("^([^\\p{L}\\p{N}%{]*)(.*?)([^\\p{L}\\p{N}%}]*)$")
	_re_spec = RegEx.create_from_string("%(%|[-+ 0]*[0-9]*(?:\\.[0-9]+)?[dsfxXc])")
	_re_forms = RegEx.create_from_string("\\{([^{}|]*\\|[^{}]*)\\}")
	_re_money = RegEx.create_from_string("\\$ ?((?:[0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(?:\\.[0-9]+)?)(?:-([0-9]{1,3}(?:,[0-9]{3})+|[0-9]+))?")
	_re_digit = RegEx.create_from_string("[0-9]")
	_re_spec_up = RegEx.create_from_string("%[-+ 0]*[0-9]*(?:\\.[0-9]+)?[SDF]")


func _read(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("lang: no catalogue at %s" % path)
		return
	var field := ""
	var cur := {}
	var lines := f.get_as_text().split("\n")
	for raw in lines:
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			if line == "":
				_take(cur)
				cur = {}
				field = ""
			continue
		if line.begins_with("\""):
			if field != "":
				cur[field] = str(cur.get(field, "")) + _unquote(line)
			continue
		var sp := line.find(" ")
		if sp < 0:
			continue
		field = line.substr(0, sp)
		cur[field] = _unquote(line.substr(sp + 1).strip_edges())
	_take(cur)
	# The template with more words of its own first: "%s is at reception." before "%s is at
	# %s" (12. 11.: "Novak family is at reception." came out as the other one's "Obsazeno: ...",
	# the catalogue's order deciding). Same words, the one with fewer blanks first.
	_templates.sort_custom(func(a, b) -> bool:
		if int(a["letters"]) != int(b["letters"]):
			return int(a["letters"]) > int(b["letters"])
		return (a["specs"] as Array).size() < (b["specs"] as Array).size())


func _unquote(q: String) -> String:
	if q.length() < 2:
		return ""
	return q.substr(1, q.length() - 2).c_unescape()


func _take(e: Dictionary) -> void:
	var id := str(e.get("msgid", ""))
	if id == "":
		return
	if e.has("msgid_plural"):
		var forms: Array[String] = []
		for k in 3:
			forms.append(str(e.get("msgstr[%d]" % k, "")))
		if forms[0] != "":
			_plural[id] = forms
		return
	var to := str(e.get("msgstr", ""))
	if to == "":
		return
	_exact[id] = to
	var up := id.to_upper()
	if up != id and not _upper.has(up):
		_upper[up] = _to_upper(to)
	if _re_spec.search(id) != null:
		_add_template(id, to)


## A formatted msgid as a pattern: its words must be there to try it (`lit`, the
## longest run of them), the values are caught by the pattern.
func _add_template(id: String, to: String) -> void:
	var pattern := "(?s)^"
	var specs: Array[String] = []
	var at := 0
	var lit := ""
	var letters := 0
	for m in _re_spec.search_all(id):
		var chunk := id.substr(at, m.get_start() - at)
		pattern += _escape(chunk)
		if chunk.strip_edges().length() > lit.length():
			lit = chunk.strip_edges()
		letters += _letter_count(chunk)
		var spec := m.get_string(1)
		if spec == "%":
			pattern += "%"
		else:
			specs.append(spec)
			var kind := spec.right(1)
			if kind == "d":
				pattern += "(-?[0-9]+)"
			elif kind == "f":
				pattern += "(-?[0-9]+(?:\\.[0-9]+)?)"
			elif kind == "x" or kind == "X":
				pattern += "([0-9a-fA-F]+)"
			else:
				pattern += "(.*?)" if spec.right(1) == "s" else "(.)"
		at = m.get_end()
	var tail := id.substr(at)
	pattern += _escape(tail) + "$"
	letters += _letter_count(tail)
	if tail.strip_edges().length() > lit.length():
		lit = tail.strip_edges()
	# Too few words of its own: it would catch anything ("%s: %s").
	if specs.is_empty() or letters < 3:
		return
	var re := RegEx.create_from_string(pattern)
	if not re.is_valid():
		return
	var entry := {"re": re, "lit": lit, "to": to, "specs": specs, "upper": false, "letters": letters, "end": tail.strip_edges()}
	_templates.append(entry)
	var up := id.to_upper()
	if up != id:
		var re_up := RegEx.create_from_string(_upper_pattern(pattern))
		if re_up.is_valid():
			_templates.append({"re": re_up, "lit": lit.to_upper(), "to": _to_upper(to), "specs": specs, "upper": true, "letters": letters, "end": tail.strip_edges().to_upper()})


func _upper_pattern(pattern: String) -> String:
	# Upper-case the literal parts only (the groups' classes keep their a-f).
	var out := ""
	var depth := 0
	var i := 0
	while i < pattern.length():
		var c := pattern[i]
		if c == "\\" and i + 1 < pattern.length():
			out += c + pattern[i + 1]
			i += 2
			continue
		if c == "(":
			depth += 1
		elif c == ")":
			depth -= 1
		out += c if depth > 0 else c.to_upper()
		i += 1
	return out


## A translation upper-cased for an UPPER-CASE msgid, its workings kept: the values'
## places (%s, not %S), the forms' {g:...} and the {k} (an upper %S showed raw: "STAN %S").
func _to_upper(to: String) -> String:
	var out := to.to_upper()
	for m in _re_spec_up.search_all(out):
		out = out.replace(m.get_string(0), m.get_string(0).to_lower())
	return out.replace("{G:", "{g:")


func _escape(s: String) -> String:
	var out := ""
	for c in s:
		if c in ["\\", ".", "+", "*", "?", "(", ")", "[", "]", "{", "}", "^", "$", "|"]:
			out += "\\" + c
		else:
			out += c
	return out


func _letter_count(s: String) -> int:
	var n := 0
	for c in s:
		if c.to_upper() != c.to_lower():
			n += 1
	return n


# ── the lookup ─────────────────────────────────────────────────────────────────

func _get_message(src_message: StringName, context: StringName) -> StringName:
	var s := String(src_message)
	# tr(text, context): a word that means another thing there ("CLEAR" the sky's, the
	# risk's, a till's button), the catalogue's "context|text" first.
	if context != &"":
		var in_context = _exact.get(String(context) + "|" + s)
		if in_context != null:
			return StringName(_forms(in_context, []))
	var hit = _memo.get(s)
	if hit == null:
		hit = _find(s, true)
		# Dollars shown as crowns, translated or not.
		var shown: String = hit if hit != "" else s
		if shown.contains("$"):
			var c := crowns(shown)
			if c != shown:
				hit = c
		if _memo.size() > 20000:
			_memo.clear()
		_memo[s] = hit
		if audit and hit == "" and not missing.has(s) and _wants_words(s):
			missing[s] = _asker()
	return StringName(hit) if hit != "" else StringName()


## English words in it (not a number, a key, a path, a name already in Czech).
static func _wants_words(s: String) -> bool:
	if s.length() < 2 or s.begins_with("res://") or s.begins_with("user://"):
		return false
	for ch in "ěščřžýáíéůúťďňóĚŠČŘŽÝÁÍÉŮÚŤĎŇÓ":
		if s.contains(ch):
			return false
	var letters := 0
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			letters += 1
			if letters >= 2:
				return true
		else:
			letters = 0
	return false


## The script and line that asked (the first frame outside this file).
static func _asker() -> String:
	for f in get_stack():
		var src := str(f.get("source", ""))
		if not src.ends_with("lang.gd"):
			return "%s:%d" % [src.get_file(), int(f.get("line", 0))]
	return "(engine)"


## The audit written out: one line each, sorted, "text<TAB>first asker".
static func dump_missing(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var keys := missing.keys()
	keys.sort()
	for k in keys:
		f.store_line("%s\t%s" % [str(k).replace("\n", "\\n"), missing[k]])
	f.close()


func _get_plural_message(src_message: StringName, src_plural_message: StringName, n: int, _context: StringName) -> StringName:
	var forms = _plural.get(String(src_message))
	if forms == null:
		return StringName()
	var k := _form_index(n)
	return StringName(forms[k] if forms[k] != "" else forms[0])


static func _form_index(n: int) -> int:
	n = absi(n)
	return 0 if n == 1 else 1 if n >= 2 and n <= 4 else 2


## The translation of the msgid `s` as the catalogue has it (its forms not chosen yet), or "".
func _raw(s: String) -> String:
	var to = _exact.get(s)
	if to == null:
		to = _upper.get(s)
	return str(to) if to != null else ""


## The translation of `s`, or "".
func _find(s: String, deep: bool) -> String:
	if s.strip_edges() == "":
		return ""
	var to = _exact.get(s)
	if to != null:
		return _forms(to, [])
	to = _upper.get(s)
	if to != null:
		return _forms(to, [])
	# A word the code lower-cased for the middle of a sentence ("rolls", "the pub"): its
	# msgid as it is written, answered lower-case too.
	if s.length() > 1 and s == s.to_lower() and s[0] != s[0].to_upper():
		var cap = _exact.get(s[0].to_upper() + s.substr(1))
		if cap == null:
			# A name of several words ("shower block" for "Shower Block").
			cap = _exact.get(s.capitalize())
		if cap != null:
			var low := _forms(cap, [])
			return low[0].to_lower() + low.substr(1) if low != "" else ""
	# Wrapped in what is not a word.
	var m := _re_wrap.search(s)
	if m != null and (m.get_string(1) != "" or m.get_string(3) != "") and m.get_string(2) != "":
		# A template written with that very ending first ("%s is at reception." for "Novak
		# family is at reception.": cut off, the line went to "%s is at %s", 12. 11.; "Hold and
		# pull a leaf off (4)" without its bracket to "%s and %s").
		if deep and m.get_string(3).strip_edges() != "":
			var whole := _from_template(s, m.get_string(3).strip_edges())
			if whole != "":
				return whole
		var core := _find(m.get_string(2), deep)
		if core != "":
			return m.get_string(1) + core + m.get_string(3)
		# A sentence keeps its full stop in the catalogue ("> The envelope icon on the desktop.").
		if m.get_string(1) != "" and m.get_string(3) != "":
			core = _find(m.get_string(2) + m.get_string(3), deep)
			if core != "":
				return m.get_string(1) + core
	if deep:
		var t := _from_template(s)
		if t != "":
			return t
		if s.contains("\n"):
			var parts := s.split("\n")
			var any := false
			for i in parts.size():
				var p := _find(parts[i], true)
				if p != "":
					parts[i] = p
					any = true
			if any:
				return "\n".join(parts)
	return _by_sentences(s)


## Sentences glued into one string (a guest's review is made of two or three parts, "%s %s" in
## guest_manager: the user 7. 11.: "the reviews on Atlas are not translated"): from each
## sentence the longest stretch that has an entry of its own. All of it found, or nothing.
func _by_sentences(s: String) -> String:
	if not (s.contains(". ") or s.contains("! ") or s.contains("? ")):
		return ""
	var cuts: Array[int] = [0]
	for i in range(1, s.length() - 1):
		if s[i] == " " and ".!?".contains(s[i - 1]):
			cuts.append(i + 1)
	cuts.append(s.length() + 1)
	var out: Array[String] = []
	var at := 0
	while at < cuts.size() - 1:
		var found := ""
		var to := cuts.size() - 1
		while to > at:
			# (The whole of it is what brought us here.)
			if at > 0 or to < cuts.size() - 1:
				var bit := s.substr(cuts[at], cuts[to] - 1 - cuts[at])
				var hit = _exact.get(bit)
				found = _forms(hit, []) if hit != null else _from_template(bit)
				if found != "":
					break
			to -= 1
		if found == "":
			return ""
		out.append(found)
		at = to
	return " ".join(out)


## `tail`: only a template whose own words end with it (the full stop the line ends with).
func _from_template(s: String, tail := "") -> String:
	var is_upper := s == s.to_upper()
	for e in _templates:
		if bool(e["upper"]) and not is_upper:
			continue
		var lit: String = e["lit"]
		if lit != "" and not s.contains(lit):
			continue
		if tail != "" and not str(e["end"]).ends_with(tail):
			continue
		var m: RegExMatch = (e["re"] as RegEx).search(s)
		if m == null:
			continue
		var vals: Array[String] = []
		var specs: Array = e["specs"]
		for k in specs.size():
			var v := m.get_string(k + 1)
			if str(specs[k]).right(1) == "s":
				# A count filled in as text ("3 guests") is a template of its own.
				var tv := _find(v, v != s and _re_digit.search(v) != null)
				if tv != "":
					v = tv.to_upper() if bool(e["upper"]) else tv
			vals.append(v)
		return _fill(str(e["to"]), vals)
	return ""


## The translation's placeholders filled: %x in order, {k} by index; then the forms.
func _fill(to: String, vals: Array[String]) -> String:
	var out := ""
	var at := 0
	var next := 0
	for m in _re_spec.search_all(to):
		out += to.substr(at, m.get_start() - at)
		if m.get_string(1) == "%":
			out += "%"
		else:
			out += vals[next] if next < vals.size() else ""
			next += 1
		at = m.get_end()
	out += to.substr(at)
	for k in vals.size():
		out = out.replace("{%d}" % k, vals[k])
	return _forms(out, vals)


## {jeden|dva|pět}: the form for the last number before it.
func _forms(text: String, _vals: Array) -> String:
	if not text.contains("|"):
		return text
	var out := ""
	var at := 0
	for m in _re_forms.search_all(text):
		var body := m.get_string(1)
		out += text.substr(at, m.get_start() - at)
		var first := body.get_slice("|", 0)
		if not body.begins_with("g:") and (first.contains(".") or first.contains("/") or first.contains(":")):
			# A web page's link ({bohemia-online.cz|Bohemia Online}), not forms.
			out += m.get_string(0)
		elif body.begins_with("g:"):
			var g := body.substr(2).split("|")
			out += g[1] if feminine and g.size() > 1 else g[0]
		else:
			var forms := body.split("|")
			out += forms[mini(_form_index(_last_number(text.substr(0, m.get_start()))), forms.size() - 1)]
		at = m.get_end()
	return out + text.substr(at)


func _last_number(s: String) -> int:
	var i := s.length() - 1
	while i >= 0 and not s[i].is_valid_int():
		i -= 1
	if i < 0:
		return 5
	var j := i
	while j >= 0 and (s[j].is_valid_int() or s[j] in [",", " "] and j > 0 and s[j - 1].is_valid_int()):
		j -= 1
	return int(s.substr(j + 1, i - j).replace(",", "").replace(" ", ""))
