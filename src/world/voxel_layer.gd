class_name VoxelLayer
extends Node2D
## The voxel experiment (Phase 52): a finer grid of cells, 4x4 per tile (2x2 world
## pixels each), for materials that move cell by cell. Sand falls and piles, water
## flows and levels, Sand Bricks stay put but explosions bite pieces out of them.
##
## Cells only live in tiles whose block is air: a sand block that loses its support
## turns into 16 sand cells (and a tile full of resting sand turns back into a block,
## so piles stay cheap). Each cell is one byte: the material (low 4 bits, index into
## `materials` + 1) and a shade (high 4 bits, which of the material's 16 colors).
## Simulated only where something changed (`_active`), on the host.

const N := 4  ## cells per tile side
const CELLS := 16  ## cells per tile
const CELL_PX := 2  ## World.TILE / N
const TILE := World.TILE
## Drawn over the player (0), enemies (1) and drops (2), so what's in the water is
## seen through it.
const Z := 3

## Simulation steps per second.
@export var ticks_per_second := 30.0
## Cells a falling grain or drop moves per step when nothing is under it.
@export_range(1, 4) var fall_cells := 2
## How far (cells) a water cell looks sideways for somewhere lower to flow to. Water
## only slides toward a drop, so a level surface settles (and stops costing anything).
@export var water_spread := 32
## Chance a sand cell sinks into the water under it each step (lower = slower sinking).
@export_range(0.0, 1.0) var sand_sink_chance := 0.35
## Turn tiles full of resting sand back into sand blocks (cheaper for huge piles, but
## the terrain shader rounds their edges inside a loose pile, so it's off for now).
@export var solidify_piles := false
## Steps a tile full of sand must rest before it becomes a sand block again.
@export var settle_steps := 20
## Steps with no movement before a tile stops being simulated.
@export var sleep_steps := 30
## Brightness of sand and brick cells next to the blocks the terrain shader draws (so
## a loose pile matches a sand block).
@export_range(0.5, 1.2) var cell_shade := 0.84
## How far (art pixels, 2 a world pixel) water is painted into the rock beside it, to
## fill the rounded edges the terrain shader cuts out of natural blocks.
@export var water_fringe := 3
## Water cells' opacity.
@export_range(0.0, 1.0) var water_alpha := 0.72
## The sea refills itself: open space in the sea (inside its Abyssal Stone shell, below
## sea level) that touches water fills back up, this many tiles a second, within
## refill_radius tiles of the player.
@export var ocean_refill := true
@export var refill_tiles_per_second := 8.0
@export var refill_radius := 48
## Tiles tried per refill pass (4 passes a second).
@export var refill_samples := 48
## Generated water nothing has touched (a pristine chunk) is dropped from memory this far
## from the player (tiles, either axis) and put back from the generator within
## water_load_tiles. It isn't saved either: the generator makes it again.
@export var water_unload_tiles := 192
@export var water_load_tiles := 144
## Phase 85: streamed and loaded water is painted a little each frame (this many
## milliseconds), nearest the player first, and chunks of it are added this many a frame,
## so swimming through the sea doesn't hitch.
@export var bulk_paint_ms := 2.5
## Moving water and sand farther than this from the player waits (stays as it is until
## you come back), like Noita: only the area around you runs.
@export var sim_radius_tiles := 96
## Time a simulation step may take (ms); what's left waits for the next step.
@export var step_budget_ms := 5.0
@export var imports_per_frame := 1
## Phase 94: air under water rises as a bubble: a water column over an open cell drops as
## a whole (up to this many cells a step), so the air ends up under the ceiling or at the
## surface at once instead of trickling up a row at a time. 0 = off (the old trickle).
@export var bubble_reach := 64
## Phase 85b: air under a ceiling slides toward where the water reaches higher (so it
## climbs a sloped ceiling to its top instead of sticking under every step).
@export var climb_ceilings := true
## Phase 85b: a pocket of air under water this small (cells; a tile is 16) fills in,
## once its tile has sat still pocket_settle_steps. 0 = keep every pocket.
@export var tiny_pocket_cells := 4
@export var pocket_settle_steps := 10
## Phase 94: the step in C++ (addons/voxel_native) when it's there; off = the GDScript
## step below (kept until the native one is confirmed).
@export var use_native := true

var world: World
## Index + 1 = a cell's material code.
var materials: Array[VoxelMaterial] = []
## Wrapped tile -> 16 cell bytes (row by row, top row first).
var tiles: Dictionary[Vector2i, PackedByteArray] = {}
var _index: Dictionary[StringName, int] = {}
var _palettes: Array[PackedColorArray] = []
var _palette_lum: Array[PackedFloat32Array] = []
var _images: Array[Image] = []
## Tile -> steps without movement.
var _active: Dictionary[Vector2i, int] = {}
## Phase 94: one pass over the active tiles can span several steps when the time budget
## runs out; the next step carries on from `_pending_at` (fair turns: no tile starves).
var _pending: Array[Vector2i] = []
var _pending_at := 0
var _last_step_us := 0
## Set by from_dict: the first frame paints the saved water around you at once (Phase
## 85b: it used to fill in patch by patch, looking like it shuffled).
var _paint_view_after_load := false
## The C++ step (VoxelStep), or null.
var _native: RefCounted
var _moved: Dictionary[Vector2i, bool] = {}
var _damage: Dictionary[Vector2i, float] = {}
var _acc := 0.0
var _tick := 0
var _collision: TileMapLayer
## Tile -> the world copy (x offset in tiles) its collision cells were put at.
var _col_x: Dictionary[Vector2i, int] = {}
var _col_dirty: Dictionary[Vector2i, bool] = {}
var _col_check_left := 1.0
## Per material code (0 = empty): its Behavior, or -1.
var _behavior := PackedInt32Array()
## Per step: tile -> 0 open, 1 full solid, 2 shaped solid, 3 platform.
var _terrain_cache: Dictionary[Vector2i, int] = {}
## Tiles changed during a step (woken once it ends).
var _changed: Dictionary[Vector2i, bool] = {}
var _in_step := false
## Drawing: tiles to repaint, and per region (REGION tiles square) its picture at art
## resolution (2 pixels a world pixel, like the terrain textures).
const REGION := 16
var _paint: Dictionary[Vector2i, bool] = {}
## Tiles from imported or loaded water, painted on a time budget (bulk_paint_ms).
var _paint_bulk: Dictionary[Vector2i, bool] = {}
## Chunks of generated water waiting to be added (imports_per_frame a frame).
var _import_queue: Array[ChunkData] = []
var _regions: Dictionary[Vector2i, Array] = {}  # region -> [Image, ImageTexture]
var _width_cells := 0
## Chunks whose generated water is already in `tiles` (saved, so it isn't added twice).
var _imported: Dictionary[Vector2i, bool] = {}
## Imported chunks whose cells changed since (saved; never dropped).
var _dirty: Dictionary[Vector2i, bool] = {}
## Pristine chunks dropped while far away, put back when the player comes near.
var _unloaded: Dictionary[Vector2i, bool] = {}
var _refill_left := 0.0
var _refill_budget := 0.0
var _stream_left := 0.0


func setup(w: World) -> void:
	world = w
	var list: Array[VoxelMaterial] = []
	for d in Registry.get_all(&"voxels"):
		if d is VoxelMaterial:
			list.append(d as VoxelMaterial)
	# By code (saved cells keep their material), then id for any without one.
	list.sort_custom(func(a: VoxelMaterial, b: VoxelMaterial) -> bool:
		var ka := a.code if a.code > 0 else 100
		var kb := b.code if b.code > 0 else 100
		return ka < kb if ka != kb else String(a.id) < String(b.id))
	for m in list:
		materials.append(m)
		_index[m.id] = materials.size()
		_build_palette(m)
	_behavior.resize(16)
	_behavior.fill(-1)
	for i in materials.size():
		_behavior[i + 1] = materials[i].behavior
	_width_cells = world.data.width * N
	_collision = TileMapLayer.new()
	_collision.name = "VoxelCollision"
	_collision.visible = false
	_collision.tile_set = _cell_tileset()
	add_child(_collision)
	world.block_changed.connect(_on_block_changed)
	if ClassDB.class_exists(&"VoxelStep"):
		_native = ClassDB.instantiate(&"VoxelStep")
		_native.call("set_kind_provider", _native_kind)


