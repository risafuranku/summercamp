extends RefCounted

## What Builder 98 sells: the catalogue's tabs and what is in each, the things' names,
## pictures and a line about each, and the tools' pictures. Data only; the palette
## (palette.gd) shows it, the module (builder_module.gd) picks from it, the PC's other
## programs borrow its pictures.

const TOOLS := ["demolish", "path", "lamp_post", "plot"]
const TOOL_KEYS := {"demolish": "B", "path": "P", "lamp_post": "L", "plot": "K"}

## Sorted the way a camp is planned (the user 30. 10.: "sort it better, why is the sewer
## still there when the camp has it from the start"): beds, washrooms with the staff's
## room, the businesses (food, drink, the lanes), fun, decor; each with its own picture
## (Grok bld_cats).
const CATEGORIES: Array = [
	{"id": "housing", "label": "Housing", "icon": "res://assets/textury/builder/cat_housing.png", "items": ["tent_1", "cabin_1", "caravan_1"]},
	{"id": "washrooms", "label": "Washrooms & staff", "icon": "res://assets/textury/builder/cat_facilities.png", "items": ["toilet_block", "shower_block", "staffroom", "warehouse"]},
	{"id": "food", "label": "Businesses", "icon": "res://assets/textury/builder/cat_food.png", "items": ["corn_stand", "pub", "restaurant", "vecerka", "bowling"]},
	{"id": "fun", "label": "Fun", "icon": "res://assets/textury/builder/cat_fun.png", "items": ["bonfire", "pa_pole", "sports_field", "playground", "ping_pong", "hammock", "lake_slide"]},
	{"id": "decor", "label": "Decor", "icon": "res://assets/textury/builder/cat_decor.png", "items": ["billboard", "bench", "picnic_table", "flower_bed", "tree_spruce", "tree_birch", "gnome", "flagpole", "mega_gnome"]},
]

## Catalogue pictures (the map has its own, isometric).
const ITEM_ICONS := {
	"tent_1": "res://assets/textury/builder/stan1.png",
	"cabin_1": "res://assets/textury/builder/chata1.PNG",
	"caravan_1": "res://assets/textury/builder/iso_caravan.png",
	"toilet_block": "res://assets/textury/builder/hajzly.PNG",
	"shower_block": "res://assets/textury/builder/sprchy.PNG",
	"vecerka": "res://assets/textury/builder/iso_jednota.png",
	"bowling": "res://assets/textury/builder/iso_bowling.png",
	"restaurant": "res://assets/textury/builder/restaurace.PNG",
	"pub": "res://assets/textury/builder/hospoda1.PNG",
	"bonfire": "res://assets/textury/builder/iso_bonfire.png",
	"sports_field": "res://assets/textury/builder/iso_sports.png",
	"lake_slide": "res://assets/textury/builder/iso_slide.png",
	"sewer": "res://assets/textury/builder/sewer.PNG",
	"bench": "res://assets/textury/builder/iso_bench.png",
	"picnic_table": "res://assets/textury/builder/iso_picnic.png",
	"flower_bed": "res://assets/textury/builder/iso_flowerbed.png",
	"tree_spruce": "res://assets/textury/builder/strom.png",
	"tree_birch": "res://assets/textury/builder/iso_birch.png",
	"gnome": "res://assets/textury/builder/iso_gnome.png",
	"mega_gnome": "res://assets/textury/builder/iso_gnome.png",
	"flagpole": "res://assets/textury/builder/iso_flagpole.png",
	"pa_pole": "res://assets/textury/builder/iso_pa_pole.png",
	"playground": "res://assets/textury/builder/iso_playground.png",
	"ping_pong": "res://assets/textury/builder/iso_pingpong.png",
	"hammock": "res://assets/textury/builder/iso_hammock.png",
	"corn_stand": "res://assets/textury/builder/iso_corn_stand.png",
	"billboard": "res://assets/textury/builder/iso_billboard.png",
	"staffroom": "res://assets/textury/builder/iso_staffroom.png",
	"warehouse": "res://assets/textury/builder/iso_warehouse.png",
}

## Even shorter, for when a catalogue has so many cards that they get narrow.
const TINY_NAMES := {
	"sports_field": "Pitch", "lake_slide": "Slide", "playground": "Swings", "picnic_table": "Picnic",
	"flower_bed": "Flowers", "toilet_block": "WC", "shower_block": "Showers", "restaurant": "Bistro",
	"ping_pong": "Pingpong", "corn_stand": "Corn", "hammock": "Hammock", "mega_gnome": "Mega gnome",
	"pa_pole": "PA",
}

## Short names for the catalogue cards; the registry's display names are long.
const SHORT_NAMES := {
	"tent_1": "Tent", "cabin_1": "Cabin", "caravan_1": "Caravan", "toilet_block": "Toilets",
	"shower_block": "Showers", "vecerka": "Jednota", "restaurant": "Bistro", "pub": "Pub",
	"bonfire": "Bonfire", "sports_field": "Sports field", "lake_slide": "Lake slide", "sewer": "Sewage",
	"path": "Path", "lamp_post": "Lamp", "demolish": "Bulldozer", "plot": "Land",
	"bench": "Bench", "picnic_table": "Picnic table", "flower_bed": "Flower bed", "gnome": "Gnome", "mega_gnome": "Mega gnome",
	"tree_spruce": "Spruce", "tree_birch": "Birch",
	"flagpole": "Flagpole", "playground": "Playground", "ping_pong": "Ping-pong", "hammock": "Hammock",
	"corn_stand": "Corn stand", "bowling": "Bowling", "pa_pole": "PA pole", "billboard": "Billboard",
	"staffroom": "Staffroom",
	"warehouse": "Warehouse",
}

