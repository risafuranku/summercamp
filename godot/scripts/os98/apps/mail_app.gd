extends Control

## CampMail 3.0, in the manner of Outlook Express 4: the folders on the left (Inbox,
## Sent Items, Deleted Items, with what is unread), the cool toolbar (New Mail, Reply,
## Forward, Delete, Get Mail, Print), the message list (an envelope shut or open, the
## paperclip, From, Subject, Received; click a column head to sort by it), and the
## preview: the full header (From with the address, To, the date from the calendar,
## the attachment), the text, and for spam the picture it carries. Booking requests
## have the booking form (booking_card.gd): who, when, how long, whether there are beds,
## what they do to tonight's risk, what they pay. Accept or Refuse stamps it and the next
## unanswered one comes up by itself.
##
## Keys: Up/Down in the list, Enter accepts a booking, Delete deletes, Ctrl+R replies, Ctrl+N is a new message,
## F5 gets mail. New / Reply / Forward open the composer over the reader; what you send
## goes to Sent Items.

const INSTANCE = preload("res://scripts/instance/instance.gd")
const T = preload("res://scripts/os98/os_theme.gd")
const ICONS = preload("res://scripts/os98/apps/browser_icons.gd")
const LANG = preload("res://scripts/lang.gd")
const BOOKING_CARD = preload("res://scripts/os98/apps/booking_card.gd")
const RISK_LEVELS = preload("res://scripts/hud_manager.gd").RISK_LEVEL_LABELS
const IMG_DIR := "res://assets/textury/mail/"
## How wide a photo sent with a mail is drawn (Vera's polaroids are 96 px).
const PHOTO_W := 96
## A "rich" mail's points: a line that starts with ":name: " is a row of pictures and text.
const MAIL_ICONS := {
	"housing": "res://assets/textury/builder/tb2_housing.png",
	"bulldoze": "res://assets/textury/builder/tb2_bulldoze.png",
	"toilet": "res://assets/textury/builder/tb2_services.png",
	"food": "res://assets/textury/builder/cat_food.png",
	"mail": "res://assets/textury/os98/icons/mail.png",
	"register": "res://assets/textury/os98/icons/guestrack.png",
	"money": "res://assets/textury/os98/icons/money.png",
	"help": "res://assets/textury/os98/icons/help.png",
}
const MY_ADDRESS := "kemp.cj@bohemia-online.cz"
const FOLDERS := [["inbox", "Inbox"], ["sent", "Sent Items"], ["deleted", "Deleted Items"]]
const TOOL_H := 42
## The message list: its column heads with the frame, a row.
const LIST_HEAD := 19.0
const LIST_ROW := 18.0
## Wide enough for "Doručená pošta (12)" in bold (it was cut after the name).
const FOLDER_W := 160
## The booking form beside the letter.
const FORM_W := 250.0
const STAMP_SFX := "res://assets/sfx/desk/stamp.mp3"

var _shell
var _win
var _folder := "inbox"
var _folders: Tree
var _list: Tree
var _header: Control
var _body: RichTextLabel
var _card: RichTextLabel
var _form: BOOKING_CARD
## Guest book entries: the three ways to answer (EmailManager.REVIEW_REPLIES).
var _reply_btns: Array = []
var _accept: Button
var _refuse: Button
var _status: Label
var _tools: Array = []
var _current: Dictionary = {}
var _rows: Array = []
var _sort_col := 3
var _sort_desc := true
var _compose: Control
var _c_to: LineEdit
var _c_subject: LineEdit
var _c_body: TextEdit
var _icon_cache: Dictionary = {}
## The programs' names made links ([RegEx, app id]), from their titles (`_program_links`),
## and the language they were made for.
var _program_res: Array = []
var _program_res_locale := ""


func setup(shell, win, _args: Dictionary) -> void:
	_shell = shell
	_win = win
	_build()
	refresh()
	_show_message({})
	_to_next_booking.call_deferred()


func reopen(_args: Dictionary) -> void:
	refresh()
	if _current.is_empty():
		_to_next_booking.call_deferred()


# ── building ─────────────────────────────────────────────────────────────────