## A material's cell code (0 = unknown).
func code_of(material_id: StringName) -> int:
	return _index.get(material_id, 0)


func material_of(byte: int) -> VoxelMaterial:
	var i := (byte & 15) - 1
	return materials[i] if i >= 0 and i < materials.size() else null


## The voxel material a block turns into (sand, Sand Bricks), or null.
func material_for_block(block_id: int) -> VoxelMaterial:
	if block_id <= 0:
		return null
	var def := world.blocks.def(block_id)
	if def == null or def.voxel == &"":
		return null
	var c := code_of(def.voxel)
	return materials[c - 1] if c > 0 else null


# --- cells -------------------------------------------------------------------------------

func _tile_of(cell: Vector2i) -> Vector2i:
	var x := cell.x
	if x < 0 or x >= _width_cells:
		x = posmod(x, _width_cells)
	return Vector2i(x >> 2, cell.y >> 2)


func cell(c: Vector2i) -> int:
	var arr: PackedByteArray = tiles.get(_tile_of(c), PackedByteArray())
	if arr.is_empty():
		return 0
	return arr[(c.y & 3) * N + (c.x & 3)]


func _set_cell(c: Vector2i, byte: int) -> void:
	var t := _tile_of(c)
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.is_empty():
		if byte == 0:
			return
		arr.resize(CELLS)
	arr[(c.y & 3) * N + (c.x & 3)] = byte
	if byte == 0 and arr.count(0) == CELLS:
		tiles.erase(t)
	else:
		tiles[t] = arr
	_dirty[_chunk_of(t)] = true
	if _in_step:
		_changed[t] = true
	else:
		_touched(t)


## True when terrain (a solid block, its shape, a platform's top) fills this cell.
func _terrain_blocks(c: Vector2i) -> bool:
	if c.y < 0 or c.y >= world.data.height * N:
		return true
	var t := _tile_of(c)
	var kind: int = _terrain_cache.get(t, -1)
	if kind < 0:
		kind = _terrain_kind(t)
		if _in_step:
			_terrain_cache[t] = kind
	match kind:
		1:
			return true
		2:
			var s := world.data.get_shape(t.x, t.y) & 7
			return in_shape(s, Vector2((c.x & 3) * CELL_PX + 1.0, (c.y & 3) * CELL_PX + 1.0))
		3:
			return (c.y & 3) == 0
	return false


## 0 open, 1 full solid, 2 shaped solid, 3 platform. Land not generated yet counts as
## solid (water doesn't flow into it, and painting never makes the main thread generate).
func _terrain_kind(t: Vector2i) -> int:
	if t.y >= 0 and t.y < world.data.height and world.data.peek_chunk(Vector2i(world.data.wrap_x(t.x) / ChunkData.SIZE, t.y / ChunkData.SIZE)) == null:
		return 1
	var b := world.data.get_block(t.x, t.y)
	if b == WorldData.OUT_OF_BOUNDS:
		return 1
	if b <= 0:
		return 0
	match world.blocks.collision(b):
		TileDef.Collision.SOLID:
			return 1 if (world.data.get_shape(t.x, t.y) & 7) == 0 else 2
		TileDef.Collision.PLATFORM:
			return 3
	return 0


func _free(c: Vector2i) -> bool:
	return not _terrain_blocks(c) and cell(c) == 0


func _liquid(c: Vector2i) -> bool:
	return _behavior[cell(c) & 15] == VoxelMaterial.Behavior.LIQUID


## Whether a point inside a tile (0 to 8 px) is inside a Shaping Spell shape (the same
## test as terrain.gdshader's in_shape).
static func in_shape(s: int, c: Vector2) -> bool:
	match s:
		1:
			return c.y >= 4.0
		2:
			return c.y < 4.0
		3:
			return c.y >= c.x
		4:
			return c.x + c.y >= 8.0
		5:
			return c.x + c.y < 8.0
		6:
			return c.y < c.x
	return true


## True when a solid cell (sand, brick) is at this world point.
func solid_at(p: Vector2) -> bool:
	var m := material_of(cell(Vector2i(floori(p.x / CELL_PX), floori(p.y / CELL_PX))))
	return m != null and m.is_solid()


## True when a liquid cell (water) is at this world point.
func liquid_at(p: Vector2) -> bool:
	return _behavior[cell(Vector2i(floori(p.x / CELL_PX), floori(p.y / CELL_PX))) & 15] == VoxelMaterial.Behavior.LIQUID


## Liquid cells of a material in a box of tiles.
func liquid_in(tiles_rect: Rect2i, material_id: StringName = &"water") -> int:
	var n := 0
	for y in range(tiles_rect.position.y, tiles_rect.end.y):
		for x in range(tiles_rect.position.x, tiles_rect.end.x):
			n += count_in(Vector2i(x, y), material_id)
	return n


## Takes up to `count` liquid cells from a box of tiles, top cells first (the surface
## drops, the rest flows in). Returns how many it took.
func take_liquid(tiles_rect: Rect2i, count: int, material_id: StringName = &"water") -> int:
	if not Game.is_authority() or count <= 0:
		return 0
	var code := code_of(material_id)
	var taken := 0
	for cy in range(tiles_rect.position.y * N, tiles_rect.end.y * N):
		for cx in range(tiles_rect.position.x * N, tiles_rect.end.x * N):
			if taken >= count:
				return taken
			var c := Vector2i(cx, cy)
			if (cell(c) & 15) == code:
				_set_cell(c, 0)
				taken += 1
	return taken


## Pours up to `count` liquid cells into the empty cells of a box of tiles, bottom
## first. Returns how many it poured.
func pour_liquid(tiles_rect: Rect2i, count: int, material_id: StringName = &"water") -> int:
	if not Game.is_authority() or count <= 0:
		return 0
	var code := code_of(material_id)
	var poured := 0
	for cy in range(tiles_rect.end.y * N - 1, tiles_rect.position.y * N - 1, -1):
		for cx in range(tiles_rect.position.x * N, tiles_rect.end.x * N):
			if poured >= count:
				return poured
			var c := Vector2i(cx, cy)
			if _free(c) and world.data.get_block(_tile_of(c).x, _tile_of(c).y) == WorldData.AIR:
				_set_cell(c, code | ((randi() % 16) << 4))
				poured += 1
	return poured


## Cells of anything but liquid in a tile (what mining takes).
func has_minable(tile: Vector2i) -> bool:
	var arr: PackedByteArray = tiles.get(world.wrap_tile(tile), PackedByteArray())
	for b in arr:
		if b != 0 and material_of(b).is_solid():
			return true
	return false


func count_in(tile: Vector2i, material_id: StringName) -> int:
	var arr: PackedByteArray = tiles.get(world.wrap_tile(tile), PackedByteArray())
	var code := code_of(material_id)
	var n := 0
	for b in arr:
		if b != 0 and (b & 15) == code:
			n += 1
	return n


# --- blocks <-> cells --------------------------------------------------------------------

## Turns a block with a voxel material into cells (keeping its Shaping Spell shape).
## Returns false when the block has none.
func break_into_cells(tile: Vector2i) -> bool:
	var t := world.wrap_tile(tile)
	var b := world.data.get_block(t.x, t.y)
	var m := material_for_block(b)
	if m == null or t.y >= world.data.height - 1:
		return false
	var code := code_of(m.id)
	var s := world.data.get_shape(t.x, t.y) & 7
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.is_empty():
		arr.resize(CELLS)
	for ly in N:
		for lx in N:
			if s != 0 and not in_shape(s, Vector2(lx * CELL_PX + 1.0, ly * CELL_PX + 1.0)):
				continue
			var px := Vector2i(t.x * TILE + lx * CELL_PX, t.y * TILE + ly * CELL_PX)
			arr[ly * N + lx] = code | (_shade_at(code - 1, px) << 4)
	world.data.set_shape(t.x, t.y, world.data.get_shape(t.x, t.y) & 0xF0)
	forget_terrain(t)
	world.request_set_block(t, WorldData.AIR, true)
	tiles[t] = arr
	_touched(t)
	return true