const BLURBS := {
	"tent_1": "Cheap. One guest sleeps here, not very well.",
	"cabin_1": "Two guests, a proper bed. Better sleep, better reviews.",
	"caravan_1": "Two cheap beds on wheels. Needs power. Kids love the bunks.",
	"toilet_block": "Without it, guests use the bushes. Needs the sewer.",
	"shower_block": "Guests get dirty. Needs the sewer.",
	"vecerka": "Bread, salami, ice cream, beer. Guests love it.",
	"bowling": "Lanes, a snack bar and noise till late. Needs power.",
	"restaurant": "Proper hot meals. Needs power.",
	"pub": "Beer and noise. Guests love it, then they get loud.",
	"bonfire": "Fun, food on sticks, and a light that feels safe at night.",
	"sports_field": "Fun for the active ones.",
	"lake_slide": "Fun, and a quick wash on the way down.",
	"sewer": "The toilets and showers drain here. Somebody has to clean it.",
	"bench": "A seat by the path. The old ones love it.",
	"picnic_table": "Bread, salami and a beer in the open.",
	"flower_bed": "Pretty. The cabins round it feel nicer.",
	"tree_spruce": "Shade by day. By night, one more place to stand.",
	"tree_birch": "Its white bark shows up in the dark.",
	"gnome": "Kitsch. Guests smile at it. Mostly.",
	"mega_gnome": "As tall as a cabin. Registered copies only.",
	"flagpole": "The camp's flag. It looks like a real camp now.",
	"pa_pole": "The reception's radio out over the camp. Lovely by day. At night, mind the tents.",
	"billboard": "The sponsor pays for every guest who sees it. The guests near it would rather not.",
	"playground": "Swings and a seesaw. Families will thank you.",
	"ping_pong": "A table, two bats and an argument.",
	"hammock": "One guest, one book, one hour of peace.",
	"corn_stand": "Boiled corn with butter and salt, and a cup of kofola. Cheap, quick, everybody wants one.",
	"staffroom": "Your own staff: they bag rubbish, chase raccoons, sign for vans and make up the rooms. One locker, one hand.",
	"path": "Drag to lay a path. Guests walk on paths.",
	"lamp_post": "Light at night. A lit path is a safe path.",
	"demolish": "Drag over trees or buildings, then click inside to clear them.",
	"plot": "The strip beside the camp's land, bought with a click.",
}

## The icons nobody has painted yet, 12 x 12 drawn at 2x.
const TOOL_PIX := {
	"undo": [
		"............",
		"...K........",
		"..KcK.......",
		".KccKKKKK...",
		"KcccccccKK..",
		".KccKKKKcK..",
		"..KcK...KcK.",
		"...K....KcK.",
		".......KcK..",
		"....KKKcK...",
		"....KccK....",
		"....KKK....."],
	"zoom_in": [
		"..KKKK......",
		".KwwwwK.....",
		"KwwKKwwK....",
		"KwKKKKwK....",
		"KwwKKwwK....",
		".KwwwwK.....",
		"..KKKKMM....",
		"......MMM...",
		".......MMM..",
		"........MMM.",
		".........MM.",
		"............"],
	"zoom_out": [
		"..KKKK......",
		".KwwwwK.....",
		"KwwwwwwK....",
		"KwKKKKwK....",
		"KwwwwwwK....",
		".KwwwwK.....",
		"..KKKKMM....",
		"......MMM...",
		".......MMM..",
		"........MMM.",
		".........MM.",
		"............"],
	"map": [
		"............",
		"KKKK.KKKK.KK",
		"KggKKbbbbKgK",
		"KggKbbbbKggK",
		"KggKbbbKgggK",
		"KgggKbbKggrK",
		"KggggKbKgrgK",
		"KggggKbKrggK",
		"KgggKbbKggyK",
		"KggKbbbKgyyK",
		"KKK.KKKK.KKK",
		"............"],
}
const PIX_COLORS := {
	"c": Color8(60, 140, 60), "w": Color8(220, 236, 255), "M": Color8(120, 80, 40),
	"g": Color8(110, 170, 80), "b": Color8(80, 130, 210), "r": Color8(200, 60, 40),
	"Y": Color8(240, 200, 0), "K": Color8(20, 20, 20), "D": Color8(110, 110, 110), "B": Color8(150, 150, 160),
	"T": Color8(110, 80, 40), "t": Color8(200, 170, 110), "d": Color8(160, 130, 80),
	"y": Color8(255, 240, 140), "G": Color8(90, 90, 96),
}


static var _art: Dictionary = {}


## The painted tool icons, falling back to the little pixel ones.
static func tool_art(id: String) -> Texture2D:
	if not _art.has(id):
		var name: String = {"demolish": "bulldoze", "path": "path", "lamp_post": "lamp"}.get(id, id)
		var path := "res://assets/textury/builder/tb2_%s.png" % name
		_art[id] = load(path) if ResourceLoader.exists(path) else _pixels(id)
	return _art[id]


static func _pixels(id: String) -> Texture2D:
	var rows: Array = TOOL_PIX.get(id, [])
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if PIX_COLORS.has(ch):
				img.fill_rect(Rect2i(x * 2, y * 2, 2, 2), PIX_COLORS[ch])
	return ImageTexture.create_from_image(img)
