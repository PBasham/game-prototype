class_name PrologueSaver
extends RefCounted
## Phase 116: writes the prologue as it stands in the running world back into its scene
## (the console's `prologuesave`, after editing with `prologueedit`). What it writes:
##   Blocks, Walls, Decor (1x1 objects in the palette: beams, rope, torches...) and Water
##   (a tile at least half full; salt if most of it is), painted with the same palette;
##   furniture: PrologueObject nodes in "Objects" (kept if unchanged, added, or removed).
## What it leaves alone: trees, Areas, Spawn, GroundLine and anything else in the scene.
## Shapes (slopes, halves) aren't in the palette, so blocks are saved whole.
## Only the map and a margin around it is looked at; beside and below the map the world
## is solid rock and above it sky, which isn't written (that's what the scene means by
## nothing painted there).

## Tiles around the map's painted area that are checked for new building.
const MARGIN := 32
const IDS := "res://scenes/prologue/palette_ids.json"
const SOURCES := {"blocks": 0, "walls": 1, "decor": 2, "water": 3}
const COLS := 16


## Saves `world` (running the prologue) into the scene at `path`. Returns a short report,
## or text starting with "Error".
static func save(world: World, path: String = PrologueMap.SCENE) -> String:
	if world.prologue == null or world.prologue.gen == null:
		return "Error: not in the prologue"
	if not FileAccess.file_exists(IDS):
		return "Error: no %s (run tools/make_prologue_palette.gd)" % IDS
	var spots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(IDS))
	var packed := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		return "Error: can't load %s" % path
	var root := packed.instantiate()
	var gen: PrologueGenerator = world.prologue.gen
	var map := gen.map
	var origin := PrologueGenerator.ORIGIN
	var area := map.bounds.grow(MARGIN)
	var layers := {}
	for name: String in ["Blocks", "Walls", "Decor", "Water"]:
		layers[name] = root.get_node_or_null(NodePath(name)) as TileMapLayer
		if layers[name] == null:
			root.free()
			return "Error: the scene has no %s layer" % name
	var counts := {"blocks": 0, "walls": 0, "decor": 0, "water": 0}
	var missing: Dictionary[StringName, bool] = {}
	var anchors: Array[Array] = []  # [object id, scene tile, facing_left]
	var stone_wall := world.walls.index_of(&"stone_wall")
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var t := Vector2i(x, y)
			var w := t + origin
			var inside := map.bounds.has_point(t)
			var above := y < map.bounds.position.y
			# Blocks: beside and below the map unpainted means rock, above it air.
			var b := world.data.get_block(w.x, w.y)
			var b_default := WorldData.AIR if inside or above else world.blocks.index_of(&"stone")
			if inside or map.blocks.has(t) or b != b_default:
				counts["blocks"] += _put(layers["Blocks"], t, "blocks", _id(world.blocks, b), spots, missing)
			var wl := world.data.get_wall(w.x, w.y)
			var w_default := 0 if inside or above else stone_wall
			if inside or map.walls.has(t) or wl != w_default:
				counts["walls"] += _put(layers["Walls"], t, "walls", _id(world.walls, wl), spots, missing)
			# Objects: palette ones (1x1) are Decor; furniture anchors become nodes.
			var o := world.data.get_object(w.x, w.y)
			var od := world.objects.def(o) as ObjectDef if o > 0 else null
			var decor := &""
			if od and spots["decor"].has(String(od.id)):
				decor = od.id
			elif od and not od.filler and od.style == ObjectDef.Style.FURNITURE:
				anchors.append([od.id, t, world.is_flipped(w)])
			if inside or map.decor.has(t) or decor != &"":
				counts["decor"] += _put(layers["Decor"], t, "decor", decor, spots, missing)
			# Water: at least half a tile.
			var wet := &""
			var v: int = world.voxels.water.get(w, 0) if world.voxels else 0
			var units := world.voxels.water_units(w) if world.voxels else 0
			if units >= VoxelLayer.FULL / 2:
				wet = &"salt_water" if world.voxels._salt(v) * 2 > units else &"water"
			if inside or map.water.has(t) or wet != &"":
				counts["water"] += _put(layers["Water"], t, "water", wet, spots, missing)
	var furniture := _sync_objects(root, anchors)
	var out := PackedScene.new()
	var err := out.pack(root)
	root.free()
	if err != OK:
		return "Error: couldn't pack the scene (%s)" % error_string(err)
	# Keep the scene's UID (other things may refer to it by UID).
	var uid := ResourceLoader.get_resource_uid(path)
	err = ResourceSaver.save(out, path)
	if err != OK:
		return "Error: couldn't save %s (%s)" % [path, error_string(err)]
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)
	var text := "Saved %s: %d blocks, %d walls, %d decor, %d water tiles; furniture %s" % [
		path.get_file(), counts["blocks"], counts["walls"], counts["decor"], counts["water"], furniture]
	if not missing.is_empty():
		text += ". Not in the palette (skipped, rerun make_prologue_palette): %s" % ", ".join(missing.keys())
	return text


static func _id(types: TileTypes, index: int) -> StringName:
	if index <= 0:
		return &""
	var def := types.def(index)
	return def.id if def else &""


## Paints `id` (or erases for "") at scene tile `t`. 1 if it painted something.
static func _put(layer: TileMapLayer, t: Vector2i, kind: String, id: StringName, spots: Dictionary,
		missing: Dictionary[StringName, bool]) -> int:
	if id == &"":
		layer.erase_cell(t)
		return 0
	var known: Dictionary = spots[kind]
	if not known.has(String(id)):
		missing[id] = true
		return 0
	var i := int(known[String(id)])
	layer.set_cell(t, SOURCES[kind], Vector2i(i % COLS, i / COLS))
	return 1


## Furniture nodes to match `anchors`: unchanged ones stay (names and all), gone ones are
## removed, new ones added. Trees aren't touched. Returns "N kept, N added, N removed".
static func _sync_objects(root: Node, anchors: Array[Array]) -> String:
	var objs := root.get_node_or_null(^"Objects")
	if objs == null:
		objs = Node2D.new()
		objs.name = "Objects"
		root.add_child(objs)
		objs.owner = root
	var wanted := {}
	for a: Array in anchors:
		wanted[[a[0], a[1], a[2]]] = true
	var kept := 0
	var removed := 0
	for n in objs.get_children():
		var po := n as PrologueObject
		if po == null or po.object == &"tree":
			continue
		var key := [po.object, po.tile(), po.facing_left]
		if wanted.has(key):
			wanted.erase(key)
			kept += 1
		else:
			objs.remove_child(po)
			po.free()
			removed += 1
	for key: Array in wanted:
		var po := PrologueObject.new()
		po.object = key[0]
		po.facing_left = key[2]
		po.position = Vector2(key[1]) * 8.0
		po.name = String(key[0])
		objs.add_child(po, true)
		po.owner = root
	return "%d kept, %d added, %d removed" % [kept, wanted.size(), removed]