func _build() -> void:
	var chrome := Control.new()
	chrome.name = "Chrome"
	chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome.draw.connect(func():
		chrome.draw_rect(Rect2(0, TOOL_H, size.x, 1), T.SHADOW)
		chrome.draw_rect(Rect2(0, TOOL_H + 1, size.x, 1), T.WHITE)
	)
	add_child(chrome)
	var defs := [
		["newmail", "New Mail", func(): _open_compose("", "", "")],
		["reply", "Reply", _reply],
		["forwardmail", "Forward", _forward],
		["delete", "Delete", _delete_current],
		["|"],
		["getmail", "Get Mail", _get_mail],
		["print", "Print", func(): _shell.message_box("Print", "There is no printer installed.\n\nTo install a printer, open the Printers folder in My Computer.", "warning")],
	]
	var x := 4.0
	for d in defs:
		if d[0] == "|":
			x += 8.0
			continue
		var b := _cool(str(d[0]), str(d[1]), d[2], Vector2(x, 1), Vector2(52, TOOL_H - 2))
		add_child(b)
		_tools.append(b)
		x += 52.0

	_folders = Tree.new()
	_folders.hide_root = true
	_folders.select_mode = Tree.SELECT_ROW
	# A Tree may not be rebuilt inside its own click: the lists are redone after it.
	_folders.item_selected.connect(func():
		var it := _folders.get_selected()
		if it != null and str(it.get_metadata(0)) != _folder:
			_folder = str(it.get_metadata(0))
			_current = {}
			(func():
				refresh()
				_show_message({})
			).call_deferred()
	)
	add_child(_folders)

	_list = Tree.new()
	_list.columns = 4
	_list.column_titles_visible = true
	_list.hide_root = true
	_list.select_mode = Tree.SELECT_ROW
	for c in 4:
		_list.set_column_title_alignment(c, HORIZONTAL_ALIGNMENT_LEFT)
		_list.set_column_expand(c, c == 2)
		_list.set_column_custom_minimum_width(c, [34, 122, 120, 104][c])
		_list.set_column_clip_content(c, true)
	_list.item_selected.connect(_on_selected)
	_list.column_title_clicked.connect(func(col: int, _button: int):
		if col == 0:
			return
		if _sort_col == col:
			_sort_desc = not _sort_desc
		else:
			_sort_col = col
			_sort_desc = col == 3
		_shell.play("click", -14.0)
		refresh.call_deferred()
	)
	_list.gui_input.connect(_on_list_key)
	add_child(_list)

	_header = Control.new()
	_header.draw.connect(_draw_header)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	# Links in a mail: Vera's download the file, a program's name opens it.
	# (The links underline themselves, [u]: a photo held as a link got a line through it.)
	_body.meta_underlined = false
	_body.meta_clicked.connect(_on_link)
	_body.meta_hover_started.connect(func(m):
		_shell.pointer_hand = true
		_status.text = _link_status(str(m)))
	_body.meta_hover_ended.connect(func(_m):
		_shell.pointer_hand = false
		_update_status())
	_body.mouse_exited.connect(func(): _shell.pointer_hand = false)
	_body.selection_enabled = false
	_body.add_theme_stylebox_override("normal", T.box("field", T.WHITE, Vector4(8, 6, 8, 6)))
	add_child(_body)
	_card = RichTextLabel.new()
	_card.bbcode_enabled = true
	_card.selection_enabled = false
	_card.add_theme_stylebox_override("normal", T.box("field", Color8(255, 255, 238), Vector4(6, 4, 6, 4)))
	add_child(_card)
	_form = BOOKING_CARD.new()
	_form.stamped.connect(_on_stamped)
	add_child(_form)
	_accept = Button.new()
	_accept.text = "Accept"
	_accept.pressed.connect(_on_accept)
	add_child(_accept)
	_refuse = Button.new()
	_refuse.text = "Refuse"
	_refuse.pressed.connect(_on_refuse)
	add_child(_refuse)
	for opt in EmailManager.REVIEW_REPLIES:
		var rb := Button.new()
		rb.text = str(opt["label"])
		rb.visible = false
		var rid := str(opt["id"])
		rb.pressed.connect(func(): _answer_review(rid))
		add_child(rb)
		_reply_btns.append(rb)

	var bar := Panel.new()
	bar.name = "StatusBar"
	bar.add_theme_stylebox_override("panel", T.box("well", T.FACE, Vector4.ZERO))
	add_child(bar)
	_status = Label.new()
	_status.position = Vector2(4, 1)
	_status.clip_text = true
	bar.add_child(_status)

	_build_compose()
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if _list == null:
		return
	var w := size.x
	var h := size.y - 18
	var top := float(TOOL_H + 3)
	_folders.position = Vector2(0, top)
	_folders.size = Vector2(FOLDER_W - 3, h - top)
	var x0 := float(FOLDER_W)
	var rw := w - x0
	var booking := not _current.is_empty() and _is_booking(_current)
	var review := not _current.is_empty() and _is_review(_current)
	# A booking open: the list a few rows shorter, the letter and its form whole (24. 11.).
	# Whole rows only: a cut one stood over the list's edge.
	var rows := floorf(((h - top) * (0.28 if booking else 0.38) - LIST_HEAD) / LIST_ROW)
	var list_h := LIST_HEAD + rows * LIST_ROW
	_list.position = Vector2(x0, top)
	_list.size = Vector2(rw, list_h)
	var y := top + list_h + 3
	var hh := _header_height()
	_header.position = Vector2(x0, y)
	_header.size = Vector2(rw, hh)
	y += hh + 2
	_card.visible = review
	_form.visible = booking
	_accept.visible = booking and _folder == "inbox" and (_form.busy() or not bool(_current.get("_actioned", false)))
	_refuse.visible = _accept.visible
	var answering := review and not bool(_current.get("_actioned", false)) and _folder == "inbox"
	for i in _reply_btns.size():
		(_reply_btns[i] as Button).visible = answering
	if review:
		var cw2 := floorf(rw * 0.44)
		_body.position = Vector2(x0, y)
		_body.size = Vector2(rw - cw2 - 3, h - y)
		_card.position = Vector2(x0 + rw - cw2, y)
		_card.size = Vector2(cw2, h - y - (84 if answering else 0))
		for i in _reply_btns.size():
			var b: Button = _reply_btns[i]
			b.position = Vector2(x0 + rw - cw2, h - 82 + i * 27)
			b.size = Vector2(cw2, 24)
	elif booking:
		var cw := FORM_W
		_body.position = Vector2(x0, y)
		_body.size = Vector2(rw - cw - 3, h - y)
		_form.position = Vector2(x0 + rw - cw, y)
		_form.size = Vector2(cw, h - y - (28 if _accept.visible else 0))
		_accept.position = Vector2(x0 + rw - cw, h - 26)
		_accept.size = Vector2(cw * 0.5 - 2, 24)
		_refuse.position = Vector2(x0 + rw - cw * 0.5 + 2, h - 26)
		_refuse.size = Vector2(cw * 0.5 - 2, 24)
	else:
		_body.position = Vector2(x0, y)
		_body.size = Vector2(rw, h - y)
	var bar: Panel = get_node("StatusBar")
	bar.position = Vector2(0, size.y - 17)
	bar.size = Vector2(size.x, 17)
	_status.size = Vector2(size.x - 8, 14)
	if _compose != null:
		_compose.position = Vector2(x0 + 10, top + 10)
		_compose.size = Vector2(rw - 20, h - top - 20)
		_layout_compose()


# ── the toolbar ──────────────────────────────────────────────────────────────

