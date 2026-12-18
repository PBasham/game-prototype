class_name PrologueMap
extends RefCounted
## Phase 114: the prologue's hand-built map, read from its scene
## (scenes/prologue/prologue.tscn, built in the Godot editor). The scene has:
##   TileMapLayer "Blocks", "Walls", "Decor" (1x1 objects: beams, rope, torches) and
##   "Water" (fresh or salt), all painted with scenes/prologue/palette.tres (each tile's
##   custom data "id" is a block, wall, object or liquid id);
##   Node2D "Objects": PrologueObject pieces (furniture, trees);
##   Node2D "Areas": PrologueArea boxes (breakable, checkpoint, journal, trigger);
##   Marker2D "Spawn": where you wake up (on the ground below it).
## Scene tile (0, 0) is world tile `origin`. Read once on the main thread; afterwards the
## generator only reads these dictionaries (worker threads).

const SCENE := "res://scenes/prologue/prologue.tscn"

## Ids by scene tile.
var blocks: Dictionary[Vector2i, StringName] = {}
var walls: Dictionary[Vector2i, StringName] = {}
var decor: Dictionary[Vector2i, StringName] = {}
## 1 fresh, 2 salt.
var water: Dictionary[Vector2i, int] = {}
## [object id, scene tile, facing_left]
var objects: Array[Array] = []
## [PrologueArea.Kind, Rect2i in scene tiles, entry]
var areas: Array[Array] = []
var spawn := Vector2i.ZERO
## Phase 115b: the ground line for sunlight (scene row): open air (no back wall) down to
## LightMap.sky_depth_tiles below it is sunlit sky. From an optional Marker2D
## "GroundLine", else the row you wake up on.
var ground_line := -1
## The painted tiles' bounds (scene tiles).
var bounds := Rect2i()
var ok := false


static func load_scene(path: String = SCENE) -> PrologueMap:
	var m := PrologueMap.new()
	# Always from disk (F6 rebuilds the prologue from the scene just saved in the editor).
	var packed := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		push_error("PrologueMap: can't load %s" % path)
		return m
	var root := packed.instantiate()
	m._read(root)
	root.free()
	return m


func _read(root: Node) -> void:
	_layer(root.get_node_or_null(^"Blocks") as TileMapLayer, blocks)
	_layer(root.get_node_or_null(^"Walls") as TileMapLayer, walls)
	_layer(root.get_node_or_null(^"Decor") as TileMapLayer, decor)
	var wet: Dictionary[Vector2i, StringName] = {}
	_layer(root.get_node_or_null(^"Water") as TileMapLayer, wet)
	for t: Vector2i in wet:
		water[t] = 2 if wet[t] == &"salt_water" else 1
	var first := true
	for d: Dictionary in [blocks, walls, decor, water]:
		for t: Vector2i in d:
			if first:
				bounds = Rect2i(t, Vector2i.ONE)
				first = false
			else:
				bounds = bounds.expand(t).expand(t + Vector2i.ONE)
	var objs := root.get_node_or_null(^"Objects")
	if objs:
		for n in objs.get_children():
			if n is PrologueObject:
				objects.append([(n as PrologueObject).object, (n as PrologueObject).tile(), (n as PrologueObject).facing_left])
	var ars := root.get_node_or_null(^"Areas")
	if ars:
		for n in ars.get_children():
			if n is PrologueArea:
				var a := n as PrologueArea
				areas.append([a.kind, a.rect(), a.entry])
	var sp := root.get_node_or_null(^"Spawn") as Node2D
	if sp:
		spawn = Vector2i(floori(sp.position.x / 8.0), floori(sp.position.y / 8.0))
	var gl := root.get_node_or_null(^"GroundLine") as Node2D
	if gl:
		ground_line = floori(gl.position.y / 8.0)
	ok = not blocks.is_empty()


func _layer(layer: TileMapLayer, into: Dictionary[Vector2i, StringName]) -> void:
	if layer == null:
		return
	for c in layer.get_used_cells():
		var td := layer.get_cell_tile_data(c)
		if td:
			var id: StringName = td.get_custom_data("id")
			if id != &"":
				into[c] = id