## A tile full of resting powder becomes its block again.
func _try_solidify(t: Vector2i) -> void:
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.size() != CELLS or arr.count(0) > 0:
		return
	var code := arr[0] & 15
	for b in arr:
		if (b & 15) != code:
			return
	var m := material_of(code)
	if m == null or m.behavior != VoxelMaterial.Behavior.POWDER or m.block == &"" or not _supported(t):
		return
	var id := world.blocks.index_of(m.block)
	if id <= 0:
		return
	tiles.erase(t)
	_touched(t)
	world.request_set_block(t, id, true)


## Something solid and whole under the tile: a solid unshaped block, or a tile full of
## solid cells.
func _supported(t: Vector2i) -> bool:
	var below := Vector2i(t.x, t.y + 1)
	if below.y >= world.data.height:
		return true
	if world.is_solid(below):
		var sb := world.data.get_block(below.x, below.y)
		return sb == WorldData.OUT_OF_BOUNDS or world.blocks.collision(sb) != TileDef.Collision.SOLID \
			or (world.data.get_shape(below.x, below.y) & 7) == 0
	var arr: PackedByteArray = tiles.get(world.wrap_tile(below), PackedByteArray())
	if arr.size() != CELLS or arr.count(0) > 0:
		return false
	for b in arr:
		if not material_of(b).is_solid():
			return false
	return true


## A powder block with nothing whole under it starts to fall.
func _check_block(t: Vector2i) -> void:
	var m := material_for_block(world.data.get_block(t.x, t.y))
	if m and m.behavior == VoxelMaterial.Behavior.POWDER and not _supported(t):
		break_into_cells(t)


func _on_block_changed(tile: Vector2i, _old: int, _new: int) -> void:
	var t := world.wrap_tile(tile)
	_terrain_cache.erase(t)  # a block appeared or went mid-step
	forget_terrain(t)
	_wake_around(t)


# --- simulation --------------------------------------------------------------------------

func _touched(t: Vector2i) -> void:
	_wake_around(t)
	_col_dirty[t] = true
	_paint[t] = true
	_paint[Vector2i(t.x, t.y + 1)] = true  # a water surface under it may change


func _wake_around(t: Vector2i) -> void:
	for d: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(-1, -1), Vector2i(1, -1), Vector2i.DOWN]:
		var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
		if n.y >= 0 and n.y < world.data.height:
			_active[n] = 0


## Fills the water the generator put in newly made chunks (oceans, ponds). Quiet: it
## starts out at rest, so nothing is simulated until something disturbs it.
func import_generated() -> void:
	var fresh := world.data.fresh_water
	if fresh.is_empty():
		return
	world.data.fresh_water = []
	for chunk in fresh:
		_import_one(chunk)


## Queues newly generated water for _import_some (the game's per-frame path).
func _queue_generated() -> void:
	var fresh := world.data.fresh_water
	if fresh.is_empty():
		return
	world.data.fresh_water = []
	_import_queue.append_array(fresh)


## Adds queued chunks of generated water: any on or next to the screen now, the rest a
## few a frame.
func _import_some() -> void:
	if _import_queue.is_empty():
		return
	var view := _view_tiles().grow(ChunkData.SIZE)
	var later: Array[ChunkData] = []
	for chunk in _import_queue:
		var o := chunk.coord * ChunkData.SIZE
		var near := view.size.x == 0 or view.intersects(Rect2i(
			Vector2i(posmod(o.x - view.position.x, world.data.width) + view.position.x, o.y), Vector2i(ChunkData.SIZE, ChunkData.SIZE)))
		if near:
			_import_one(chunk)
		else:
			later.append(chunk)
	_import_queue = later
	var n := 0
	while not _import_queue.is_empty() and n < imports_per_frame:
		_import_one(_import_queue.pop_front())
		n += 1


## Adds every queued chunk of water now (tests, loading).
func flush_imports() -> void:
	_queue_generated()
	for chunk in _import_queue:
		_import_one(chunk)
	_import_queue.clear()
	for t: Vector2i in _paint_bulk:
		_paint[t] = true
	_paint_bulk.clear()


func _import_one(chunk: ChunkData) -> void:
	if _imported.has(chunk.coord):
		return
	var t := Time.get_ticks_usec()
	_unloaded.erase(chunk.coord)
	_import_chunk(chunk)
	PerfStats.add("voxel import", Time.get_ticks_usec() - t)


func _import_chunk(chunk: ChunkData) -> void:
	# The generator marks fresh water 1 (ponds, lakes) and salt water 2 (the sea).
	var codes := [0, code_of(&"water"), code_of(&"salt_water")]
	if codes[1] == 0 or chunk.water.is_empty():
		return
	_imported[chunk.coord] = true
	var ox := chunk.coord.x * ChunkData.SIZE
	var oy := chunk.coord.y * ChunkData.SIZE
	# A chunk arriving on screen (a teleport, the first frames) is painted at once.
	var view := _view_tiles()
	var seen := view.size.x > 0 and view.grow(ChunkData.SIZE).has_point(
		Vector2i(posmod(ox - view.position.x, world.data.width) + view.position.x, oy))
	var queue := _paint if seen else _paint_bulk
	for i in ChunkData.AREA:
		if chunk.water[i] == 0:
			continue
		var t := Vector2i(ox + i % ChunkData.SIZE, oy + i / ChunkData.SIZE)
		if tiles.has(t) or chunk.blocks[i] != WorldData.AIR:
			continue
		var arr := PackedByteArray()
		arr.resize(CELLS)
		var code: int = codes[clampi(chunk.water[i], 1, 2)]
		if code == 0:
			code = codes[1]
		for k in CELLS:
			arr[k] = code | ((randi() % 16) << 4)
		tiles[t] = arr
		queue[t] = true


static func _chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(t.x >> 5, t.y >> 5)


## True when an imported chunk is just as the generator made it: its water untouched
## and its blocks never edited. Such water isn't saved and can be dropped.
func is_pristine(c: Vector2i) -> bool:
	if not _imported.has(c) or _dirty.has(c):
		return false
	var chunk := world.data.peek_chunk(c)
	return chunk != null and not chunk.modified


# --- streaming and the sea's refill --------------------------------------------------------

## Drops pristine water far from the player and puts it back near them.
func stream_water(center: Vector2i) -> void:
	var w := world.data.width
	var far := func(c: Vector2i, reach: int) -> bool:
		var dx := absi(posmod(c.x * ChunkData.SIZE + 16 - center.x + w / 2, w) - w / 2) - 16
		var dy := absi(c.y * ChunkData.SIZE + 16 - center.y) - 16
		return maxi(dx, dy) > reach
	for c: Vector2i in _unloaded.keys():
		if not far.call(c, water_load_tiles):
			_unloaded.erase(c)
			var chunk := world.data.peek_chunk(c)
			if chunk:
				_import_queue.append(chunk)
	for c: Vector2i in _imported.keys():
		if far.call(c, water_unload_tiles) and is_pristine(c):
			_drop_chunk(c)


func _drop_chunk(c: Vector2i) -> void:
	_imported.erase(c)
	_unloaded[c] = true
	var o := c * ChunkData.SIZE
	for ty in ChunkData.SIZE:
		for tx in ChunkData.SIZE:
			var t := o + Vector2i(tx, ty)
			tiles.erase(t)
			_active.erase(t)
			_paint.erase(t)
			_paint_bulk.erase(t)
			if _col_x.has(t):
				_col_dirty[t] = true
	var per := ChunkData.SIZE / REGION
	for ry in per:
		for rx in per:
			_regions.erase(Vector2i(c.x * per + rx, c.y * per + ry))