func _cool(id: String, text: String, cb: Callable, pos: Vector2, sz: Vector2) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = sz
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.set_meta("id", id)
	c.set_meta("hover", false)
	c.set_meta("down", false)
	c.set_meta("disabled", false)
	c.mouse_entered.connect(func():
		c.set_meta("hover", true)
		c.queue_redraw()
	)
	c.mouse_exited.connect(func():
		c.set_meta("hover", false)
		c.set_meta("down", false)
		c.queue_redraw()
	)
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not bool(c.get_meta("disabled")):
			if e.pressed:
				c.set_meta("down", true)
			elif bool(c.get_meta("down")):
				c.set_meta("down", false)
				_shell.play("click", -14.0)
				cb.call()
			c.queue_redraw()
	)
	c.draw.connect(func():
		var hov := bool(c.get_meta("hover"))
		var down := bool(c.get_meta("down"))
		var dis := bool(c.get_meta("disabled"))
		if not dis and down:
			c.draw_style_box(T.box("well", T.FACE), Rect2(Vector2.ZERO, sz))
		elif not dis and hov:
			c.draw_style_box(T.box("thin_raised", T.FACE), Rect2(Vector2.ZERO, sz))
		var o := Vector2(1, 1) if down else Vector2.ZERO
		var ip := Vector2(floorf((sz.x - ICONS.S) * 0.5), 3) + o
		var label := tr(text)
		var tw := T.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE).x
		var tp := Vector2(floorf((sz.x - tw) * 0.5), sz.y - 5) + o
		if dis:
			c.draw_texture(ICONS.get_icon(id, false), ip + Vector2(1, 1), Color(1, 1, 1, 0.9))
			c.draw_texture(ICONS.get_icon(id, false), ip, Color(0.55, 0.55, 0.55, 0.6))
			c.draw_string(T.FONT, tp + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.WHITE)
			c.draw_string(T.FONT, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.SHADOW)
		else:
			c.draw_texture(ICONS.get_icon(id, hov), ip)
			c.draw_string(T.FONT, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.TEXT)
	)
	return c


func _set_tool_enabled(id: String, on: bool) -> void:
	for b in _tools:
		if str(b.get_meta("id")) == id and bool(b.get_meta("disabled")) == on:
			b.set_meta("disabled", not on)
			b.queue_redraw()


# ── the lists ────────────────────────────────────────────────────────────────

func refresh() -> void:
	if _list == null or EmailManager == null:
		return
	_refresh_folders()
	var selected_id := int(_current.get("_runtime_id", -1))
	_rows = _folder_rows(_folder)
	_rows.sort_custom(func(a, b):
		var ka = _sort_value(a, _sort_col)
		var kb = _sort_value(b, _sort_col)
		return ka > kb if _sort_desc else ka < kb
	)
	for c in 4:
		var title: String = tr(["", "From" if _folder != "sent" else "To", "Subject", "Received" if _folder != "sent" else "Sent"][c])
		if c == _sort_col and c > 0:
			title += "  v" if _sort_desc else "  ^"
		_list.set_column_title(c, title)
	_list.clear()
	var root := _list.create_item()
	var reselect: TreeItem = null
	for mail in _rows:
		var it := _list.create_item(root)
		var unread := not bool(mail.get("_read", true if _folder == "sent" else false))
		it.set_icon(0, _row_icon(mail, unread))
		if str(mail.get("attachment", "")) != "" or str(mail.get("image", "")) != "" or not (mail.get("images", []) as Array).is_empty():
			it.set_text(0, "  @")
		it.set_text(1, _short_sender(str(mail.get("from", mail.get("to", "?")))))
		it.set_text(2, _row_subject(mail))
		it.set_text(3, _date_label(mail))
		if unread:
			for c in 4:
				it.set_custom_font(c, T.FONT_BOLD)
		it.set_metadata(0, int(mail.get("_runtime_id", -1)) if _folder != "sent" else _rows.find(mail))
		if int(mail.get("_runtime_id", -2)) == selected_id and _folder != "sent":
			reselect = it
	_update_status()
	if reselect != null:
		reselect.select(0)
		_list.scroll_to_item(reselect)
	_set_tool_enabled("reply", not _current.is_empty() and _folder != "sent")
	_set_tool_enabled("forwardmail", not _current.is_empty())
	_set_tool_enabled("delete", not _current.is_empty() and _folder != "sent")


func _refresh_folders() -> void:
	_folders.clear()
	var root := _folders.create_item()
	for f in FOLDERS:
		var it := _folders.create_item(root)
		var n := 0
		for m in _folder_rows(str(f[0])):
			if str(f[0]) != "sent" and not bool(m.get("_read", false)):
				n += 1
		# The name looked up alone: "Inbox  (2)" whole is no catalogue's (S6).
		it.set_text(0, tr(str(f[1])) + (" (%d)" % n if n > 0 else ""))
		if n > 0:
			it.set_custom_font(0, T.FONT_BOLD)
		it.set_icon(0, _shell.icon("folder" if str(f[0]) != "deleted" else "bin", true))
		it.set_metadata(0, str(f[0]))
		if str(f[0]) == _folder:
			it.select(0)


func _folder_rows(folder: String) -> Array:
	if folder == "sent":
		return INSTANCE.mail(self).sent.duplicate()
	var out: Array = []
	for m in INSTANCE.mail(self).inbox:
		var f := str(m.get("_folder", "inbox"))
		if f == folder:
			out.append(m)
	return out


func _sort_value(mail: Dictionary, col: int):
	match col:
		1:
			return _short_sender(str(mail.get("from", mail.get("to", "")))).to_lower()
		2:
			return str(mail.get("subject", "")).to_lower().trim_prefix("re: ").trim_prefix("fw: ")
	return _sort_key(mail)


func _update_status() -> void:
	var unread_n = INSTANCE.mail(self).get_unread_count()
	var label: String = {"inbox": "Inbox", "sent": "Sent Items", "deleted": "Deleted Items"}.get(_folder, "Inbox")
	_status.text = "%s: %d message(s), %d unread        Working Online" % [label, _rows.size(), unread_n if _folder == "inbox" else 0]
	_win.title = "%s - CampMail" % label + (" (%d)" % unread_n if unread_n > 0 and _folder == "inbox" else "")


