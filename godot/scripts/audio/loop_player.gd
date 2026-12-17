extends RefCounted

## For a persistent 2D ambience player. A change of level, a network
## snapshot or another tick of the fire should not seek to the beginning.
## A file imported as a loop can be shared. A one-shot must stay a one-shot
## elsewhere, so only its local copy loops. Duplicates lose resource_path.
const SOURCE := &"loop_source"


static func play(p: AudioStreamPlayer, path: String, db: float) -> void:
	var current := p.stream
	if current == null or (current.resource_path != path and current.get_meta(SOURCE, "") != path):
		if not ResourceLoader.exists(path):
			return
		var stream := load(path) as AudioStream
		if stream == null:
			return
		if (stream is AudioStreamOggVorbis or stream is AudioStreamMP3) and not stream.loop:
			stream = stream.duplicate()
			stream.loop = true
			stream.set_meta(SOURCE, path)
		p.stream = stream
	if not is_equal_approx(p.volume_db, db):
		p.volume_db = db
	if not p.playing:
		p.play()