## Fills open sea tiles near `center` that touch salt water, up to the budget.
func refill_sea(center: Vector2i, budget: int) -> int:
	var gen := world.generator
	var air := WorldData.AIR
	var n := 0
	for i in refill_samples:
		if n >= budget:
			break
		var t := Vector2i(world.data.wrap_x(center.x + randi_range(-refill_radius, refill_radius)),
				center.y + randi_range(-refill_radius, refill_radius))
		# Only where the generator put sea water (Phase 85): dry caverns in the Deep
		# aren't flooded a few tiles at a time forever.
		if t.y < 0 or t.y >= world.data.height - 1 or not gen.sea_at(t.x, t.y) or not gen.water_at(t.x, t.y):
			continue
		if not _imported.has(_chunk_of(t)):
			continue  # its water hasn't been added yet (it's queued): it isn't missing
		if world.data.get_block(t.x, t.y) != air or count_in(t, &"salt_water") == CELLS:
			continue
		var wet := count_in(t, &"salt_water") > 0
		if not wet:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if count_in(Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y), &"salt_water") > 0:
					wet = true
					break
		if wet and request_fill(t, &"salt_water") > 0:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if world == null:
		return
	_queue_generated()
	_import_some()
	if not Game.is_authority():
		return
	_acc = minf(_acc + delta * ticks_per_second, 3.0)
	# The F3 overlay (Phase 85b): which step runs, how much is moving, the last step's time.
	DebugOverlay.watch("water", "%s  %d active  step %.2f ms" % ["native" if native_on() else "GDScript",
		_active.size(), _last_step_us / 1000.0])
	while _acc >= 1.0:
		_acc -= 1.0
		var t0 := Time.get_ticks_usec()
		step()
		_last_step_us = Time.get_ticks_usec() - t0
		PerfStats.add("voxel step%s (%d active)" % [" native" if native_on() else "", _active.size() / 500 * 500],
			Time.get_ticks_usec() - t0)
	if world.player:
		var at := world.wrap_tile(world.world_to_tile(world.player.global_position))
		_stream_left -= delta
		if _stream_left <= 0.0:
			_stream_left = 2.0
			var t1 := Time.get_ticks_usec()
			stream_water(at)
			PerfStats.add("voxel stream", Time.get_ticks_usec() - t1)
		if ocean_refill:
			_refill_budget = minf(_refill_budget + delta * refill_tiles_per_second, refill_tiles_per_second)
			_refill_left -= delta
			if _refill_left <= 0.0:
				_refill_left = 0.25
				var t2 := Time.get_ticks_usec()
				_refill_budget -= refill_sea(at, floori(_refill_budget))
				PerfStats.add("voxel refill", Time.get_ticks_usec() - t2)
	_col_check_left -= delta
	if _col_check_left <= 0.0:
		_col_check_left = 1.0
		_check_collision_copies()
	var t3 := Time.get_ticks_usec()
	_flush_collision()
	PerfStats.add("voxel collision", Time.get_ticks_usec() - t3)


func _process(_delta: float) -> void:
	if world == null:
		return
	if _paint_view_after_load and world.player:
		_paint_view_after_load = false
		_paint_around_player()
	if not _paint.is_empty() or not _paint_bulk.is_empty():
		var t := Time.get_ticks_usec()
		_flush_paint()
		PerfStats.add("voxel paint", Time.get_ticks_usec() - t)
	queue_redraw()


## Moves a tile's cells one by one, bottom row first. True if any moved.
func _step_cells(t: Vector2i, flip: bool) -> bool:
	var moved := false
	for ly in range(N - 1, -1, -1):
		for i in N:
			var lx := i if flip else N - 1 - i
			var c := Vector2i(t.x * N + lx, t.y * N + ly)
			if _moved.has(c):
				continue
			var byte := cell(c)
			if byte == 0:
				continue
			match _behavior[byte & 15]:
				VoxelMaterial.Behavior.POWDER:
					moved = _step_powder(c, byte) or moved
				VoxelMaterial.Behavior.LIQUID:
					moved = _step_liquid(c, byte) or moved
	return moved


## The active tiles near the player, bottom up: one pass of the step.
func _pass_list() -> Array[Vector2i]:
	var list: Array[Vector2i] = _active.keys()
	# Only near the player (Phase 85); far tiles keep their place in _active.
	if world.player and sim_radius_tiles > 0:
		var at := world.wrap_tile(world.world_to_tile(world.player.global_position))
		var w := world.data.width
		list = list.filter(func(t: Vector2i) -> bool:
			return absi(posmod(t.x - at.x + w / 2, w) - w / 2) <= sim_radius_tiles and absi(t.y - at.y) <= sim_radius_tiles)
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y)
	return list


## True when the C++ step runs (the addon loaded and use_native is on).
func native_on() -> bool:
	return _native != null and use_native


## A tile's block or shape changed: the C++ step forgets what it knew of it.
func forget_terrain(t: Vector2i) -> void:
	if _native:
		_native.call("forget_kind", world.wrap_tile(t))


## For the C++ step: a tile's terrain as 0 open, 1 solid, 2 | shape << 4, 3 platform,
## plus 8 when it mustn't be remembered (land not generated yet).
func _native_kind(t: Vector2i) -> int:
	if world.data.peek_chunk(Vector2i(world.data.wrap_x(t.x) / ChunkData.SIZE, t.y / ChunkData.SIZE)) == null:
		return 9
	var k := _terrain_kind(t)
	if k == 2:
		return 2 | ((world.data.get_shape(t.x, t.y) & 7) << 4)
	return k


func _native_step() -> void:
	_native.call("configure", {
		"width_tiles": world.data.width, "height_tiles": world.data.height, "fall_cells": fall_cells,
		"water_spread": water_spread, "sand_sink_chance": sand_sink_chance, "settle_steps": settle_steps,
		"sleep_steps": sleep_steps, "solidify_piles": solidify_piles, "bubble_reach": bubble_reach, "climb_ceilings": climb_ceilings, "tiny_pocket_cells": tiny_pocket_cells, "pocket_settle_steps": pocket_settle_steps,
		"sim_radius_tiles": sim_radius_tiles, "step_budget_ms": step_budget_ms, "behavior": _behavior,
	})
	var at := Vector2i(0, -(1 << 30))
	if world.player:
		at = world.wrap_tile(world.world_to_tile(world.player.global_position))
	var out: Dictionary = _native.call("step", tiles, _active, at, _tick)
	for t: Vector2i in out["changed"]:  # woken in C++; painted and collided here
		_dirty[_chunk_of(t)] = true
		_col_dirty[t] = true
		_paint[t] = true
		_paint[Vector2i(t.x, t.y + 1)] = true
	for t: Vector2i in out["emptied"]:
		_check_block(t)
	for t: Vector2i in out["settled"]:
		_try_solidify(t)


## Starts the step's pass over (a load, tests).
func reset_pass() -> void:
	_pending.clear()
	_pending_at = 0
	if _native:
		_native.call("reset_pass")


