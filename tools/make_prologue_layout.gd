extends SceneTree
## Phase 114: writes a rough first prologue (scenes/prologue/prologue.tscn) for Patrick to
## rework by hand in the editor. Never overwrites it unless --force (his edits win):
##   godot --headless --path . --script res://tools/make_prologue_layout.gd [-- --force]
## Needs the palette first (tools/make_prologue_palette.gd).
##
## Left to right (scene tiles, y down, the ravine floor at row 40): the pond and where you
## wake, the miners' camp with trees, the mine entrance in the right cliff (beams), the
## workshop (Spell Weaving Table, bookshelf, workbench), rubble blocking the tunnel (the
## only breakable stone, with a little copper), a passage down to the fight cavern
## (a checkpoint before it) and the portal chamber.

const OUT := "res://scenes/prologue/prologue.tscn"
const PALETTE := "res://scenes/prologue/palette.tres"
const IDS := "res://scenes/prologue/palette_ids.json"
const SOURCES := {"blocks": 0, "walls": 1, "decor": 2, "water": 3}
const W := 260
const H := 100
const FLOOR := 40

var _spots: Dictionary
var _layers := {}


func _initialize() -> void:
	if FileAccess.file_exists(OUT) and not OS.get_cmdline_user_args().has("--force"):
		print("make_prologue_layout: %s exists, kept (--force to replace it)" % OUT)
		quit()
		return
	_spots = JSON.parse_string(FileAccess.get_file_as_string(IDS))
	var root := Node2D.new()
	root.name = "Prologue"
	var palette := load(PALETTE) as TileSet
	for n: String in ["Walls", "Blocks", "Decor", "Water"]:
		var l := TileMapLayer.new()
		l.name = n
		l.tile_set = palette
		root.add_child(l)
		l.owner = root
		_layers[n] = l
	_terrain()
	var objs := Node2D.new()
	objs.name = "Objects"
	root.add_child(objs)
	objs.owner = root
	var areas := Node2D.new()
	areas.name = "Areas"
	root.add_child(areas)
	areas.owner = root
	# The camp (tents are a later object: crates and a barrel stand in).
	for o: Array in [[&"tree", 48], [&"tree", 56], [&"tree", 122], [&"tree", 130],
			[&"crate", 70], [&"barrel", 74], [&"campfire", 82], [&"table", 92], [&"chair", 97], [&"crate", 108],
			# The workshop.
			[&"spell_weaving_table", 161], [&"tall_bookshelf", 170], [&"workbench", 177]]:
		var p := PrologueObject.new()
		p.name = String(o[0]).capitalize().replace(" ", "")
		p.object = o[0]
		p.position = Vector2(int(o[1]), FLOOR - 1) * 8.0
		objs.add_child(p)
		p.owner = root
	_area(areas, "TreesLeft", PrologueArea.Kind.BREAKABLE, Rect2i(44, 20, 16, 20))
	_area(areas, "TreesRight", PrologueArea.Kind.BREAKABLE, Rect2i(118, 20, 16, 20))
	_area(areas, "Rubble", PrologueArea.Kind.BREAKABLE, Rect2i(188, 26, 12, 14))
	_area(areas, "CampThought", PrologueArea.Kind.JOURNAL, Rect2i(62, 30, 4, 10), &"prologue_camp")
	_area(areas, "MineThought", PrologueArea.Kind.JOURNAL, Rect2i(140, 30, 3, 10), &"prologue_mine")
	_area(areas, "WorkshopThought", PrologueArea.Kind.JOURNAL, Rect2i(158, 30, 3, 10), &"prologue_workshop")
	_area(areas, "RubbleThought", PrologueArea.Kind.JOURNAL, Rect2i(184, 30, 3, 10), &"prologue_blocked")
	_area(areas, "BeforeTheFight", PrologueArea.Kind.CHECKPOINT, Rect2i(206, 47, 4, 3))
	_area(areas, "Fight", PrologueArea.Kind.TRIGGER, Rect2i(222, 60, 6, 10), &"fight")
	_area(areas, "Portal", PrologueArea.Kind.TRIGGER, Rect2i(250, 62, 4, 8), &"portal")
	var spawn := Marker2D.new()
	spawn.name = "Spawn"
	spawn.position = Vector2(40, FLOOR - 2) * 8.0
	root.add_child(spawn)
	spawn.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, OUT)
	root.free()
	print("make_prologue_layout: wrote %s" % OUT)
	quit()