func _on_selected() -> void:
	var it := _list.get_selected()
	if it == null:
		return
	if _folder == "sent":
		var i := int(it.get_metadata(0))
		if i >= 0 and i < _rows.size():
			_show_message(_rows[i])
		return
	var id := int(it.get_metadata(0))
	for mail in _rows:
		if int(mail.get("_runtime_id", -1)) == id:
			INSTANCE.mail(self).mark_read(mail)
			if _form.busy() and id == int(_current.get("_runtime_id", -2)):
				# The list was filled anew under a stamp still wet: the form stays as it is.
				_current = mail
				return
			_show_message(mail)
			for c in 4:
				it.set_custom_font(c, T.FONT)
			it.set_icon(0, _row_icon(mail, false))
			_refresh_folders()
			_update_status()
			return


func _on_list_key(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var k := e as InputEventKey
	if k.keycode in [KEY_ENTER, KEY_KP_ENTER] and _accept.visible and not _accept.disabled:
		_list.accept_event()
		_on_accept()
	elif k.keycode == KEY_DELETE:
		_delete_current()
		_list.accept_event()
	elif k.keycode == KEY_R and k.ctrl_pressed:
		_reply()
		_list.accept_event()
	elif k.keycode == KEY_N and k.ctrl_pressed:
		_open_compose("", "", "")
		_list.accept_event()
	elif k.keycode == KEY_F5:
		_get_mail()
		_list.accept_event()


# ── the preview ──────────────────────────────────────────────────────────────

func _header_height() -> float:
	if _current.is_empty():
		return 0.0
	if _is_booking(_current):
		return 30.0
	return 74.0 if _attachment_name(_current) != "" else 54.0


func _draw_header() -> void:
	if _current.is_empty():
		return
	var c := _header
	c.draw_style_box(T.box("thin_raised", T.FACE), Rect2(Vector2.ZERO, c.size))
	var sent := _current.has("to") and not _current.has("from")
	var rows := [
		["From:", MY_ADDRESS if sent else tr(str(_current.get("from", "?")))],
		["To:", str(_current.get("to", "")) if sent else MY_ADDRESS],
		["Date:", _long_date(_current)],
		["Subject:", _text_of(_current, "subject")],
	]
	if _is_booking(_current):
		# When and for whom is on the form.
		rows = [rows[0], rows[3]]
	var y := 12.0
	for r in rows:
		c.draw_string(T.FONT_BOLD, Vector2(6, y), tr(str(r[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.TEXT)
		c.draw_string(T.FONT, Vector2(60, y), str(r[1]), HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 66, T.FONT_SIZE, T.TEXT)
		y += 12.0
	var att := _attachment_name(_current)
	if att != "":
		c.draw_rect(Rect2(4, y - 8, c.size.x - 8, 1), T.SHADOW)
		var icon: Texture2D = _shell.icon("image" if att.ends_with(".GIF") or att.ends_with(".JPG") else "txt", true)
		if icon != null:
			c.draw_texture_rect(icon, Rect2(60, y - 5, 16, 16), false)
		c.draw_string(T.FONT_BOLD, Vector2(6, y + 7), tr("Attach:"), HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, T.TEXT)
		c.draw_string(T.FONT, Vector2(80, y + 7), "%s (%d KB)" % [att, 4 + absi(att.hash()) % 18], HORIZONTAL_ALIGNMENT_LEFT, -1, T.FONT_SIZE, Color8(0, 0, 160))


func _show_message(mail: Dictionary) -> void:
	_current = mail
	_header.queue_redraw()
	if mail.is_empty():
		_body.text = "[color=#808080]There are no messages selected.[/color]" if _rows.size() > 0 else "[color=#808080]There are no items in this view.[/color]"
		_layout()
		refresh_tools()
		return
	_body.clear()
	var text := _esc(_text_of(mail, "body").strip_edges())
	var rich := bool(mail.get("rich", false))
	# Quoted lines in the colour CampMail gave them; a rich mail's points in a table.
	var out := ""
	var points: Array = []
	for l in text.split("\n"):
		var icon := _point_icon(l) if rich else ""
		if icon != "":
			points.append([icon, l.substr(l.find(": ", 1) + 2)])
			continue
		if not points.is_empty():
			_body.append_text(_linked(out, mail))
			_append_points(points, mail)
			out = ""
			points.clear()
		out += ("[color=#000080]%s[/color]" % l if l.begins_with(">") else l) + "\n"
	_body.append_text(_linked(out, mail))
	if not points.is_empty():
		_append_points(points, mail)
	var img := str(mail.get("image", ""))
	if img != "" and ResourceLoader.exists(IMG_DIR + img + ".png"):
		var tex: Texture2D = load(IMG_DIR + img + ".png")
		_body.append_text("\n")
		_body.add_image(tex, mini(tex.get_width(), 280), 0)
		_body.append_text("\n")
	# Photos sent with it (Vera's polaroids): side by side under the text, each held up
	# when clicked (os_shell.open_photo), named as on the Attach line (FOTO1.JPG...).
	var pics: Array = mail.get("images", [])
	if not pics.is_empty():
		_body.append_text("\n")
		var n := 0
		for p in pics:
			var path := IMG_DIR + str(p) + ".png"
			if ResourceLoader.exists(path):
				n += 1
				_body.push_meta("photo:%s|FOTO%d.JPG" % [path, n])
				_body.add_image(load(path), PHOTO_W, 0)
				_body.pop()
				_body.append_text("  ")
		_body.append_text("\n")
	_body.scroll_to_line(0)
	if _is_review(mail):
		_card.text = _review_card(mail)
	if _is_booking(mail):
		_form.show_booking(_booking(mail))
		var can = INSTANCE.mail(self).can_accept_customer_booking(mail)
		_accept.disabled = not can
		_refuse.disabled = false
		_accept.text = "Accept" if can else "No free beds"
	_layout()
	refresh_tools()


func refresh_tools() -> void:
	_set_tool_enabled("reply", not _current.is_empty() and _folder != "sent")
	_set_tool_enabled("forwardmail", not _current.is_empty())
	_set_tool_enabled("delete", not _current.is_empty() and _folder != "sent")


func _on_link(meta) -> void:
	var m := str(meta)
	if m.begins_with("photo:") and _shell != null:
		_shell.pointer_hand = false
		_shell.open_photo(m.substr(6).get_slice("|", 0), m.get_slice("|", 1))
		return
	if m.begins_with("app:") and _shell != null:
		_shell.play("click", -10.0)
		_shell.pointer_hand = false
		_shell.open_app(m.substr(4))
		return
	if m.begins_with("offer:") and not _current.is_empty():
		if _shell != null:
			_shell.play("click", -10.0)
			_shell.pointer_hand = false
		INSTANCE.mail(self).accept_offer(_current)
		_show_message(_current)
		return
	if not m.begins_with("dl:"):
		return
	var parts := m.substr(3).split("|")
	if parts.size() >= 1 and _shell != null and _shell.has_method("start_download"):
		_shell.play("click", -10.0)
		_shell.start_download(parts[0], parts[1] if parts.size() > 1 else parts[0])


## The status bar while the pointer is on a link, as Outlook Express said where it went.
func _link_status(meta: String) -> String:
	if meta.begins_with("photo:"):
		return meta.get_slice("|", 1)
	if meta.begins_with("app:"):
		var id := meta.substr(4)
		var title := str((_shell.PROGRAMS.get(id, {}) as Dictionary).get("title", _shell.TAB_TITLES.get(id, id)))
		return LANG.f("Opens %s", [tr(title)])
	if meta.begins_with("dl:"):
		return LANG.f("Download %s", [meta.substr(3).split("|")[0]])
	if meta.begins_with("offer:"):
		return tr("Accept the offer")
	return ""


## The picture of a rich mail's point (a line that starts with ":name: ", MAIL_ICONS);
## "" for any other line.
func _point_icon(line: String) -> String:
	var end := line.find(": ", 1)
	if not line.begins_with(":") or end < 0:
		return ""
	return str(MAIL_ICONS.get(line.substr(1, end - 1), ""))


## A rich mail's points: a table of the pictures and the text beside them.
func _append_points(points: Array, mail: Dictionary) -> void:
	_body.push_table(2, INLINE_ALIGNMENT_TOP)
	_body.set_table_column_expand(0, false)
	_body.set_table_column_expand(1, true)
	for p in points:
		_body.push_cell()
		_body.set_cell_padding(Rect2(0, 2, 8, 6))
		_body.add_image(load(str(p[0])), 32, 32)
		_body.pop()
		_body.push_cell()
		_body.set_cell_padding(Rect2(0, 2, 0, 6))
		_body.append_text(_linked(str(p[1]), mail))
		_body.pop()
	_body.pop()


## A piece of the mail's text with its marks: *bold* in a rich mail, the downloads' links
## (Vera's), and the programs' names made links outside the tags and links already there.
func _linked(bb: String, mail: Dictionary) -> String:
	if bool(mail.get("rich", false)):
		bb = RegEx.create_from_string("\\*([^*\\n]+)\\*").sub(bb, "[b]$1[/b]", true)
	# An offer's line that accepts it (email_manager.offer_sponsor): a link while it stands.
	if not bool(mail.get("_actioned", false)):
		for ol in mail.get("offer_links", []):
			if ol is Dictionary:
				var ot := _esc(tr(str(ol.get("text", ""))))
				bb = bb.replace(ot, "[url=%s][color=#0000c0][u]%s[/u][/color][/url]" % [str(ol.get("meta", "")), ot])
	for link in mail.get("links", []):
		if link is Dictionary:
			var lt := _esc(str(link.get("text", "")))
			bb = bb.replace(lt, "[url=dl:%s|%s][color=#0000c0][u]%s[/u][/color][/url]" % [str(link.get("file", "")), str(link.get("text", "")), lt])
	var out := ""
	var at := 0
	for t in RegEx.create_from_string("\\[url=[^\\]]*\\].*?\\[/url\\]|\\[[^\\]]*\\]").search_all(bb):
		out += _link_names(bb.substr(at, t.get_start() - at)) + t.get_string()
		at = t.get_end()
	return out + _link_names(bb.substr(at))


func _link_names(text: String) -> String:
	for pl in _program_links():
		text = (pl[0] as RegEx).sub(text, "[url=app:%s][color=#0000c0][u]$0[/u][/color][/url]" % pl[1], true)
	return text


## A program named in a mail is a link to it, in Czech too ("v Builderu 98"): the user
## 30. 10.: "in Builder do this and that, and I click the word and Builder opens". The
## names are the programs' titles as written and as translated (os_shell.PROGRAMS: Kuchař
## 98; and Atlas); a name that could be any word (Pult, Personal) only with its
## "98", Builder ("v Builderu") and the ones in CamelCase without it.
func _program_links() -> Array:
	var locale := TranslationServer.get_locale()
	if _shell == null or (not _program_res.is_empty() and _program_res_locale == locale):
		return _program_res
	_program_res.clear()
	_program_res_locale = locale
	# Atlas by its name alone (the tab's title: "Atlas - ...").
	var stems := {str(_shell.TAB_TITLES["reviews"]).get_slice(" ", 0): ["reviews", false]}
	for id in _shell.PROGRAMS:
		for title in [str(_shell.PROGRAMS[id]["title"]), tr(str(_shell.PROGRAMS[id]["title"]))]:
			if title.ends_with(" 98"):
				var stem: String = title.trim_suffix(" 98")
				stems[stem] = [id, id != "builder" and stem.substr(1) == stem.substr(1).to_lower()]
	for stem in stems:
		_program_res.append([RegEx.create_from_string("\\b%s[A-Za-z0-9áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]*%s" % [stem, " 98" if stems[stem][1] else "(?: 98)?"]), stems[stem][0]])
	return _program_res


func _attachment_name(mail: Dictionary) -> String:
	return str(mail.get("attachment", ""))


# ── actions ──────────────────────────────────────────────────────────────────

func _get_mail() -> void:
	_shell.play("hdd", -10.0)
	_status.text = "Checking for new messages on mail.bohemia-online.cz..."
	get_tree().create_timer(0.7).timeout.connect(func():
		if is_instance_valid(self):
			refresh()
	)


func _delete_current() -> void:
	if _current.is_empty() or _folder == "sent":
		return
	# The next message down the list takes its place, as in Outlook Express (playtest 25. 10.:
	# "after deleting a mail select the next one, so they are quick to clear").
	var at := _rows.find(_current)
	INSTANCE.mail(self).delete_mail(_current)
	_shell.play("click", -12.0)
	_current = {}
	refresh()
	_show_message({})
	var root := _list.get_root()
	if root == null or root.get_child_count() == 0 or at < 0:
		return
	var it := root.get_child(mini(at, root.get_child_count() - 1))
	it.select(0)
	_list.scroll_to_item(it)
	_on_selected()
	_list.grab_focus()


func _reply() -> void:
	if _current.is_empty() or _folder == "sent":
		return
	var to := str(_current.get("from", ""))
	var subj := _text_of(_current, "subject")
	if not subj.to_lower().begins_with("re:"):
		subj = "Re: " + subj
	_open_compose(to, subj, _quote(_current))


func _forward() -> void:
	if _current.is_empty():
		return
	var subj := _text_of(_current, "subject")
	_open_compose("", "Fw: " + subj, "\n\n----- Original Message -----\nFrom: %s\nSent: %s\nSubject: %s\n\n%s" % [str(_current.get("from", MY_ADDRESS)), _long_date(_current), subj, _text_of(_current, "body")])


func _quote(mail: Dictionary) -> String:
	var q := "\n\n%s wrote:\n" % _short_sender(str(mail.get("from", "")))
	for l in _text_of(mail, "body").strip_edges().split("\n"):
		q += "> " + l + "\n"
	return q


func _review_card(mail: Dictionary) -> String:
	var r: Dictionary = mail.get("review", {})
	var stars := int(r.get("rating", 3))
	var s := "[b]%s[/b]\n%s\n%s\n\n" % [tr("Guest book"), str(r.get("name", "")), "[color=#c08000]" + "*".repeat(stars) + "[/color][color=#a0a0a0]" + "*".repeat(5 - stars) + "[/color]"]
	if bool(mail.get("_actioned", false)):
		for opt in EmailManager.REVIEW_REPLIES:
			if str(opt["id"]) == str(mail.get("reply", "")):
				s += "[color=#606060]%s[/color]\n[i]%s[/i]" % [tr("You answered:"), tr(str(opt["text"]))]
	else:
		s += "[color=#606060]%s[/color]" % tr("People read the answers before they book.")
	return s


func _answer_review(reply_id: String) -> void:
	if _current.is_empty():
		return
	var change = INSTANCE.mail(self).reply_to_review(_current, reply_id)
	_shell.play("click")
	_status.text = "Reply posted to the guest book." + (" It goes down well." if change > 0.015 else (" It will not win anyone over." if change < 0.0 else ""))
	refresh()
	_show_message(_current)


func _on_accept() -> void:
	if _current.is_empty():
		return
	var guest_name := str(INSTANCE.mail(self).get_customer_panel_data(_current).get("guest_name", ""))
	if _form.busy():
		return
	# As it was before they are in it: the lamps and the beds do not jump under the stamp.
	var form := _booking(_current)
	if not INSTANCE.mail(self).confirm_customer_booking(_current):
		_shell.message_box("CampMail", "The booking could not be accepted.\nThere are not enough free beds.", "error")
		return
	form["answered"] = "in"
	_form.show_booking(form)
	_stamp("in")
	refresh()
	_status.text = "%s, %s" % [guest_name, str(form["arrives"])]


func _on_refuse() -> void:
	if _current.is_empty() or _form.busy():
		return
	# The letter goes from the list at once; its form stays till the stamp has dried.
	INSTANCE.mail(self).reject_customer_booking(_current)
	_stamp("out")
	refresh()


func _stamp(kind: String) -> void:
	_shell.play_file(STAMP_SFX, -4.0)
	_form.press_stamp(kind)
	_accept.disabled = true
	_refuse.disabled = true


## The stamp has dried: the next letter that wants an answer, unless you have gone elsewhere.
func _on_stamped(kind: String) -> void:
	if not is_instance_valid(_list) or not _is_booking(_current) or not bool(_current.get("_actioned", false)):
		return
	if _to_next_booking():
		return
	if kind == "out":
		_current = {}
		refresh()
	_show_message(_current)


## Opens the first unanswered booking under the open one, else the first of all. False: none.
func _to_next_booking() -> bool:
	if _folder != "inbox" or _list.get_root() == null:
		return false
	var at := _rows.find(_current)
	var pick := -1
	for i in _rows.size():
		if not _is_booking(_rows[i]) or bool((_rows[i] as Dictionary).get("_actioned", false)):
			continue
		if pick < 0 or (i > at and pick < at):
			pick = i
	if pick < 0:
		return false
	var it := _list.get_root().get_child(pick)
	it.select(0)
	_list.scroll_to_item(it)
	_on_selected()
	_list.grab_focus()
	return true


# ── the composer ─────────────────────────────────────────────────────────────

func _build_compose() -> void:
	_compose = Panel.new()
	_compose.add_theme_stylebox_override("panel", T.box("window", T.FACE, Vector4.ZERO))
	_compose.visible = false
	add_child(_compose)
	var title := Panel.new()
	title.name = "Title"
	title.add_theme_stylebox_override("panel", T.flat(T.NAVY))
	_compose.add_child(title)
	var tl := Label.new()
	tl.name = "TitleText"
	tl.add_theme_font_override("font", T.FONT_BOLD)
	tl.add_theme_color_override("font_color", T.WHITE)
	tl.position = Vector2(4, 2)
	title.add_child(tl)
	for f in [["To:", "ToLabel"], ["Subject:", "SubjectLabel"]]:
		var l := Label.new()
		l.name = str(f[1])
		l.text = str(f[0])
		_compose.add_child(l)
	_c_to = LineEdit.new()
	_compose.add_child(_c_to)
	_c_subject = LineEdit.new()
	_compose.add_child(_c_subject)
	_c_body = TextEdit.new()
	_c_body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_compose.add_child(_c_body)
	var send := Button.new()
	send.name = "Send"
	send.text = "Send"
	send.pressed.connect(_send)
	_compose.add_child(send)
	var cancel := Button.new()
	cancel.name = "Cancel"
	cancel.text = "Cancel"
	cancel.pressed.connect(func(): _compose.visible = false)
	_compose.add_child(cancel)


func _layout_compose() -> void:
	var s := _compose.size
	var title: Panel = _compose.get_node("Title")
	title.position = Vector2(3, 3)
	title.size = Vector2(s.x - 6, 18)
	(_compose.get_node("ToLabel") as Label).position = Vector2(10, 30)
	(_compose.get_node("SubjectLabel") as Label).position = Vector2(10, 56)
	_c_to.position = Vector2(64, 26)
	_c_to.size = Vector2(s.x - 74, 22)
	_c_subject.position = Vector2(64, 52)
	_c_subject.size = Vector2(s.x - 74, 22)
	_c_body.position = Vector2(10, 80)
	_c_body.size = Vector2(s.x - 20, s.y - 116)
	var send: Button = _compose.get_node("Send")
	send.position = Vector2(s.x - 178, s.y - 30)
	send.size = Vector2(80, 23)
	var cancel: Button = _compose.get_node("Cancel")
	cancel.position = Vector2(s.x - 92, s.y - 30)
	cancel.size = Vector2(80, 23)


func _open_compose(to: String, subject: String, body: String) -> void:
	(_compose.get_node("Title/TitleText") as Label).text = (subject if subject != "" else "New Message")
	_c_to.text = to
	_c_subject.text = subject
	_c_body.text = body
	_compose.visible = true
	_compose.move_to_front()
	_layout()
	if to == "":
		_c_to.grab_focus()
	else:
		_c_body.grab_focus()
		_c_body.set_caret_line(0)
		_c_body.set_caret_column(0)


func _send() -> void:
	if _c_to.text.strip_edges() == "":
		_shell.message_box("CampMail", "There must be at least one name in the To box.", "warning")
		return
	var m: Node = _shell.main_node()
	var day: int = INSTANCE.core(self).get_day() if CoreRoot != null else 1
	var time := str(m.call("_time_of_day_string")) if m != null and m.has_method("_time_of_day_string") else "--:--"
	INSTANCE.mail(self).send_mail(_c_to.text.strip_edges(), _c_subject.text.strip_edges(), _c_body.text, day, time)
	_compose.visible = false
	_shell.play("hdd", -14.0)
	_status.text = "Message sent."
	_refresh_folders()


# ── bits ─────────────────────────────────────────────────────────────────────

## What the booking form is filled with (booking_card.gd draws it).
const GUEST_FIGURES = preload("res://scripts/guest_manager.gd").GUEST_SPRITE_PATHS
const LIKES = preload("res://core/systems/guest_needs_system.gd").ARCHETYPES
const BUILDER = preload("res://scripts/builder/catalogue.gd")
## What a kind likes this much or more is what it wants (GuestNeedsSystem "likes").
const WANT_AT := 1.3
const WANTS_SHOWN := 4
## Kinds whose one picture is the whole party (host_family: the parents and the child).
const FIGURE_IS_GROUP := ["family"]


func _booking(mail: Dictionary) -> Dictionary:
	var p: Dictionary = INSTANCE.mail(self).get_customer_panel_data(mail)
	var guests = INSTANCE.guests(self)
	var arch := str(p.get("archetype", mail.get("archetype", "")))
	var party: int = maxi(1, int(p.get("party_size", mail.get("guests", 1))))
	var built := _built_types()
	var wants: Array = []
	for type in _wants(arch):
		wants.append([str(BUILDER.ITEM_ICONS.get(type, "")), built.has(type), str(BUILDER.SHORT_NAMES.get(type, type))])
	var answered := bool(mail.get("_actioned", false))
	var arrival: int = guests.expected_arrival(mail)
	var impact: Dictionary = guests.get_liminal_booking_impact(arch, 0 if answered else party)
	var lamps: Array = [0, 0]
	var colors: Array = []
	var m = _shell.main_node()
	if m != null and m.get("_night_roll") != null:
		lamps = m._night_roll.lamps_with("" if answered else arch, party)
		for level in RISK_LEVELS.size():
			colors.append(m._hud_manager.risk_color(level))
	return {
		"name": str(p.get("guest_name", "Guest")), "kind": str(p.get("archetype_label", arch)),
		"figure": str(GUEST_FIGURES.get(arch, "")), "group": FIGURE_IS_GROUP.has(arch),
		"party": party, "nights": maxi(1, int(p.get("stay_nights", 1))),
		"day": arrival / 1440 + 1, "arrives": "%d:%02d" % [posmod(arrival, 1440) / 60, posmod(arrival, 60)],
		"by_bus": bool(mail.get("by_bus", false)), "free": int(guests.get_bed_metrics().get("free", 0)),
		"wants": wants, "lamps": lamps, "lamp_colors": colors, "lamp_word": RISK_LEVELS[clampi(int(lamps[1]), 0, 4)],
		"same": [int(impact.get("current_count", 0)), int(impact.get("after_count", 0))],
		"pay": maxi(0, int(p.get("daily_total", 0))), "tempting": bool(mail.get("tempting", false)),
		"answered": "in" if answered else "",
	}


## What the kind likes most (GuestNeedsSystem "likes" at WANT_AT or more), best first.
func _wants(arch: String) -> Array:
	var likes: Dictionary = (LIKES.get(arch, {}) as Dictionary).get("likes", {})
	var out: Array = []
	for type in likes.keys():
		if float(likes[type]) >= WANT_AT:
			out.append(type)
	out.sort_custom(func(a, b): return float(likes[a]) > float(likes[b]))
	return out.slice(0, WANTS_SHOWN)


## The kinds of building standing in the camp now.
func _built_types() -> Dictionary:
	var out := {}
	var state = INSTANCE.core(self).get_state()
	if state == null:
		return out
	for c in state.grid.cells:
		out[str((state.grid.cells[c] as Dictionary).get("type", ""))] = true
	return out


## The subject in the list: a booking's icon says what it is, its row who and for how long.
func _row_subject(mail: Dictionary) -> String:
	var subject := _text_of(mail, "subject")
	return subject.get_slice(": ", 1) if _is_booking(mail) and subject.contains(": ") else subject


## A 16 px envelope (shut, unread; open, read), a booking card, a reply.
func _row_icon(mail: Dictionary, unread: bool) -> Texture2D:
	var kind := "shut" if unread else "open"
	if _is_booking(mail):
		kind = "booked" if bool(mail.get("_actioned", false)) else "booking"
	if _icon_cache.has(kind):
		return _icon_cache[kind]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var out := Color8(20, 20, 20)
	match kind:
		"booking", "booked":
			_box16(img, Rect2i(2, 2, 12, 12), Color8(255, 255, 230), out)
			_box16(img, Rect2i(2, 2, 12, 3), Color8(200, 30, 30) if kind == "booking" else Color8(130, 130, 130), out)
			if kind == "booking":
				for p in [Vector2i(5, 8), Vector2i(8, 8), Vector2i(11, 8), Vector2i(5, 11), Vector2i(8, 11)]:
					img.set_pixel(p.x, p.y, out)
			else:
				for p in [Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11), Vector2i(7, 10), Vector2i(8, 9), Vector2i(9, 8), Vector2i(10, 7)]:
					for k in 2:
						img.set_pixel(p.x, p.y + k, Color8(0, 128, 40))
		"shut":
			_box16(img, Rect2i(1, 4, 14, 9), Color8(250, 230, 120), out)
			for k in 7:
				img.set_pixel(1 + k, 4 + k * 4 / 7, out)
				img.set_pixel(14 - k, 4 + k * 4 / 7, out)
		_:
			_box16(img, Rect2i(1, 6, 14, 8), Color8(240, 240, 240), out)
			for k in 7:
				img.set_pixel(1 + k, 6 - k * 4 / 7, out)
				img.set_pixel(14 - k, 6 - k * 4 / 7, out)
			_box16(img, Rect2i(4, 2, 8, 6), Color8(255, 255, 255), out)
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[kind] = tex
	return tex


static func _box16(img: Image, r: Rect2i, fill: Color, out: Color) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var edge := x == r.position.x or y == r.position.y or x == r.end.x - 1 or y == r.end.y - 1
			img.set_pixel(x, y, out if edge else fill)


func _is_review(mail: Dictionary) -> bool:
	return str(mail.get("type", "")).to_lower() == "review"


func _is_booking(mail: Dictionary) -> bool:
	var ty := str(mail.get("type", "")).to_lower()
	return ty == "customer" or ty == "guest"


func _sort_key(mail: Dictionary) -> int:
	var day := int(mail.get("day", 0)) + int(mail.get("stamp_day_offset", 0))
	var parts := str(mail.get("time", "00:00")).split(":")
	var minutes := int(parts[0]) * 60 + (int(parts[1]) if parts.size() > 1 else 0)
	return day * 1440 + minutes


## "Sun 20.9.  03:00": the date from the calendar (core/systems/season.gd).
func _date_label(mail: Dictionary) -> String:
	var d := int(mail.get("day", 0)) + int(mail.get("stamp_day_offset", 0))
	return "%s %s  %s" % [Season.weekday_short(d), Season.date_short(d), str(mail.get("time", "??:??"))]


func _long_date(mail: Dictionary) -> String:
	var d := int(mail.get("day", 0)) + int(mail.get("stamp_day_offset", 0))
	return "%s 1998 %s" % [Season.date_long(d), str(mail.get("time", "??:??"))]


func _short_sender(s: String) -> String:
	var i := s.find("<")
	return s.substr(0, i).strip_edges() if i > 0 else s


## The body in the warden's language (append_text translates nothing): the letter filled in
## is found by its template, and a P.S. the mail got after it was filled (email_manager:
## where they would like to sleep) is looked up apart.
## A mail's subject or body in the reader's language: a filled-in one (the electricity's
## notices: `text_tpl` and `text_fill`) looked up before it is filled.
func _text_of(mail: Dictionary, key: String) -> String:
	var tpl = mail.get("text_tpl", null)
	if tpl is Dictionary and str((tpl as Dictionary).get(key, "")) != "":
		var out := tr(str(tpl[key]))
		var fill: Dictionary = mail.get("text_fill", {})
		for k in fill:
			out = out.replace("{%s}" % str(k), str(fill[k]))
		return LANG.money(out).strip_edges()
	if key == "subject":
		return tr(str(mail.get("subject", "(no subject)")))
	return _body_in_language(str(mail.get("body", "")))


## Her letter, then the task's lines quest_manager put after it ("\n\n[TASK] %s", "\n[REWARD] $%d"),
## each looked up apart: whole, the letter found nothing in the catalogue, and a short
## template ("%s and %s") turned its every "and" into "a" (15. 11.). A P.S. the mail got
## after it was filled (email_manager: where they would like to sleep) apart too.
func _body_in_language(body: String) -> String:
	var task := body.find("\n\n[TASK] ")
	if task >= 0:
		var line := body.substr(task + 9)
		var reward := ""
		var r := line.find("\n[REWARD] $")
		if r >= 0:
			reward = LANG.money(tr("\n[REWARD] $%d") % int(line.substr(r + 11)))
			line = line.substr(0, r)
		return _body_in_language(body.substr(0, task)) + tr("\n\n[TASK] %s") % tr(line) + reward
	var ps := body.rfind("\n\nP.S. ")
	if ps >= 0:
		return tr(body.substr(0, ps)) + "\n\nP.S. " + tr(body.substr(ps + 7))
	return tr(body)


func _esc(s: String) -> String:
	return s.replace("[", "[lb]")