## One simulation step over the active tiles, bottom up (a pass may take several).
func step() -> void:
	if _active.is_empty():
		return
	_tick += 1
	if native_on():
		_native_step()
		return
	_moved.clear()
	_terrain_cache.clear()
	_changed.clear()
	_in_step = true
	if _pending_at >= _pending.size():
		_pending = _pass_list()
		_pending_at = 0
	var flip := (_tick & 1) == 0
	var deadline := Time.get_ticks_usec() + int(step_budget_ms * 1000.0)
	var k := 0
	while _pending_at < _pending.size():
		k += 1
		if (k & 63) == 0 and Time.get_ticks_usec() > deadline:
			break  # the rest of the pass goes next step
		var t := _pending[_pending_at]
		_pending_at += 1
		if not _active.has(t):
			continue
		if not tiles.has(t):
			_active.erase(t)
			_check_block(t)
			continue
		var moved := false
		var fast := _fast_tile(t)
		if fast == 1:
			_active[t] = 0
			continue
		if fast == 0:
			moved = _step_cells(t, flip)
		if not _active.has(t):
			continue
		if moved:
			_active[t] = 0
			continue
		var idle := _active[t] + 1
		_active[t] = idle
		if tiny_pocket_cells > 0 and idle == pocket_settle_steps and _fill_tiny_pockets_in(t):
			continue
		if solidify_piles and idle >= settle_steps:
			_try_solidify(t)
		if idle >= sleep_steps:
			_active.erase(t)
	_in_step = false
	for t: Vector2i in _changed:
		_touched(t)
		_active[t] = 0


func _move(from: Vector2i, to: Vector2i, byte: int) -> void:
	var there := cell(to)
	_set_cell(to, byte)
	_set_cell(from, there)
	_moved[to] = true
	if there != 0:
		_moved[from] = true


## Tile-sized shortcuts: 1 = the whole tile shifted down (open space under it), 2 =
## nothing in it can move (full of solid cells on something full), 0 = go cell by cell.
func _fast_tile(t: Vector2i) -> int:
	var arr: PackedByteArray = tiles[t]
	var empties := arr.count(0)
	var below := Vector2i(t.x, t.y + 1)
	if below.y >= world.data.height:
		return 2
	var bkind: int = _terrain_cache.get(below, -1)
	if bkind < 0:
		bkind = _terrain_kind(below)
		_terrain_cache[below] = bkind
	var barr: PackedByteArray = tiles.get(below, PackedByteArray())
	var all_solid := true
	var all_static := true
	for b in arr:
		var k := _behavior[b & 15]
		if b != 0 and k == VoxelMaterial.Behavior.LIQUID:
			all_solid = false
		if b != 0 and k != VoxelMaterial.Behavior.STATIC:
			all_static = false
	if all_static:
		return 2
	# Full, and boxed in by full tiles or rock below and to the sides: nothing in it can
	# move (the inside of a pool or a pile).
	if empties == 0 and _full_or_rock(below) and _full_or_rock(Vector2i(world.data.wrap_x(t.x - 1), t.y)) \
			and _full_or_rock(Vector2i(world.data.wrap_x(t.x + 1), t.y)) \
			and _full_or_rock(Vector2i(world.data.wrap_x(t.x - 1), t.y + 1)) \
			and _full_or_rock(Vector2i(world.data.wrap_x(t.x + 1), t.y + 1)):
		return 2
	if empties == 0 and all_solid and _holds_up(below) \
			and _holds_up(Vector2i(world.data.wrap_x(t.x - 1), t.y + 1)) \
			and _holds_up(Vector2i(world.data.wrap_x(t.x + 1), t.y + 1)):
		return 2
	# Shift: the top fall_cells rows of the tile below are open and empty, and nothing
	# static in this one.
	if bkind != 0:
		return 0
	for b in arr:
		if b != 0 and _behavior[b & 15] == VoxelMaterial.Behavior.STATIC:
			return 0
	if not barr.is_empty():
		for i in fall_cells * N:
			if barr[i] != 0:
				return 0
	var out := PackedByteArray()
	out.resize(CELLS)
	var down := barr.duplicate() if not barr.is_empty() else PackedByteArray()
	if down.is_empty():
		down.resize(CELLS)
	for ly in N:
		for lx in N:
			var b := arr[ly * N + lx]
			if b == 0:
				continue
			var ny := ly + fall_cells
			if ny < N:
				out[ny * N + lx] = b
			else:
				down[(ny - N) * N + lx] = b
	if out.count(0) == CELLS:
		tiles.erase(t)
	else:
		tiles[t] = out
	tiles[below] = down
	_changed[t] = true
	_changed[below] = true
	return 1


## True when a tile is solid rock (a full solid block) or has no empty cells.
func _full_or_rock(t: Vector2i) -> bool:
	if t.y >= world.data.height:
		return true
	var kind: int = _terrain_cache.get(t, -1)
	if kind < 0:
		kind = _terrain_kind(t)
		_terrain_cache[t] = kind
	if kind == 1:
		return true
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	return arr.size() == CELLS and arr.count(0) == 0


## True when a tile is terrain-solid or full of solid cells (nothing can fall into it).
func _holds_up(t: Vector2i) -> bool:
	if t.y >= world.data.height:
		return true
	var kind: int = _terrain_cache.get(t, -1)
	if kind < 0:
		kind = _terrain_kind(t)
		_terrain_cache[t] = kind
	if kind == 1:
		return true
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.size() != CELLS or arr.count(0) > 0:
		return false
	for b in arr:
		if _behavior[b & 15] == VoxelMaterial.Behavior.LIQUID:
			return false
	return true


## Falls up to fall_cells through empty cells. Returns where it ended (c = didn't).
func _fall(c: Vector2i, byte: int) -> Vector2i:
	var to := c
	for i in fall_cells:
		if not _free(to + Vector2i.DOWN):
			break
		to += Vector2i.DOWN
	if to != c:
		_move(c, to, byte)
	return to


func _step_powder(c: Vector2i, byte: int) -> bool:
	if _fall(c, byte) != c:
		return true
	var down := c + Vector2i.DOWN
	if _liquid(down) and randf() < sand_sink_chance:
		_move(c, down, byte)
		return true
	var d := 1 if randf() < 0.5 else -1
	for dd: int in [d, -d]:
		var diag := c + Vector2i(dd, 1)
		if _terrain_blocks(c + Vector2i(dd, 0)):
			continue
		if _free(diag) or (_liquid(diag) and randf() < sand_sink_chance):
			_move(c, diag, byte)
			return true
	return false


func _step_liquid(c: Vector2i, byte: int) -> bool:
	if bubble_reach > 0 and _liquid(c + Vector2i.UP) and _free(c + Vector2i.DOWN):
		_bubble(c)
		return true
	if _fall(c, byte) != c:
		return true
	var d := 1 if randf() < 0.5 else -1
	for dd: int in [d, -d]:
		if not _terrain_blocks(c + Vector2i(dd, 0)) and _free(c + Vector2i(dd, 1)):
			_move(c, c + Vector2i(dd, 1), byte)
			return true
	for dd: int in [d, -d]:
		for k in range(1, water_spread + 1):
			var to := c + Vector2i(dd * k, 0)
			if not _free(to):
				break
			if _free(to + Vector2i.DOWN):
				_move(c, to, byte)
				return true
	if climb_ceilings and _liquid(c + Vector2i.UP):
		# Air beside us under a ceiling while the water over us reaches higher: swap, so
		# the air moves under the higher part (then rises as a bubble).
		for dd: int in [d, -d]:
			var a := c + Vector2i(dd, 0)
			if _free(a) and _ceiling(a + Vector2i.UP):
				_move(c, a, byte)
				return true
	elif climb_ceilings and _ceiling(c + Vector2i.UP):
		# Under the ceiling with air beside us: if the ceiling rises somewhere on our side
		# (water over water further along), trade places so the air walks toward it.
		for dd: int in [d, -d]:
			if _free(c + Vector2i(dd, 0)) and _rise_along(c, -dd):
				_move(c, c + Vector2i(dd, 0), byte)
				return true
	return false


## Along the ceiling row from `c` toward `dir`: water under the ceiling until the water
## reaches higher (water over water). Within water_spread cells.
func _rise_along(c: Vector2i, dir: int) -> bool:
	for k in range(1, water_spread + 1):
		var p := c + Vector2i(dir * k, 0)
		if not _liquid(p):
			return false
		if _liquid(p + Vector2i.UP):
			return true
		if not _ceiling(p + Vector2i.UP):
			return false
	return false


