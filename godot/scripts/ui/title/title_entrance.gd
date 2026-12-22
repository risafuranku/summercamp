extends Node

## How the title comes to light (main_menu.gd open). The last picture on screen (the boot's
## card, a game just left) stands as a still over everything while each of the counter's pages
## is drawn once under it (their pictures and shaders ready: no page is slow the first time it
## is taken), then breaks up over the office. At the start the office is dark: the desk lamp is
## clicked on, the PC's monitor warms up to the game's name, and the guest book is set down (a
## new player: the counter comes up with a blank ID card). Back from a game the lamp is on
## already. Any key or click has it all there at once. The reader that fills the cache behind
## the title (READER) waits for the two seconds of it: it took every third frame.

signal finished

const STILL := preload("res://scripts/ui/door_transition.gd")
const SOUNDS := preload("res://scripts/ui/title/title_sounds.gd")
const READER := "LandWarmup"
const SFX_LAMP := "res://assets/sfx/backroom/lamp_click.mp3"
const SFX_MONITOR := "res://assets/sfx/desk/crt_power_on.mp3"
## When each thing comes, from the still breaking up (s).
const LAMP := 0.45
const MONITOR := 0.72
const BOOK := 1.15
const BOOK_AGAIN := 0.3

var stage
var book
var desk
## The page it opens on is the guest book (else a page on the counter).
var _on_book := true
var _still: CanvasLayer
var _audio: AudioStreamPlayer
var _crackle: AudioStreamPlayer
var _t := -1.0
var _first := false
var _done: Dictionary[String, bool] = {}
## Which entrance this is: one broken off leaves its waits behind.
var _run := 0
var _warming := false
var _warm := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_still = STILL.new()
	# Over the arrival's card too (200).
	_still.layer = 201
	add_child(_still)
	_audio = SOUNDS.player(self)
	_crackle = SOUNDS.player(self)
	set_process(false)


func running() -> bool:
	return _t >= 0.0


## The pages are being drawn under the still: the counter over the office is not the eye's.
func warming() -> bool:
	return _warming


## The picture on screen breaks up over what is there now.
func dissolve() -> void:
	_still.play(true)


## The still has gone (at once where there is none: headless).
func settled() -> void:
	while _still.is_playing():
		await get_tree().process_frame


func begin(on_book: bool, pages: Array) -> void:
	_run += 1
	var run := _run
	_on_book = on_book
	_first = not _warm
	_done = {}
	_t = 0.0
	_read(false)
	stage.lamp(not _first)
	stage.monitor(not _first, false)
	_hold(true)
	_still.play(true)
	if _first and _still.is_playing():
		_warm = true
		_warming = true
		_still.process_mode = Node.PROCESS_MODE_DISABLED
		await desk.warm(pages)
		_still.process_mode = Node.PROCESS_MODE_INHERIT
		_warming = false
		if run != _run:
			return
		_hold(true)
	set_process(true)


func _hold(on: bool) -> void:
	if _on_book:
		book.bring(not on, on)
	desk.hold_down(on)


func _process(delta: float) -> void:
	# (Not past its own beats on a long frame.)
	_t += minf(delta, 1.0 / 20.0)
	if _first:
		if _t >= LAMP and _once("lamp"):
			SOUNDS.play(_audio, SFX_LAMP, -10.0)
			stage.lamp(true)
		if _t >= MONITOR and _once("monitor"):
			SOUNDS.play(_crackle, SFX_MONITOR, -14.0)
			stage.monitor(true)
	if _t >= (BOOK if _first else BOOK_AGAIN) and _once("book"):
		_arrive()
		_end()


## The background reader beside the menu on the instance's screen, going or waiting.
func _read(on: bool) -> void:
	var reader := get_parent().get_parent().get_node_or_null(READER)
	if reader != null:
		reader.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _once(what: String) -> bool:
	if _done.has(what):
		return false
	_done[what] = true
	return true


func _arrive() -> void:
	if _on_book:
		book.set_down()
	desk.hold_down(false)


func _end() -> void:
	_t = -1.0
	_read(true)
	set_process(false)
	finished.emit()


## All of it there now.
func finish() -> void:
	if not running():
		return
	_run += 1
	stage.lamp(true)
	stage.monitor(true, false)
	desk.hold_down(false)
	if _on_book:
		book.bring(true, true)
	_end()


## A key or a click while it comes is only that: everything there, nothing taken.
func _input(event: InputEvent) -> void:
	if not running() or not is_processing():
		return
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed()
	if pressed and not event.is_echo():
		finish()
		get_viewport().set_input_as_handled()
