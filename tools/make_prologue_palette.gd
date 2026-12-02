extends SceneTree
## Phase 114: builds the tile palette for painting the prologue in the Godot editor
## (scenes/prologue/palette.tres): every block, wall, small object (beams, rope, torch)
## and liquid as an 8x8 tile, its custom data "id" naming what it places. Rerun after
## adding blocks or walls:
##   godot --headless --path . --script res://tools/make_prologue_palette.gd
## Each id keeps its spot in the palette (scenes/prologue/palette_ids.json), so tiles
## already painted never change into something else.

const OUT := "res://scenes/prologue/palette.tres"
const IDS := "res://scenes/prologue/palette_ids.json"
const COLS := 16
## Source ids in the TileSet (one per kind of thing).
const SOURCES := {"blocks": 0, "walls": 1, "decor": 2, "water": 3}


func _initialize() -> void:
	var icons := _item_icons()
	var lists := {
		"blocks": _ids("res://data/tiles"),
		"walls": _ids("res://data/walls"),
		"decor": _small_objects(),
		"water": [&"water", &"salt_water"],
	}
	var spots: Dictionary = {}
	if FileAccess.file_exists(IDS):
		spots = JSON.parse_string(FileAccess.get_file_as_string(IDS))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(8, 8)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "id")
	ts.set_custom_data_layer_type(0, TYPE_STRING_NAME)
	for kind: String in lists:
		var known: Dictionary = spots.get(kind, {})
		var next := 0
		for id: String in known:
			next = maxi(next, int(known[id]) + 1)
		for id: StringName in lists[kind]:
			if not known.has(String(id)):
				known[String(id)] = next
				next += 1
		spots[kind] = known
		var rows := maxi(1, ceili(float(next) / COLS))
		var img := Image.create_empty(COLS * 8, rows * 8, false, Image.FORMAT_RGBA8)
		for id: String in known:
			if not StringName(id) in lists[kind]:
				continue  # removed from the game: its spot stays reserved, empty
			var i := int(known[id])
			img.blend_rect(_tile_image(kind, StringName(id), icons), Rect2i(0, 0, 8, 8), Vector2i(i % COLS, i / COLS) * 8)
		var src := TileSetAtlasSource.new()
		src.texture = ImageTexture.create_from_image(img)
		src.texture_region_size = Vector2i(8, 8)
		ts.add_source(src, SOURCES[kind])  # first: tiles' custom data needs the TileSet
		for id: String in known:
			if not StringName(id) in lists[kind]:
				continue  # removed from the game: its spot stays reserved, no tile
			var i := int(known[id])
			var at := Vector2i(i % COLS, i / COLS)
			src.create_tile(at)
			src.get_tile_data(at, 0).set_custom_data("id", StringName(id))
	for kind: String in spots:
		for id: String in spots[kind]:
			spots[kind][id] = int(spots[kind][id])  # JSON reads numbers back as floats
	var f := FileAccess.open(IDS, FileAccess.WRITE)
	f.store_string(JSON.stringify(spots, "\t"))
	f.close()
	# Keep the palette's UID, so the scene (which refers to it by UID) still finds it.
	var uid := ResourceLoader.get_resource_uid(OUT) if ResourceLoader.exists(OUT) else ResourceUID.INVALID_ID
	ResourceSaver.save(ts, OUT)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(OUT, uid)
	print("make_prologue_palette: %s (%d blocks, %d walls, %d decor)" % [OUT, lists["blocks"].size(),
		lists["walls"].size(), lists["decor"].size()])
	quit()


func _ids(dir: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			var d := load(dir + "/" + f) as GameData
			if d:
				out.append(d.id)
	out.sort()
	return out


## Objects that fit in one tile (beams, rope, torches): the "Decor" layer.
func _small_objects() -> Array[StringName]:
	var out: Array[StringName] = []
	for f in DirAccess.get_files_at("res://data/objects"):
		if not f.ends_with(".tres"):
			continue
		var o := load("res://data/objects/" + f) as ObjectDef
		if o == null or o.filler:
			continue
		if o.style != ObjectDef.Style.FURNITURE or (o.width_tiles == 1 and o.height_tiles == 1):
			out.append(o.id)
	out.sort()
	return out


## Item icons by what they place: "block:id", "wall:id".
func _item_icons() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("res://data/items"):
		if not f.ends_with(".tres"):
			continue
		var it := load("res://data/items/" + f) as ItemData
		if it == null or it.icon == null:
			continue
		if it.places_block != &"":
			out["block:" + it.places_block] = it.icon
		if it.places_wall != &"":
			out["wall:" + it.places_wall] = it.icon
	return out


func _tile_image(kind: String, id: StringName, icons: Dictionary) -> Image:
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	match kind:
		"water":
			img.fill(Color(0.2, 0.45, 0.85, 0.7) if id == &"water" else Color(0.2, 0.6, 0.6, 0.7))
			return img
		"decor":
			var o := load("res://data/objects/%s.tres" % id) as ObjectDef
			if o and o.frames:
				var fr := o.frames.get_image()
				var d := maxi(o.detail, 1)
				var m := o.overdraw_px * d  # braces' art starts this far in
				var cut := fr.get_region(Rect2i(m, m, mini(8 * d, fr.get_width() - m), mini(8 * d, fr.get_height() - m)))
				cut.resize(8, 8, Image.INTERPOLATE_NEAREST)
				return cut
	var tex: Texture2D = icons.get(("block:" if kind == "blocks" else "wall:") + id)
	if tex:
		var icon := tex.get_image()
		if icon.is_compressed():
			icon.decompress()
		icon.convert(Image.FORMAT_RGBA8)
		icon.resize(8, 8, Image.INTERPOLATE_BILINEAR)
		img = icon
	else:
		img.fill(Color.from_hsv(float(hash(id) % 360) / 360.0, 0.5, 0.7))
	if kind == "walls":
		# Walls a little darker, like they are in the world.
		for y in 8:
			for x in 8:
				img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.35))
	return img