## True when a cell is terrain or a solid cell (a ceiling over air), not water or air.
func _ceiling(c: Vector2i) -> bool:
	return _terrain_blocks(c) or (cell(c) != 0 and not _liquid(c))


## A tile at rest: fills any tiny air pocket its water touches (Phase 85b). True if any.
func _fill_tiny_pockets_in(t: Vector2i) -> bool:
	var filled := false
	for ly in N:
		for lx in N:
			var c := Vector2i(t.x * N + lx, t.y * N + ly)
			var byte := cell(c)
			if byte == 0 or _behavior[byte & 15] != VoxelMaterial.Behavior.LIQUID:
				continue
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if _free(c + d) and _fill_tiny_pocket(c + d, byte):
					filled = true
	return filled


## The open cells joined to `start`; if there are at most tiny_pocket_cells of them and
## one sits under a ceiling (a real pocket, not a gap in moving water), fills them with
## `byte` (Phase 85b). True if filled.
func _fill_tiny_pocket(start: Vector2i, byte: int) -> bool:
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := p + d
			if seen.has(n) or not _free(n):
				continue
			seen[n] = true
			if seen.size() > tiny_pocket_cells:
				return false
			todo.append(n)
	var roofed := false
	for p: Vector2i in seen:
		roofed = roofed or _ceiling(p + Vector2i.UP)
	if not roofed:
		return false
	for p: Vector2i in seen:
		_set_cell(p, byte)
		_moved[p] = true
	return true


## Under water with open cells below (Phase 94): the column of liquid above drops into
## them as a whole (up to fall_cells), so the air goes straight to the top of the column.
func _bubble(c: Vector2i) -> void:
	var f := 0
	while f < fall_cells and _free(c + Vector2i(0, f + 1)):
		f += 1
	var length := 1
	while length < bubble_reach and _liquid(c + Vector2i(0, -length)):
		length += 1
	for i in length:  # bottom first: each cell drops f
		var src := c + Vector2i(0, -i)
		var dst := src + Vector2i(0, f)
		_set_cell(dst, cell(src))
		_moved[dst] = true
	for i in mini(f, length):
		_set_cell(c + Vector2i(0, -(length - 1) + i), 0)


# --- requests ----------------------------------------------------------------------------

## Fills a tile's empty cells with a material (dev console `water`). Returns cells added.
func request_fill(tile: Vector2i, material_id: StringName) -> int:
	if not Game.is_authority():
		return 0
	var t := world.wrap_tile(tile)
	var code := code_of(material_id)
	if code == 0 or world.data.get_block(t.x, t.y) != WorldData.AIR:
		return 0
	var n := 0
	for ly in N:
		for lx in N:
			var c := Vector2i(t.x * N + lx, t.y * N + ly)
			if cell(c) == 0:
				_set_cell(c, code | ((randi() % 16) << 4))
				n += 1
	return n


## Mining a tile of cells: takes every solid cell at once (at the material's health).
## Liquid stays. Returns true when it broke.
func request_damage(tile: Vector2i, amount: float) -> bool:
	if not Game.is_authority() or not has_minable(tile):
		return false
	var t := world.wrap_tile(tile)
	var arr: PackedByteArray = tiles[t]
	var health := 0.0
	for b in arr:
		var m := material_of(b)
		if m and m.is_solid():
			var def := world.blocks.def(world.blocks.index_of(m.block)) if m.block != &"" else null
			health = maxf(health, m.health if m.health > 0.0 else (def.health if def else 30.0))
	var done: float = _damage.get(t, 0.0) + amount
	if done < health:
		_damage[t] = done
		return false
	_damage.erase(t)
	var counts := _take_solid(t)
	var pos := world.tile_to_world(tile) + Vector2(TILE * 0.5, TILE * 0.5)
	for code: int in counts:
		var m := materials[code - 1]
		var n := int(counts[code]) / m.cells_per_item
		if m.item != &"" and n > 0:
			world.request_spawn_drop(m.item, n, pos, Vector2(randf_range(-2.0, 2.0), -4.0) * TILE)
		if not m.terrain.is_empty():
			BreakDust.spawn(world.effects, pos, ChunkRenderer.terrain_color(m.terrain))
	EventBus.sound_requested.emit(&"block_break", pos)
	return true


## Removes a tile's solid cells. Returns cell code -> how many.
func _take_solid(t: Vector2i) -> Dictionary:
	var counts := {}
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.is_empty():
		return counts
	for i in CELLS:
		var b := arr[i]
		var m := material_of(b)
		if m and m.is_solid():
			counts[b & 15] = int(counts.get(b & 15, 0)) + 1
			arr[i] = 0
	if arr.count(0) == CELLS:
		tiles.erase(t)
	else:
		tiles[t] = arr
	_touched(t)
	return counts


## How many of `item` placing its block at this tile takes: the item's `place_units`
## for an empty tile; a tile partly full of the same material (loose sand, a bitten
## Sand Bricks tile) only needs the missing cells.
func place_cost(tile: Vector2i, item: ItemData) -> int:
	var units := maxi(item.place_units, 1)
	var t := world.wrap_tile(tile)
	if not tiles.has(t) or item.places_block == &"":
		return units
	var m := material_for_block(world.blocks.index_of(item.places_block))
	if m == null:
		return units
	return maxi(units - count_in(t, m.id) * units / CELLS, 1)


## Makes room for a block: powder of the block's own material is kept (it becomes the
## block), other solid cells drop as items, liquid is pushed into the tile above.
func clear_for_block(tile: Vector2i) -> void:
	var t := world.wrap_tile(tile)
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.is_empty():
		return
	var liquid: Array[int] = []
	for b in arr:
		var m := material_of(b)
		if m and not m.is_solid():
			liquid.append(b)
	tiles.erase(t)
	_touched(t)
	var above := Vector2i(t.x, t.y - 1)
	if above.y >= 0 and world.data.get_block(above.x, above.y) == WorldData.AIR:
		for ly in range(N - 1, -1, -1):
			for lx in N:
				var c := Vector2i(above.x * N + lx, above.y * N + ly)
				if not liquid.is_empty() and cell(c) == 0:
					_set_cell(c, liquid.pop_back())


## An explosion: blocks with a voxel material (sand, Sand Bricks) turn into cells, then
## every solid cell within `radius` px of `center` is destroyed. Liquid is left.
## Returns how many cells were destroyed.
func explode(center: Vector2, radius: float) -> int:
	if not Game.is_authority():
		return 0
	var lo := Vector2i(floori((center.x - radius) / TILE), floori((center.y - radius) / TILE))
	var hi := Vector2i(floori((center.x + radius) / TILE), floori((center.y + radius) / TILE))
	var opened: Array[Vector2i] = []
	for ty in range(lo.y, hi.y + 1):
		for tx in range(lo.x, hi.x + 1):
			var mid := Vector2((tx + 0.5) * TILE, (ty + 0.5) * TILE)
			if mid.distance_to(center) <= radius + TILE * 0.71 and break_into_cells(Vector2i(tx, ty)):
				opened.append(world.wrap_tile(Vector2i(tx, ty)))
	var n := 0
	var r2 := radius * radius
	for cy in range(floori((center.y - radius) / CELL_PX), floori((center.y + radius) / CELL_PX) + 1):
		for cx in range(floori((center.x - radius) / CELL_PX), floori((center.x + radius) / CELL_PX) + 1):
			var p := Vector2((cx + 0.5) * CELL_PX, (cy + 0.5) * CELL_PX)
			if p.distance_squared_to(center) > r2:
				continue
			var c := Vector2i(cx, cy)
			var m := material_of(cell(c))
			if m and m.is_solid():
				_set_cell(c, 0)
				n += 1
	# Tiles the blast only grazed are whole blocks again.
	for t in opened:
		_restore_whole(t)
	return n


