extends RefCounted

## The title's little sounds brought to one loudness. The files were made at very different
## levels (a sheet picked up peaks 20 dB under a page turned over): TRIM lifts or lowers each
## so that its loudest 50 ms stand at -14 dBFS (measured with tools/audiogen's reader,
## 22. 12.), and what a caller asks for is then the same for all of them. At -8 a thing taken
## is about as loud as the theme behind it, a thing only touched is asked for around -22.

const MIXER = preload("res://scripts/audio/mixer.gd")
const DESK := "res://assets/sfx/desk/"
const TICK := "res://assets/sfx/os98/key.mp3"
const TRIM := {
	"book.mp3": -1.0, "card_drop.mp3": 0.0, "crt_power_off.mp3": 6.0, "crt_power_on.mp3": 4.0,
	"key_hang.mp3": 7.0, "keys.mp3": 5.0, "label_peel.mp3": 14.0, "label_stick.mp3": 16.0,
	"paper_pick.mp3": 18.0, "paper_slide.mp3": -1.0, "pen.mp3": -4.0, "stamp.mp3": 3.0,
	"wrong.mp3": -10.0, "key.mp3": 9.0, "lamp_click.mp3": 8.0, "printer.mp3": 6.0,
	"lift.mp3": 8.0, "bell.mp3": 0.0,
}


static func play(player: AudioStreamPlayer, path: String, db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	player.stream = load(path)
	player.volume_db = db + float(TRIM.get(path.get_file(), 0.0))
	player.play()


## A player on the effects' bus, kept by `host`.
static func player(host: Node) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = MIXER.SFX if AudioServer.get_bus_index(MIXER.SFX) >= 0 else "Master"
	host.add_child(a)
	return a