func _area(parent: Node, n: String, kind: PrologueArea.Kind, r: Rect2i, entry: StringName = &"") -> void:
	var a := PrologueArea.new()
	a.name = n
	a.kind = kind
	a.size = r.size
	a.entry = entry
	a.position = Vector2(r.position) * 8.0
	parent.add_child(a)
	a.owner = parent.owner


func _put(layer: String, kind: String, at: Vector2i, id: StringName) -> void:
	var i := int(_spots[kind][String(id)])
	(_layers[layer] as TileMapLayer).set_cell(at, SOURCES[kind], Vector2i(i % 16, i / 16))


func _fill(layer: String, kind: String, r: Rect2i, id: StringName) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_put(layer, kind, Vector2i(x, y), id)


func _clear(layer: String, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			(_layers[layer] as TileMapLayer).erase_cell(Vector2i(x, y))


func _terrain() -> void:
	# The ground: stone everywhere under the ravine floor and in the cliffs.
	_fill("Blocks", "blocks", Rect2i(0, FLOOR, W, H - FLOOR), &"stone")
	_fill("Blocks", "blocks", Rect2i(0, 6, 18, FLOOR - 6), &"stone")  # left cliff
	_fill("Blocks", "blocks", Rect2i(140, 8, W - 140, FLOOR - 8), &"stone")  # right cliff
	# Dirt and grass on top: the ravine floor and the cliff tops.
	_fill("Blocks", "blocks", Rect2i(0, 6, 18, 3), &"dirt")
	_fill("Blocks", "blocks", Rect2i(0, 6, 18, 1), &"grass")
	_fill("Blocks", "blocks", Rect2i(140, 8, W - 140, 3), &"dirt")
	_fill("Blocks", "blocks", Rect2i(140, 8, W - 140, 1), &"grass")
	_fill("Blocks", "blocks", Rect2i(18, FLOOR, 122, 6), &"dirt")
	_fill("Blocks", "blocks", Rect2i(18, FLOOR, 122, 1), &"grass")
	# The pond on the left: dug out, water one row under the bank.
	_clear("Blocks", Rect2i(22, FLOOR, 12, 4))
	_fill("Blocks", "blocks", Rect2i(22, FLOOR + 4, 12, 1), &"sand")
	_fill("Water", "water", Rect2i(22, FLOOR + 1, 12, 3), &"water")
	# The mine entrance, the workshop and the tunnel on to the rubble.
	_clear("Blocks", Rect2i(140, 30, 18, 10))
	_clear("Blocks", Rect2i(158, 24, 28, 16))
	_clear("Blocks", Rect2i(186, 30, 4, 10))
	# (x 190 to 193 stays stone: the rubble) then on past it.
	_clear("Blocks", Rect2i(194, 30, 6, 10))
	_fill("Blocks", "blocks", Rect2i(196, 28, 3, 2), &"copper_ore")  # a little copper above
	# A passage down to the fight cavern and the portal chamber.
	for i in 20:
		_clear("Blocks", Rect2i(200 + i, 30 + i, 1, 10))
	_clear("Blocks", Rect2i(220, 50, 26, 20))
	_clear("Blocks", Rect2i(246, 58, 12, 12))
	# Back walls in the mine (stone), planks in the workshop.
	_fill("Walls", "walls", Rect2i(140, 28, 120, 44), &"stone_wall")
	_fill("Walls", "walls", Rect2i(158, 24, 28, 16), &"wood_wall")
	# Beams at the entrance and through the tunnel.
	for x: int in [141, 149, 156, 187, 195]:
		_fill("Decor", "decor", Rect2i(x, 31, 1, 9), &"beam")
		_put("Decor", "decor", Vector2i(x, 30), &"cross_beam")
	_fill("Decor", "decor", Rect2i(142, 30, 7, 1), &"cross_beam")
	_put("Decor", "decor", Vector2i(142, 31), &"diagonal_beam_left")
	_put("Decor", "decor", Vector2i(148, 31), &"diagonal_beam")
	# Torches in the workshop and the cavern.
	for t: Vector2i in [Vector2i(160, 33), Vector2i(184, 33), Vector2i(224, 62), Vector2i(244, 62), Vector2i(250, 64), Vector2i(256, 64)]:
		_put("Decor", "decor", t, &"torch")