## A tile still full of one material with a block goes back to being that block.
func _restore_whole(t: Vector2i) -> void:
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.size() != CELLS or arr.count(0) > 0:
		return
	var code := arr[0] & 15
	for b in arr:
		if (b & 15) != code:
			return
	var m := material_of(code)
	var id := world.blocks.index_of(m.block) if m and m.block != &"" else -1
	if id <= 0:
		return
	tiles.erase(t)
	_touched(t)
	world.request_set_block(t, id, true)


# --- colors and drawing ------------------------------------------------------------------

func _build_palette(m: VoxelMaterial) -> void:
	var img: Image = null
	if not m.terrain.is_empty():
		var tex := load(ChunkRenderer.TERRAIN_DIR.path_join(m.terrain + ".png")) as Texture2D
		if tex:
			img = tex.get_image()
			if img.is_compressed():
				img.decompress()
	_images.append(img)
	var colors: Array[Color] = []
	if img:
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				colors.append(img.get_pixel(x, y))
		colors.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var pal := PackedColorArray()
	var lum := PackedFloat32Array()
	for i in 16:
		var c: Color
		if colors.is_empty():
			c = m.color.lightened(0.12 * (i - 8) / 8.0) if i >= 8 else m.color.darkened(0.12 * (8 - i) / 8.0)
		else:
			c = colors[int((i + 0.5) / 16.0 * colors.size())]
		pal.append(c)
		lum.append(c.get_luminance())
	_palettes.append(pal)
	_palette_lum.append(lum)


## The shade (0 to 15) closest to the material's picture at a world pixel.
func _shade_at(index: int, px: Vector2i) -> int:
	var img := _images[index]
	if img == null:
		return randi() % 16
	var c := img.get_pixel(posmod(px.x * 2 + 1, img.get_width()), posmod(px.y * 2 + 1, img.get_height()))
	var l := c.get_luminance()
	var best := 0
	var lum := _palette_lum[index]
	for i in 16:
		if absf(lum[i] - l) < absf(lum[best] - l):
			best = i
	return best


## Repaints the changed tiles into their regions' pictures: every tile changed by the
## simulation or an edit, then streamed and loaded water (`_paint_bulk`) for up to
## bulk_paint_ms (chunks that arrive in view are painted at once, see _import_chunk).
func _flush_paint() -> void:
	var touched: Dictionary[Vector2i, bool] = {}
	for t: Vector2i in _paint:
		_paint_one(t, touched, true)
	_paint.clear()
	if not _paint_bulk.is_empty():
		var deadline := Time.get_ticks_usec() + int(bulk_paint_ms * 1000.0)
		var done: Array[Vector2i] = []
		for t: Vector2i in _paint_bulk:
			if Time.get_ticks_usec() > deadline:
				break
			_paint_one(t, touched, false)
			done.append(t)
		for t in done:
			_paint_bulk.erase(t)
	for r: Vector2i in touched:
		var entry: Array = _regions[r]
		var img := entry[0] as Image
		if entry[1] == null:
			entry[1] = ImageTexture.create_from_image(img)
		else:
			(entry[1] as ImageTexture).update(img)


## Paints one tile into its region (making the region's picture when needed), and its
## rock neighbors' water fringe. `urgent` neighbors are painted now, bulk ones queued.
func _paint_one(t: Vector2i, touched: Dictionary[Vector2i, bool], urgent: bool) -> void:
	if t.y < 0 or t.y >= world.data.height:
		return
	var has := tiles.has(t)
	if has and water_fringe > 0:
		# Rock beside water gets a fringe of water painted over its edge.
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
			if not tiles.has(n) and world.data.peek_block(n.x, n.y) > 0:
				if urgent:
					if not _paint.has(n):
						_paint_rock(n, touched)
				else:
					_paint_bulk[n] = true
	var r := Vector2i(t.x / REGION, t.y / REGION)
	var entry: Array = _regions.get(r, [])
	if entry.is_empty():
		if not has and not _has_fringe(t):
			return
		var img := Image.create_empty(REGION * TILE * 2, REGION * TILE * 2, false, Image.FORMAT_RGBA8)
		entry = [img, null]
		_regions[r] = entry
	_paint_tile(entry[0] as Image, t, Vector2i((t.x - r.x * REGION) * TILE * 2, (t.y - r.y * REGION) * TILE * 2))
	touched[r] = true


## A rock tile's fringe, painted now (an urgent neighbor).
func _paint_rock(t: Vector2i, touched: Dictionary[Vector2i, bool]) -> void:
	var r := Vector2i(t.x / REGION, t.y / REGION)
	var entry: Array = _regions.get(r, [])
	if entry.is_empty():
		if not _has_fringe(t):
			return
		entry = [Image.create_empty(REGION * TILE * 2, REGION * TILE * 2, false, Image.FORMAT_RGBA8), null]
		_regions[r] = entry
	_paint_tile(entry[0] as Image, t, Vector2i((t.x - r.x * REGION) * TILE * 2, (t.y - r.y * REGION) * TILE * 2))
	touched[r] = true


## The tiles on screen (a little margin), or an empty rect without a camera.
func _view_tiles() -> Rect2i:
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp else null
	if cam == null:
		return Rect2i()
	var size := vp.get_visible_rect().size / cam.zoom
	var tl := cam.get_screen_center_position() - size * 0.5
	return Rect2i(Vector2i(floori(tl.x / TILE) - 2, floori(tl.y / TILE) - 2),
		Vector2i(ceili(size.x / TILE) + 4, ceili(size.y / TILE) + 4))


## Moves the queued (bulk) painting around the player to paint now: a screen and a bit.
func _paint_around_player() -> void:
	var at := world.wrap_tile(world.world_to_tile(world.player.global_position))
	var half := Vector2i(ceili(get_viewport().get_visible_rect().size.x / TILE * 0.5) + 8,
		ceili(get_viewport().get_visible_rect().size.y / TILE * 0.5) + 8)
	var w := world.data.width
	for t: Vector2i in _paint_bulk.keys():
		if absi(posmod(t.x - at.x + w / 2, w) - w / 2) <= half.x and absi(t.y - at.y) <= half.y:
			_paint_bulk.erase(t)
			_paint[t] = true


## True when a tile without cells is rock with water beside it (a fringe to paint).
func _has_fringe(t: Vector2i) -> bool:
	return not tiles.has(t) and not _fringe_rects(t).is_empty()


## The fringe of water to paint over a rock tile's edges: [rect in the tile's art
## pixels, color] for each edge cell of a water neighbor that touches its rock.
func _fringe_rects(t: Vector2i) -> Array:
	var out: Array = []
	if water_fringe <= 0 or world.data.peek_block(t.x, t.y) <= 0:
		return out
	var cp := CELL_PX * 2
	var size := TILE * 2
	var f := water_fringe
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
		var arr: PackedByteArray = tiles.get(n, PackedByteArray())
		if arr.is_empty():
			continue
		for k in N:
			# The neighbor's cell on the shared edge, and ours next to it.
			var their: int
			var ours: Vector2i
			var r: Rect2i
			match d:
				Vector2i.LEFT:
					their = k * N + (N - 1)
					ours = Vector2i(t.x * N, t.y * N + k)
					r = Rect2i(0, k * cp, f, cp)
				Vector2i.RIGHT:
					their = k * N
					ours = Vector2i(t.x * N + N - 1, t.y * N + k)
					r = Rect2i(size - f, k * cp, f, cp)
				Vector2i.UP:
					their = (N - 1) * N + k
					ours = Vector2i(t.x * N + k, t.y * N)
					r = Rect2i(k * cp, 0, cp, f)
				_:
					their = k
					ours = Vector2i(t.x * N + k, t.y * N + N - 1)
					r = Rect2i(k * cp, size - f, cp, f)
			var b := arr[their]
			if b == 0 or _behavior[b & 15] != VoxelMaterial.Behavior.LIQUID or not _terrain_blocks(ours):
				continue
			var col := _palettes[(b & 15) - 1][8]
			col.a = water_alpha
			out.append([r, col])
	return out


