extends "res://scripts/asset_warmup.gd"

## The land round the camp and line 380's buses without a wait in a new camp's first
## frames (the polish pass of 4. 11.: the desk froze 0.5-1.3 s as the PC came on, nearly
## all of it the first loading of the land's and the buses' pictures and sounds; built
## again warm the land takes 25 ms, a bus 25-38 ms; tools/trhnuti_check). Main starts it
## with the boot: the loader's threads read them while the boot and the title are up and
## keep them, so town_trip and the village find them in the cache. Then it goes.
## After them the businesses' stations and pictures (taken from the end of the list): the first
## step into the restaurant froze for 1.3 s, the pub's 0.8 s, the Jednota's 0.5 s, built again
## warm 70-270 ms, nearly all of it compiling their scripts (tools/trhnuti_check --part=bizrooms).

# First entry assembles every station, including the two pits and the
# cellar. Without the bowling scripts that first step stopped for 0.45-0.93 s.
const ROOTS := ["res://assets/sfx/bowling/", "res://assets/textury/bowling/", "res://scripts/bowling/",
	"res://assets/sfx/corn/", "res://assets/textury/corn/", "res://scripts/corn/",
	"res://assets/sfx/jednota/", "res://assets/sfx/pub/", "res://assets/sfx/bistro/", "res://assets/textury/closeup/food/",
	"res://assets/textury/jednota/", "res://assets/textury/pub/", "res://assets/textury/bistro/",
	"res://scripts/jednota/", "res://scripts/pub/", "res://scripts/bistro/",
	"res://assets/textury/town/", "res://assets/sfx/bus/", "res://assets/sfx/town/",
	# The skies, each read the first time the clock needs it: a hitch at 16:00, 17:45, 18:27...
	"res://assets/textury/skybox/",
	# The motel's inside, its sounds (12. 11.: the corridor's long loops took 57 ms the first
	# time it was made up behind its door; the doors' and the steps' with them).
	"res://assets/sfx/motel/", "res://assets/sfx/backroom/", "res://assets/sfx/rooms/",
	# Work by hand: every tool's hand and its sleeve, the strokes out in the camp.
	"res://assets/textury/hands_lo/", "res://assets/sfx/camp_work/"]
const FILES := ["res://assets/textury/npc/town_pumpar.png", "res://assets/fonts/jersey10.fnt",
	"res://scripts/business/station_hands.gd", "res://assets/textury/camp/steel_brushed.png",
	"res://assets/textury/ui/mark_bell.png"]
## The motel's inside (the camp's pictures only it uses; its sounds are in ROOTS): since 12. 11.
## the corridor and a room are made up behind their doors as you click them
## (town_room.ready_next), and the first of each froze longer than the rest reading these. The
## list from
## `tools/onesun_check.tscn -- --part=motelwarm` (every place behind the motel's doors made up
## once, what the loader did not have yet); run it again when the motel's inside changes.
const MOTEL := ["bath_basin", "chain_loose", "cleaning_cart", "corridor_carpet", "cuckoo_bird", "hair_clump",
	"hall_phone", "hall_plant", "hall_rubbish", "hall_shoes", "hall_tray", "mirror_cabinet", "mirror_crack",
	"motel_bath_door", "motel_bath_tiles", "motel_door_in", "motel_toilet", "mould_grout", "razor", "roach_0",
	"roach_1", "shower_curtain", "soap_hair", "stove_fire_0", "tiles_brown"]

const STYLE = preload("res://scripts/texture_style.gd")
const FIRST := ["res://scripts/ambient/window_lights.gd", "res://scripts/reception/porch_bulb.gd",
	"res://assets/models/interior/rowboat.glb"]


func _ready() -> void:
	name = "LandWarmup"
	for f in FILES:
		if ResourceLoader.exists(f):
			_todo.append(f)
	for m in MOTEL:
		var f := "res://assets/textury/camp/%s.png" % m
		if ResourceLoader.exists(f):
			_todo.append(f)
	for r in ROOTS:
		_collect(r)
	# Taken from the end. Start with the pictures that the terrain and
	# buildings will ask for before any of the roads are on screen.
	var unique := {}
	for choices in STYLE.CATEGORY_OVERRIDES.values():
		if not choices.is_empty():
			unique[STYLE.TEXTURE_ROOT.path_join(choices[0])] = true
	for path in unique:
		if ResourceLoader.exists(path):
			_todo.append(path)
	for path in FIRST:
		if ResourceLoader.exists(path):
			_todo.append(path)