func _paint_tile(img: Image, t: Vector2i, at: Vector2i) -> void:
	var size := TILE * 2
	img.fill_rect(Rect2i(at, Vector2i(size, size)), Color(0, 0, 0, 0))
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if arr.is_empty():
		for f: Array in _fringe_rects(t):
			var r: Rect2i = f[0]
			img.fill_rect(Rect2i(at + r.position, r.size), f[1])
		return
	var cp := CELL_PX * 2  # a cell's art pixels
	# Deep water (a full tile of it under more water): one fill, no surface to draw.
	if arr.count(0) == 0 and _behavior[arr[0] & 15] == VoxelMaterial.Behavior.LIQUID:
		var above: PackedByteArray = tiles.get(Vector2i(t.x, t.y - 1), PackedByteArray())
		if above.size() == CELLS and above[12] != 0 and _behavior[above[12] & 15] == VoxelMaterial.Behavior.LIQUID:
			var uniform := true
			for b in arr:
				if (b & 15) != (arr[0] & 15):
					uniform = false
					break
			if uniform:
				var col := _palettes[(arr[0] & 15) - 1][8]
				col.a = water_alpha
				img.fill_rect(Rect2i(at, Vector2i(size, size)), col)
				return
	for i in CELLS:
		var b := arr[i]
		if b == 0:
			continue
		var code := (b & 15) - 1
		if code < 0 or code >= materials.size():
			continue
		var m := materials[code]
		var lx := i % N
		var ly := i / N
		var o := at + Vector2i(lx * cp, ly * cp)
		var src := _images[code]
		if m.behavior == VoxelMaterial.Behavior.LIQUID or src == null:
			var col := _palettes[code][b >> 4]
			if m.behavior == VoxelMaterial.Behavior.LIQUID:
				col.a = water_alpha
				var above := Vector2i(t.x * N + lx, t.y * N + ly - 1)
				if cell(above) == 0 and not _terrain_blocks(above):
					col = col.lightened(0.35)  # the surface
			else:
				col = Color(col.r * cell_shade, col.g * cell_shade, col.b * cell_shade, col.a)
			img.fill_rect(Rect2i(o, Vector2i(cp, cp)), col)
			continue
		# Static cells show the texture where they are (bricks stay lined up); loose
		# grains carry their own patch of it (picked by the shade), so they keep their
		# look as they move.
		var origin: Vector2i
		if m.behavior == VoxelMaterial.Behavior.STATIC:
			origin = Vector2i((t.x * TILE + lx * CELL_PX) * 2, (t.y * TILE + ly * CELL_PX) * 2)
		else:
			var k := b >> 4
			origin = Vector2i((k * 37) % 31 * cp, (k * 53) % 29 * cp)
		var w := src.get_width()
		var h := src.get_height()
		for py in cp:
			for px in cp:
				var c := src.get_pixel(posmod(origin.x + px, w), posmod(origin.y + py, h))
				img.set_pixel(o.x + px, o.y + py, Color(c.r * cell_shade, c.g * cell_shade, c.b * cell_shade, c.a))


func _draw() -> void:
	if world == null:
		return
	# Only the regions on screen (Phase 85: the sea keeps hundreds loaded).
	var view := _view_tiles()
	var cull := view.size.x > 0
	var vr := Rect2(view.position * TILE, view.size * TILE).grow(REGION * TILE)
	var t0 := Time.get_ticks_usec()
	for r: Vector2i in _regions:
		var entry: Array = _regions[r]
		if entry[1] == null:
			continue
		var x := world.near_player_x(r.x * REGION * TILE)
		var rect := Rect2(x, r.y * REGION * TILE, REGION * TILE, REGION * TILE)
		if cull and not vr.intersects(rect):
			continue
		draw_texture_rect(entry[1] as Texture2D, rect, false)
	PerfStats.add("voxel draw", Time.get_ticks_usec() - t0)


# --- collision ---------------------------------------------------------------------------

func _cell_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(CELL_PX, CELL_PX)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)  # "world", like solid blocks
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	var img := Image.create_empty(CELL_PX, CELL_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(CELL_PX, CELL_PX)
	ts.add_source(src, 0)
	src.create_tile(Vector2i.ZERO)
	var td := src.get_tile_data(Vector2i.ZERO, 0)
	td.add_collision_polygon(0)
	var h := CELL_PX / 2.0
	td.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))
	return ts


## The world copy (in tiles) of a tile closest to the player.
func _copy_x(t: Vector2i) -> int:
	return roundi(world.near_player_x(t.x * TILE) / TILE)


func _flush_collision() -> void:
	if _col_dirty.is_empty():
		return
	for t: Vector2i in _col_dirty:
		var old_x: int = _col_x.get(t, t.x)
		for ly in N:
			for lx in N:
				_collision.erase_cell(Vector2i(old_x * N + lx, t.y * N + ly))
		_col_x.erase(t)
		var arr: PackedByteArray = tiles.get(t, PackedByteArray())
		if arr.is_empty():
			continue
		var x := _copy_x(t)
		var any := false
		for i in CELLS:
			var m := material_of(arr[i])
			if m and m.is_solid():
				_collision.set_cell(Vector2i(x * N + i % N, t.y * N + i / N), 0, Vector2i.ZERO)
				any = true
		if any:
			_col_x[t] = x
	_col_dirty.clear()


## Moves collision to the world copy next to the player when the player crosses the wrap.
func _check_collision_copies() -> void:
	for t: Vector2i in _col_x:
		if _col_x[t] != _copy_x(t):
			_col_dirty[t] = true


# --- saving ------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	if tiles.is_empty() and _imported.is_empty():
		return {}
	var names: Array[String] = []
	for m in materials:
		names.append(String(m.id))
	var out := {}
	var skip: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in _imported:
		if is_pristine(c):
			skip[c] = true  # the generator makes it again
	for t: Vector2i in tiles:
		if skip.has(_chunk_of(t)):
			continue
		var arr: PackedByteArray = tiles[t]
		# A tile all of one material is saved as just its code (the shades are random).
		var code := arr[0] & 15
		var same := arr.count(0) == 0
		if same:
			for b in arr:
				if (b & 15) != code:
					same = false
					break
		out["%d,%d" % [t.x, t.y]] = code if same else arr
	var done: Array[String] = []
	for c: Vector2i in _imported:
		if not skip.has(c):
			done.append("%d,%d" % [c.x, c.y])
	return {"materials": names, "tiles": out, "imported": done}


func from_dict(d: Dictionary) -> void:
	reset_pass()
	if d.is_empty():
		return
	_paint_view_after_load = true
	var names: Array = d.get("materials", [])
	var remap := PackedByteArray()
	remap.resize(16)
	for i in names.size():
		if i < 15:
			remap[i + 1] = code_of(StringName(names[i]))
	var saved: Dictionary = d.get("tiles", {})
	for key: String in saved:
		var parts := key.split(",")
		var bytes: Variant = saved[key]
		if bytes is int:
			var whole := PackedByteArray()
			whole.resize(CELLS)
			for k in CELLS:
				whole[k] = int(bytes) | ((randi() % 16) << 4)
			bytes = whole
		if parts.size() != 2 or not bytes is PackedByteArray or (bytes as PackedByteArray).size() != CELLS:
			continue
		var arr := (bytes as PackedByteArray).duplicate()
		for i in CELLS:
			if arr[i] != 0:
				var code := remap[arr[i] & 15]
				arr[i] = (code | (arr[i] & 0xF0)) if code > 0 else 0
		if arr.count(0) < CELLS:
			var t := Vector2i(int(parts[0]), int(parts[1]))
			tiles[t] = arr
			# Quiet: it was at rest when saved (what was still moving starts again
			# when anything near it changes).
			_paint_bulk[t] = true
			_col_dirty[t] = true
	for key: String in d.get("imported", []):
		var parts := key.split(",")
		if parts.size() == 2:
			var c := Vector2i(int(parts[0]), int(parts[1]))
			_imported[c] = true
			_dirty[c] = true  # it was saved because it changed: keep saving it
