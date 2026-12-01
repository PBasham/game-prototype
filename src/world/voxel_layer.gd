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
## Phase 97: water is an amount per tile, like Terraria (see "water" below): it pours
## down, flows sideways as a body (the pipe model below), never moves up, and is drawn as cells.
## Units per cell; a full tile holds 16 cells (256 units).
const UNIT := 16
const FULL := 256
## Steps with no water moving before a tile of water stops being simulated.
@export var water_sleep_steps := 20
## The sea never runs out: its tiles (where the generator put sea water) stay full.
@export var ocean_endless := true
## Salt water sinks under fresh water: units that swap places a step.
@export var salt_sink_units := 16
## Phase 98, Terraria's flow: passes over the moving water each step. Each pass a tile
## falls, then evens out with up to `water_reach` tiles each side, so a flood front moves
## up to that many tiles a pass. More passes = faster floods and flatter water.
@export_range(1, 8) var water_passes := 1
@export_range(1, 3) var water_reach := 2
## Resting water in a row is evened out exactly up to this many tiles at once (Phase 97b).
@export var settle_max_run := 512
## Phase 106, light momentum: water that spills sideways onto open space keeps going that
## way for this many tiles while it falls (a jet arcs and splashes out instead of
## dropping straight down). 0 = none (pure Terraria). Pools still level the same.
@export_range(0, 8) var momentum_tiles := 3
## Phase 111: water falling into open air (an empty tile with room under it) leaves the
## tiles as drops (a 2x2-pixel pixel, 16 units each) that fly with gravity and go back
## into the tile they land in. Needs the C++ water step (the GDScript one falls as tiles).
@export var pour_pixels := true
## Drop gravity and top speed (world pixels a step, a step a physics frame).
@export var drop_gravity := 0.12
@export var drop_max_speed := 4.0
## Sideways push leaving an edge, per full tile of water beside it (pixels a step).
@export var drop_launch_speed := 1.5
## Most drops in the air; past this, water falls as tiles again.
@export var max_drops := 20000
## Phase 111: drawn water eases to its real amount this many units a step (a full tile is
## 256), so tiles fill and empty smoothly instead of popping. 0 = no easing.
@export var water_ease_units := 32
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
## Water's opacity.
@export_range(0.0, 1.0) var water_alpha := 0.72
## How far (art pixels, 2 a world pixel) water reaches into the rock beside it, to fill
## the rounded edges the terrain shader cuts out of natural blocks.
@export_range(0, 6) var fringe_px := 3
## Most milliseconds a frame spends repainting changed water (the rest waits a frame).
@export var paint_budget_ms := 6.0
## Generated water nothing has touched (a pristine chunk) is dropped from memory this far
## from the player (tiles, either axis) and put back from the generator within
## water_load_tiles. It isn't saved either: the generator makes it again.
@export var water_unload_tiles := 192
@export var water_load_tiles := 144
## Seconds between those checks (Phase 98b: was 2, which flying fast outran).
@export var stream_interval := 0.25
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
## Phase 94: the step in C++ (addons/voxel_native) when it's there; off = the GDScript
## step below (kept until the native one is confirmed).
@export var use_native := true

var world: World
## Index + 1 = a cell's material code.
var materials: Array[VoxelMaterial] = []
## Wrapped tile -> 16 cell bytes (row by row, top row first).
var tiles: Dictionary[Vector2i, PackedByteArray] = {}
## Phase 97: water per tile, fresh | salt << 9 (units, UNIT a cell). Sand and bricks stay
## cells in `tiles`; water fills the open cells under them.
var water: Dictionary[Vector2i, int] = {}
var _wactive: Dictionary[Vector2i, int] = {}
## Phase 106: sideways momentum of falling water (tile -> direction x tiles left).
var _wmom: Dictionary[Vector2i, int] = {}
var _wpending: Array[Vector2i] = []
var _wpending_at := 0
## Passes so far (its parity sets the direction).
var _wpass := 0
## Tiles changed this step, with their water before it (to repaint only what shows).
var _wchanged: Dictionary[Vector2i, int] = {}
var _in_wstep := false
var _water_native: RefCounted
## Phase 97e: draws the water on the GPU (see WaterView).
var water_view: WaterView
## Phase 100: droplets and splashes where water pours (see WaterFx).
var water_fx: WaterFx
var water_ripples: WaterRipples
var _last_paint_us := 0
## The flow on each tile's right edge (units a step, + to the right).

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
## Phase 111: draws the falling drops (MultiMesh from WaterStep.drops_buffer).
var drops_view: MultiMeshInstance2D
var _drops_capacity := 0
## Imported chunks whose cells changed since (saved; never dropped).
var _dirty: Dictionary[Vector2i, bool] = {}
## Pristine chunks dropped while far away, put back when the player comes near.
var _unloaded: Dictionary[Vector2i, bool] = {}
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
	water_view = WaterView.new()
	water_view.name = "WaterView"
	water_view.layer = self
	var fresh_pal := _palettes[code_of(&"water") - 1]
	var salt_pal := _palettes[code_of(&"salt_water") - 1]
	water_view.set_look(fresh_pal[8], salt_pal[8], water_alpha)
	add_child(water_view)
	water_fx = WaterFx.new()
	water_fx.name = "WaterFx"
	water_fx.layer = self
	add_child(water_fx)
	drops_view = MultiMeshInstance2D.new()
	drops_view.name = "WaterDrops"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.center_offset = Vector3(1, 1, 0)
	mm.mesh = quad
	drops_view.multimesh = mm
	add_child(drops_view)
	water_ripples = WaterRipples.new()
	water_ripples.name = "WaterRipples"
	water_ripples.layer = self
	add_child(water_ripples)
	_collision = TileMapLayer.new()
	_collision.name = "VoxelCollision"
	_collision.visible = false
	_collision.tile_set = _cell_tileset()
	add_child(_collision)
	world.block_changed.connect(_on_block_changed)
	if ClassDB.class_exists(&"VoxelStep"):
		_native = ClassDB.instantiate(&"VoxelStep")
		_native.call("set_kind_provider", _native_kind)
	if ClassDB.class_exists(&"WaterStep"):
		_water_native = ClassDB.instantiate(&"WaterStep")
		_water_native.call("set_kind_provider", _native_kind)
		_water_native.call("configure", {"width_tiles": world.data.width, "height_tiles": world.data.height,
			"fringe_px": fringe_px})
		water_view.native = _water_native  # Phase 106: the picture's data lives there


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


## True when water is at this world point (where its tile's water is drawn).
func liquid_at(p: Vector2) -> bool:
	var c := Vector2i(floori(p.x / CELL_PX), floori(p.y / CELL_PX))
	var t := _tile_of(c)
	var v: int = water.get(t, 0)
	if v == 0:
		return false
	if _fresh(v) + _salt(v) >= FULL:
		return true  # a full tile: the common case, and called a lot (sea plants, swimming)
	var s := _water_shape(t)
	var ax := floori(p.x * 2.0) - floori(p.x / TILE) * TILE * 2  # art pixel in the tile
	var ay := floori(p.y * 2.0) - floori(p.y / TILE) * TILE * 2
	if (open_mask(t) >> ((ay / 4) * N + ax / 4)) & 1 == 0:
		return false
	if s[0] == 2:
		return ax >= s[3] and ax < s[4]
	return (s[1] >> ay) & 1 == 1


## Cells of water of a kind (`water` or `salt_water`) in a box of tiles.
func liquid_in(tiles_rect: Rect2i, material_id: StringName = &"water") -> int:
	var n := 0
	for y in range(tiles_rect.position.y, tiles_rect.end.y):
		for x in range(tiles_rect.position.x, tiles_rect.end.x):
			n += count_in(Vector2i(x, y), material_id)
	return n


## Takes up to `count` cells of water of a kind from a box of tiles, top tiles first.
## Returns how many it took.
func take_liquid(tiles_rect: Rect2i, count: int, material_id: StringName = &"water") -> int:
	if not Game.is_authority() or count <= 0:
		return 0
	var salt := material_id == &"salt_water"
	var want := count * UNIT
	for y in range(tiles_rect.position.y, tiles_rect.end.y):
		for x in range(tiles_rect.position.x, tiles_rect.end.x):
			if want <= 0:
				break
			var t := world.wrap_tile(Vector2i(x, y))
			var v: int = water.get(t, 0)
			var have := _salt(v) if salt else _fresh(v)
			var take := mini(have, want)
			if take > 0:
				want -= take
				if salt:
					_set_water(t, _fresh(v), _salt(v) - take)
				else:
					_set_water(t, _fresh(v) - take, _salt(v))
	return count - ceili(want / float(UNIT))


## Pours up to `count` cells of water of a kind into a box of tiles, bottom first.
## Returns how many it poured.
func pour_liquid(tiles_rect: Rect2i, count: int, material_id: StringName = &"water") -> int:
	if not Game.is_authority() or count <= 0:
		return 0
	var salt := material_id == &"salt_water"
	var left := count * UNIT
	for y in range(tiles_rect.end.y - 1, tiles_rect.position.y - 1, -1):
		for x in range(tiles_rect.position.x, tiles_rect.end.x):
			if left <= 0:
				break
			var t := world.wrap_tile(Vector2i(x, y))
			if world.data.get_block(t.x, t.y) != WorldData.AIR:
				continue
			var v: int = water.get(t, 0)
			var add := mini(left, capacity(t) - _fresh(v) - _salt(v))
			if add > 0:
				left -= add
				if salt:
					_set_water(t, _fresh(v), _salt(v) + add)
				else:
					_set_water(t, _fresh(v) + add, _salt(v))
	return count - ceili(left / float(UNIT))


## Cells of anything but liquid in a tile (what mining takes).
func has_minable(tile: Vector2i) -> bool:
	var arr: PackedByteArray = tiles.get(world.wrap_tile(tile), PackedByteArray())
	for b in arr:
		if b != 0 and material_of(b).is_solid():
			return true
	return false


## Cells of a material in a tile: sand and bricks counted, water rounded from its amount.
func count_in(tile: Vector2i, material_id: StringName) -> int:
	var t := world.wrap_tile(tile)
	if material_id == &"water":
		return roundi(_fresh(water.get(t, 0)) / float(UNIT))
	if material_id == &"salt_water":
		return roundi(_salt(water.get(t, 0)) / float(UNIT))
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	var code := code_of(material_id)
	var n := 0
	for b in arr:
		if b != 0 and (b & 15) == code:
			n += 1
	return n


# --- water (Phase 97) --------------------------------------------------------------------
# An amount per tile, like Terraria: each step a tile pushes out what no longer fits (sand
# or a block came in), pours down what the tile below can take, lets salt sink under
# fresh, then flows sideways as a body (the pipe model). It never moves up, so a room
# dug up from under water stays dry. The sea's own tiles stay full (endless).

static func _fresh(v: int) -> int:
	return v & 511


static func _salt(v: int) -> int:
	return (v >> 9) & 511


## Cells a tile has room for (no terrain, no sand), one bit each (bit = ly * 4 + lx).
func open_mask(t: Vector2i) -> int:
	var kind := _terrain_kind(t)
	if kind == 1:
		return 0
	var mask := 0xFFFF
	if kind == 2:
		var s := world.data.get_shape(t.x, t.y) & 7
		for i in CELLS:
			if in_shape(s, Vector2((i % N) * CELL_PX + 1.0, (i / N) * CELL_PX + 1.0)):
				mask &= ~(1 << i)
	elif kind == 3:
		mask &= ~0xF  # a platform's top row
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	if not arr.is_empty():
		for i in CELLS:
			if arr[i] != 0:
				mask &= ~(1 << i)
	return mask


const _NIBBLE_BITS := [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4]


static func _bits(m: int) -> int:
	return _NIBBLE_BITS[m & 15] + _NIBBLE_BITS[(m >> 4) & 15] + _NIBBLE_BITS[(m >> 8) & 15] + _NIBBLE_BITS[(m >> 12) & 15]


## Units of water a tile can hold.
func capacity(t: Vector2i) -> int:
	return _bits(open_mask(t)) * UNIT


func water_units(t: Vector2i) -> int:
	var v: int = water.get(world.wrap_tile(t), 0)
	return _fresh(v) + _salt(v)


## How a tile's water is drawn (Phase 97b, Terraria style), in the tile's 16x16 art pixels
## (a unit is an art pixel): [kind, rows, salt rows, x0, x1]. Kind 1, resting: the art rows
## it fills (bit = row, 0 the top), whole rows from the bottom up through the open cells,
## so neighbors at the same level draw one flat surface. Kind 2, pouring (room below): a
## column x0..x1 the whole height, as wide as there is water, reaching over to any water
## beside it (a wide fall is a sheet). Salt rows: the bottom rows its salt fills. Kind 0: none.
func _water_shape(t: Vector2i) -> PackedInt32Array:
	var v: int = water.get(t, 0)
	var a := _fresh(v) + _salt(v)
	if a <= 0:
		return PackedInt32Array([0, 0, 0, 0, 0])
	var open := open_mask(t)
	if _pours(t):
		var w := clampi(roundi(a / 16.0), 2, 16)
		var x0 := (16 - w) / 2
		var x1 := x0 + w
		if water.has(Vector2i(world.data.wrap_x(t.x - 1), t.y)):
			x0 = 0  # water beside it: one sheet
		if water.has(Vector2i(world.data.wrap_x(t.x + 1), t.y)):
			x1 = 16
		return PackedInt32Array([2, 0xFFFF, 0xFFFF if _salt(v) * 2 > a else 0, x0, x1])
	# Level neighbors differ by a unit at most (settled rows): draw them at the higher one,
	# so a unit's difference never shows as a step in the surface.
	for n: Vector2i in [Vector2i(world.data.wrap_x(t.x - 1), t.y), Vector2i(world.data.wrap_x(t.x + 1), t.y)]:
		var na := water_units(n)
		if na == a + 1 and not _pours(n):
			a = na
	return PackedInt32Array([1, _fill_rows(open, a), _fill_rows(open, _salt(v)), 0, 16])


## True when a tile's water is drawn pouring down: not full, and at least two cells of
## room below (Phase 97f: a nearly full tile below doesn't turn a few drops above it into
## a tall column that flickers on a lake's surface).
func _pours(t: Vector2i) -> bool:
	# Phase 102: a full tile falling pours too (drawn as rushing water, not a block).
	if not water.has(t):
		return false
	var below := Vector2i(t.x, t.y + 1)
	return below.y < world.data.height and capacity(below) - water_units(below) >= 2 * UNIT


## The art rows `amount` fills from the bottom through a tile's open cells (whole rows: a
## row is filled when at least half its open pixels' worth is left).
static func _fill_rows(open: int, amount: int) -> int:
	var rows := 0
	var left := amount
	for row in range(15, -1, -1):
		var cells := (open >> ((row / 4) * N)) & 15
		var px := 4 * _bits(cells)
		if px == 0:
			continue
		if left * 2 < px:
			break
		rows |= 1 << row
		left -= px
	return rows


## Units of water in a packed amount (fresh and salt together).
static func _total(v: int) -> int:
	return _fresh(v) + _salt(v)


## Sets a tile's water (units of each), marking what changed.
func _set_water(t: Vector2i, fresh: int, salt: int) -> void:
	fresh = maxi(fresh, 0)
	salt = maxi(salt, 0)
	var old: int = water.get(t, 0)
	if fresh + salt == 0:
		if not water.has(t):
			return
		water.erase(t)
	else:
		water[t] = fresh | (salt << 9)
	_dirty[_chunk_of(t)] = true
	if _in_wstep:
		if not _wchanged.has(t):
			_wchanged[t] = old
	else:
		_water_touched(t, old)


## A tile's water changed (from `old`, packed; -1 unknown): it and its neighbors move
## again, and what looks different is repainted (Phase 97c: a change that doesn't show,
## like a lake sloshing by a few units, repaints nothing).
func _water_touched(t: Vector2i, old := -1) -> void:
	_wake_water(t)
	_repaint_water(t, old, water.get(t, 0))


func _repaint_water(t: Vector2i, old: int, now: int) -> void:
	var below := Vector2i(t.x, t.y + 1)
	var above := Vector2i(t.x, t.y - 1)
	var left := Vector2i(world.data.wrap_x(t.x - 1), t.y)
	var right := Vector2i(world.data.wrap_x(t.x + 1), t.y)
	if old < 0:
		for n: Vector2i in [t, below, above, left, right]:
			_paint[n] = true
		return
	var oa := _fresh(old) + _salt(old)
	var na := _fresh(now) + _salt(now)
	if oa == na and _salt(old) == _salt(now):
		return
	var cap := capacity(t)
	var emptied := (oa == 0) != (na == 0)
	var pours := na > 0 and _falls(t)
	if pours and water_fx and _pours(t):
		water_fx.add_pour(t)
	# Its own picture: rows drawn, salt rows, or a pouring column's width.
	if emptied or pours or (oa + 8) / 16 != (na + 8) / 16 or (oa + 9) / 16 != (na + 9) / 16 \
			or (_salt(old) + 8) / 16 != (_salt(now) + 8) / 16 or (oa == cap) != (na == cap):
		_paint[t] = true
	# Above: whether it pours (this tile full or not).
	if (oa >= cap) != (na >= cap) or emptied:
		_paint[above] = true
	# Below: its surface line (covered by this water or not).
	if (oa >= 8) != (na >= 8) or emptied or pours:
		_paint[below] = true
	# Beside: sheets join water beside them, and level neighbors draw a unit higher.
	for n: Vector2i in [left, right]:
		if emptied or pours:
			_paint[n] = true
			continue
		# A level neighbor is drawn a unit higher when this tile is: only that can show.
		var nu := water_units(n)
		if nu > 0 and (nu + 1 == oa or nu + 1 == na) and (nu + 8) / 16 != (nu + 9) / 16:
			_paint[n] = true


func _wake_water(t: Vector2i) -> void:
	for d: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
		if n.y >= 0 and n.y < world.data.height and water.has(n):
			_wactive[n] = 0
	if water.has(t) or is_sea_source(t):
		_wactive[t] = 0  # an emptied sea tile too: it fills back up


## True for a tile of the sea itself (where the generator put sea water): it stays full.
func is_sea_source(t: Vector2i) -> bool:
	if not ocean_endless:
		return false
	var c := world.data.peek_chunk(Vector2i(t.x / ChunkData.SIZE, t.y / ChunkData.SIZE))
	if c == null or c.water.is_empty():
		return false
	return c.water[(t.y % ChunkData.SIZE) * ChunkData.SIZE + (t.x % ChunkData.SIZE)] == 2


## One water step over the active tiles, bottom up (a pass may take several steps).
func water_step() -> void:
	if _wactive.is_empty() and not (native_on() and _water_native and bool(_water_native.call("busy"))):
		return
	if native_on() and _water_native:
		_native_water_step()
		return
	_in_wstep = true
	_wchanged.clear()
	var deadline := Time.get_ticks_usec() + int(step_budget_ms * 1000.0)
	var k := 0
	var passes := 0
	var seen: Dictionary[Vector2i, bool] = {}
	var moved: Dictionary = {}
	while true:
		if _wpending_at >= _wpending.size():
			if passes >= water_passes:
				break
			_wpass += 1
			_wpending = _pass_from(_wactive, (_wpass & 1) == 0)
			_wpending_at = 0
			passes += 1
			if _wpending.is_empty():
				break
		k += 1
		if (k & 63) == 0 and Time.get_ticks_usec() > deadline:
			break  # the rest of the pass goes next step
		var t := _wpending[_wpending_at]
		_wpending_at += 1
		if not _wactive.has(t):
			continue
		if not water.has(t):
			var room := capacity(t) if is_sea_source(t) and world.data.get_block(t.x, t.y) == WorldData.AIR else 0
			if room > 0:
				_set_water(t, 0, room)  # the sea doesn't run out
				_wactive[t] = 0
			else:
				_wactive.erase(t)
			continue
		seen[t] = true
		if _flow(t, (_wpass & 1) == 0):
			moved[t] = true
	var done: Array[Vector2i] = []
	done.assign(seen.keys())
	_settle_runs(done, moved)
	for t in done:
		if not _wactive.has(t):
			continue
		if moved.has(t):
			_wactive[t] = 0
			continue
		var idle := _wactive[t] + 1
		_wactive[t] = idle
		if idle >= water_sleep_steps:
			_wactive.erase(t)
			if water_units(t) < UNIT and _alone(t):
				_set_water(t, 0, 0)  # a lone drop under a cell dries up
	_in_wstep = false
	var deltas: Dictionary[Vector2i, int] = {}
	for t: Vector2i in _wchanged:
		deltas[t] = _total(water.get(t, 0)) - _total(_wchanged[t])
		_water_touched(t, _wchanged[t])
	if water_fx:
		water_fx.flow(deltas)


## The active tiles of `set` near the player, bottom row first.
func _pass_from(set: Dictionary, rightward: bool) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	list.assign(set.keys())
	if world.player and sim_radius_tiles > 0:
		var at := world.wrap_tile(world.world_to_tile(world.player.global_position))
		var w := world.data.width
		list = list.filter(func(t: Vector2i) -> bool:
			return absi(posmod(t.x - at.x + w / 2, w) - w / 2) <= sim_radius_tiles and absi(t.y - at.y) <= sim_radius_tiles)
	# Phase 106: water above a tile that's falling falls in the same pass, so a body of
	# water drops as one instead of peeling off a row a step (stripes).
	var seen: Dictionary[Vector2i, bool] = {}
	for t in list:
		seen[t] = true
	var above_falling: Array[Vector2i] = []
	for t in list:
		if not water.has(t) or not _falls(t):
			continue
		var u := Vector2i(t.x, t.y - 1)
		while u.y >= 0 and water.has(u) and not seen.has(u):
			seen[u] = true
			above_falling.append(u)
			set[u] = 0
			u.y -= 1
	list.append_array(above_falling)
	# Bottom row first; along a row, left to right one pass and right to left the next.
	list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y > b.y
		return a.x < b.x if rightward else a.x > b.x)
	return list


## One tile's water moves. True if anything changed.
func _flow(t: Vector2i, flip: bool) -> bool:
	var v: int = water.get(t, 0)
	var f := _fresh(v)
	var s := _salt(v)
	var cap := capacity(t)
	var changed := false
	var above := Vector2i(t.x, t.y - 1)
	var below := Vector2i(t.x, t.y + 1)
	var sides: Array[Vector2i] = [Vector2i(world.data.wrap_x(t.x - 1), t.y), Vector2i(world.data.wrap_x(t.x + 1), t.y)]
	if flip:
		sides.reverse()
	# Too much for the room it has (sand or a block came in): up first, then sideways.
	if f + s > cap:
		for n: Vector2i in [above] + sides:
			var extra := f + s - cap
			if extra <= 0 or n.y < 0:
				break
			var room := capacity(n) - water_units(n)
			var give := mini(extra, room)
			if give > 0:
				var gf := mini(f, give)  # fresh is lighter: it goes first
				_add_water(n, gf, give - gf)
				f -= gf
				s -= give - gf
		if f + s > cap:  # nowhere to go: it's squeezed out
			var over := f + s - cap
			var df := mini(f, over)
			f -= df
			s -= over - df
		changed = true
	# The sea stays full.
	if f + s < cap and is_sea_source(t):
		s += cap - f - s
		changed = true
	# Phase 106 momentum: still moving sideways, it falls on a slant (if there's room).
	var mv: int = _wmom.get(t, 0)
	if mv != 0 and f + s > 0 and below.y < world.data.height:
		var d := signi(mv)
		var side := Vector2i(world.data.wrap_x(t.x + d), t.y)
		var diag := Vector2i(side.x, t.y + 1)
		var droom := capacity(diag) - water_units(diag)
		if capacity(side) > 0 and droom > 0:
			var dm := mini(f + s, droom)
			var dms := mini(s, dm)
			_add_water(diag, dm - dms, dms)
			s -= dms
			f -= dm - dms
			if absi(mv) > 1:
				_wmom[diag] = mv - d
			changed = true
	# Down: as much as fits; salt (heavier) first.
	if below.y < world.data.height and f + s > 0:
		var room := capacity(below) - water_units(below)
		if room > 0:
			var m := mini(f + s, room)
			var ms := mini(s, m)
			_add_water(below, m - ms, ms)
			s -= ms
			f -= m - ms
			changed = true
		elif s > 0 and salt_sink_units > 0:
			# Salt sinks under fresh: swap some with the fresh water below.
			var bv: int = water.get(below, 0)
			var swap := mini(mini(s, _fresh(bv)), salt_sink_units)
			if swap > 0:
				_set_water(below, _fresh(bv) - swap, _salt(bv) + swap)
				s -= swap
				f += swap
				changed = true
	# Sideways, Terraria's way: even out with up to water_reach tiles each side at once.
	if f + s > 0 and not _falls(t):
		var spread := _spread(t, f, s)
		if spread[2]:
			f = spread[0]
			s = spread[1]
			changed = true
	if changed:
		_set_water(t, f, s)
	if _wmom.has(t) and (f + s == 0 or not _falls(t)):
		_wmom.erase(t)  # landed (or gone): no more slant
	return changed


## Terraria's sideways rule: `t` (holding f fresh, s salt) and the open tiles beside it,
## up to water_reach each side, all take the average. Thin water (under two cells) doesn't
## spread onto dry ground, only off an edge or over water. Returns [f, s, changed].
func _spread(t: Vector2i, f: int, s: int) -> Array:
	var a := f + s
	var cells: Array[Vector2i] = []
	var amounts: Array[int] = []
	var salts: Array[int] = []
	var thin := a < 2 * UNIT
	var lefts: Array[Vector2i] = []
	for dir: int in [-1, 1]:
		for k in range(1, water_reach + 1):
			var n := Vector2i(world.data.wrap_x(t.x + dir * k), t.y)
			if capacity(n) <= 0:
				break
			if water_units(n) == 0 and thin and not _falls(n) and not _on_water(n):
				break
			if dir < 0:
				lefts.push_front(n)
			else:
				cells.append(n)
	var rights := cells
	cells = lefts.duplicate()
	cells.append(t)
	cells.append_array(rights)
	if cells.size() < 2:
		return [f, s, false]
	var total := 0
	var salt_total := 0
	var lo := 1 << 30
	var hi := 0
	for n in cells:
		var v: int = water.get(n, 0) if n != t else (f | (s << 9))
		var u := _fresh(v) + _salt(v)
		amounts.append(u)
		salts.append(_salt(v))
		total += u
		salt_total += _salt(v)
		lo = mini(lo, u)
		hi = maxi(hi, u)
	if hi - lo <= 1:
		return [f, s, false]  # level already
	# Everyone gets the average (a tile that can't hold it keeps what fits; the rest goes
	# to the others); the leftover units go to the tiles that had the most.
	var count := cells.size()
	var order: Array[int] = []
	for i in count:
		order.append(i)
	order.sort_custom(func(x: int, y: int) -> bool:
		return amounts[x] > amounts[y] if amounts[x] != amounts[y] else x < y)
	var targets: Array[int] = []
	targets.resize(count)
	var left := total
	var open_n := count
	var caps: Array[int] = []
	for n in cells:
		caps.append(capacity(n))
	var fixed: Array[bool] = []
	fixed.resize(count)
	fixed.fill(false)
	var again := true
	while again:
		again = false
		var share := left / maxi(open_n, 1)
		for i in count:
			if not fixed[i] and caps[i] < share:
				fixed[i] = true
				targets[i] = caps[i]
				left -= caps[i]
				open_n -= 1
				again = true
	var base := left / maxi(open_n, 1)
	var extra := left - base * open_n
	for i in order:
		if fixed[i]:
			continue
		targets[i] = base + (1 if extra > 0 else 0)
		if extra > 0:
			extra -= 1
	# Salt in proportion (it never turns fresh).
	var new_salt: Array[int] = []
	var salt_left := salt_total
	for i in count:
		var si := (targets[i] * salt_total) / total if total > 0 else 0
		new_salt.append(si)
		salt_left -= si
	for i in order:
		if salt_left <= 0:
			break
		if new_salt[i] < targets[i]:
			new_salt[i] += 1
			salt_left -= 1
	var mine := [f, s, false]
	for i in count:
		var n := cells[i]
		var nf := targets[i] - new_salt[i]
		var ns := new_salt[i]
		if n == t:
			mine = [nf, ns, nf != f or ns != s]
		elif amounts[i] != targets[i] or salts[i] != ns:
			_set_water(n, nf, ns)
			# Phase 106: water spilling onto open space keeps going that way.
			if amounts[i] == 0 and targets[i] > 0 and momentum_tiles > 0:
				_wmom[n] = (-1 if i < lefts.size() else 1) * momentum_tiles
	if not mine[2]:
		for i in count:
			if cells[i] != t and (amounts[i] != targets[i] or salts[i] != new_salt[i]):
				mine[2] = true
				break
	return mine


## A row of resting water tiles side by side (none of them flowing) is evened out exactly,
## so small differences can't add up into a slope across a wide lake or a long tunnel.
func _settle_runs(done: Array[Vector2i], moving: Dictionary) -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for t in done:
		if seen.has(t) or not _rests(t):
			continue
		var run: Array[Vector2i] = [t]
		seen[t] = true
		var x := t.x
		while run.size() < settle_max_run:
			var n := Vector2i(world.data.wrap_x(x - 1), t.y)
			if seen.has(n) or not _rests(n) or absi(water_units(n) - water_units(Vector2i(world.data.wrap_x(n.x + 1), t.y))) > UNIT:
				break
			run.push_front(n)
			seen[n] = true
			x -= 1
		x = t.x
		while run.size() < settle_max_run:
			var n := Vector2i(world.data.wrap_x(x + 1), t.y)
			if seen.has(n) or not _rests(n) or absi(water_units(n) - water_units(Vector2i(world.data.wrap_x(n.x - 1), t.y))) > UNIT:
				break
			run.push_back(n)
			seen[n] = true
			x += 1
		if run.size() < 2:
			continue
		var lo := 1 << 30
		var hi := 0
		var total := 0
		var salt := 0
		for n in run:
			var u := water_units(n)
			lo = mini(lo, u)
			hi = maxi(hi, u)
			total += u
			salt += _salt(water[n])
		if hi - lo <= 1:
			continue
		var count := run.size()
		var base := total / count
		var extra := total % count
		var targets: Array[int] = []
		var salts: Array[int] = []
		var salt_left := salt
		for i in count:
			var tu := base + (1 if i < extra else 0)
			targets.append(tu)
			var si := (tu * salt) / total
			salts.append(si)
			salt_left -= si
		for i in count:
			if salt_left <= 0:
				break
			if salts[i] < targets[i]:
				salts[i] += 1
				salt_left -= 1
		for i in count:
			var n := run[i]
			var v: int = water[n]
			if _salt(v) != salts[i] or _fresh(v) != targets[i] - salts[i]:
				_set_water(n, targets[i] - salts[i], salts[i])
				moving[n] = true


## True for water at rest for evening out: in a whole open tile and not falling.
func _rests(t: Vector2i) -> bool:
	return water.has(t) and capacity(t) == FULL and not _falls(t)


## True if no water touches `t` from the sides.
func _alone(t: Vector2i) -> bool:
	return not water.has(Vector2i(world.data.wrap_x(t.x - 1), t.y)) and not water.has(Vector2i(world.data.wrap_x(t.x + 1), t.y))


## True if the tile under `t` is full of water (so water in `t` lies on a water surface).
func _on_water(t: Vector2i) -> bool:
	var below := Vector2i(t.x, t.y + 1)
	return below.y < world.data.height and water_units(below) > 0 and water_units(below) >= capacity(below)


## True if water in `t` would fall (the tile under it has room).
func _falls(t: Vector2i) -> bool:
	var below := Vector2i(t.x, t.y + 1)
	return below.y < world.data.height and capacity(below) > water_units(below)


func _add_water(t: Vector2i, fresh: int, salt: int) -> void:
	if fresh + salt <= 0:
		return
	var v: int = water.get(t, 0)
	_set_water(t, _fresh(v) + fresh, _salt(v) + salt)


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
	_wake_water_around(t)
	_paint[t] = true


## Water next to a tile that opened up or closed moves again (it may flow in, or out).
func _wake_water_around(t: Vector2i) -> void:
	for d: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(-1, -1), Vector2i(1, -1), Vector2i.DOWN]:
		var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
		if water.has(n):
			_wactive[n] = 0


# --- simulation --------------------------------------------------------------------------

func _touched(t: Vector2i) -> void:
	_wake_around(t)
	_wake_water_around(t)  # sand moved: the water's room changed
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
	if chunk.water.is_empty():
		return
	_imported[chunk.coord] = true
	var ox := chunk.coord.x * ChunkData.SIZE
	var oy := chunk.coord.y * ChunkData.SIZE
	# A chunk arriving on screen (a teleport, the first frames) is painted at once.
	var view := _view_tiles()
	var seen := view.size.x > 0 and view.grow(ChunkData.SIZE).has_point(
		Vector2i(posmod(ox - view.position.x, world.data.width) + view.position.x, oy))
	var queue := _paint if seen else _paint_bulk
	# Phase 97e: whole open tiles of water go straight to the water view (a few
	# microseconds each); only edges (a surface, rock beside) take the full encoding.
	var added: Array[Vector2i] = []
	var full := Color8(255, 255, 255, 255)
	var fresh_d1 := Color8(1, 0, 0, 16)
	var salt_d1 := Color8(1 | 4, 255, 255, 16)
	for i in ChunkData.AREA:
		if chunk.water[i] == 0:
			continue
		var t := Vector2i(ox + i % ChunkData.SIZE, oy + i / ChunkData.SIZE)
		if water.has(t) or tiles.has(t) or chunk.blocks[i] != WorldData.AIR:
			continue
		var salt := chunk.water[i] == 2
		water[t] = FULL << 9 if salt else FULL
		water_view.set_tile(t, salt_d1 if salt else fresh_d1, full)
		added.append(t)
	for t in added:
		var edge := false
		for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
			if not water.has(n):
				edge = true
				break
		if edge:
			queue[t] = true
		if t.y == oy + ChunkData.SIZE - 1:
			queue[Vector2i(t.x, t.y + 1)] = true  # its surface line may be covered now


## Loading (Phase 97): every generated chunk's water in now, and what's on screen painted
## now, so the first frame already has its water.
func import_and_paint_view() -> void:
	_queue_generated()
	for chunk in _import_queue:
		_import_one(chunk)
	_import_queue.clear()
	if world.player:
		_paint_around_player()
	var touched: Dictionary[Vector2i, bool] = {}
	for t: Vector2i in _paint:
		_paint_one(t, touched, true)
	_paint.clear()
	for rg: Vector2i in touched:
		var entry: Array = _regions[rg]
		if entry[1] == null:
			entry[1] = ImageTexture.create_from_image(entry[0] as Image)
		else:
			(entry[1] as ImageTexture).update(entry[0] as Image)
	water_view.flush()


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
			water.erase(t)
			_wactive.erase(t)
			_active.erase(t)
			_paint.erase(t)
			_paint_bulk.erase(t)
			if _col_x.has(t):
				_col_dirty[t] = true
	var per := ChunkData.SIZE / REGION
	for ry in per:
		for rx in per:
			_regions.erase(Vector2i(c.x * per + rx, c.y * per + ry))
	water_view.drop_area(Rect2i(o, Vector2i(ChunkData.SIZE, ChunkData.SIZE)))


func _physics_process(delta: float) -> void:
	if world == null:
		return
	_queue_generated()
	_import_some()
	if not Game.is_authority():
		return
	_acc = minf(_acc + delta * ticks_per_second, 3.0)
	# The F3 overlay (Phase 85b): which step runs, how much is moving, the last step's time.
	DebugOverlay.watch("water", "%s  %d water, %d sand active  step %.2f ms  paint %.2f ms (%d waiting)" % [
		"native" if native_on() else "GDScript", _wactive.size(), _active.size(), _last_step_us / 1000.0,
		_last_paint_us / 1000.0, _paint.size() + _paint_bulk.size()])
	while _acc >= 1.0:
		_acc -= 1.0
		var t0 := Time.get_ticks_usec()
		step()
		_last_step_us = Time.get_ticks_usec() - t0
		PerfStats.add("voxel step%s (%d active)" % [" native" if native_on() else "", (_active.size() + _wactive.size()) / 500 * 500],
			Time.get_ticks_usec() - t0)
	if world.player:
		var at := world.wrap_tile(world.world_to_tile(world.player.global_position))
		_stream_left -= delta
		if _stream_left <= 0.0:
			_stream_left = stream_interval
			var t1 := Time.get_ticks_usec()
			stream_water(at)
			PerfStats.add("voxel stream", Time.get_ticks_usec() - t1)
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
	_draw_drops()
	if _paint_view_after_load and world.player:
		_paint_view_after_load = false
		_paint_around_player()
	if not _paint.is_empty() or not _paint_bulk.is_empty():
		var t := Time.get_ticks_usec()
		_flush_paint()
		_last_paint_us = Time.get_ticks_usec() - t
		PerfStats.add("voxel paint", _last_paint_us)
	else:
		_last_paint_us = 0
		# Phase 106b: the C++ water step draws its own changes; upload them every frame,
		# not only when something else needed painting (water flowing on its own wasn't
		# drawn until the next edit: undrawn floods, water left drawn where it drained).
		if native_on() and _water_native:
			water_view.flush()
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
	return (_native != null or _water_native != null) and use_native


## A tile's block or shape changed: the C++ step forgets what it knew of it.
func forget_terrain(t: Vector2i) -> void:
	if _native:
		_native.call("forget_kind", world.wrap_tile(t))
	if _water_native:
		_water_native.call("forget_kind", world.wrap_tile(t))


## For the C++ step: a tile's terrain as 0 open, 1 solid, 2 | shape << 4, 3 platform,
## plus 8 when it mustn't be remembered (land not generated yet).
func _native_kind(t: Vector2i) -> int:
	if world.data.peek_chunk(Vector2i(world.data.wrap_x(t.x) / ChunkData.SIZE, t.y / ChunkData.SIZE)) == null:
		return 9
	var k := _terrain_kind(t)
	var sea := 128 if is_sea_source(t) else 0  # Phase 97: the water step keeps it full
	if k == 2:
		return 2 | ((world.data.get_shape(t.x, t.y) & 7) << 4) | sea
	return k | sea


func _native_step() -> void:
	_native.call("configure", {
		"width_tiles": world.data.width, "height_tiles": world.data.height, "fall_cells": fall_cells,
		"settle_steps": settle_steps,
		"sleep_steps": sleep_steps, "solidify_piles": solidify_piles, "bubble_reach": 0, "level_sideways": false, "tiny_pocket_cells": 0,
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
		_wake_water_around(t)  # the water's room changed
	for t: Vector2i in out["emptied"]:
		_check_block(t)
	for t: Vector2i in out["settled"]:
		_try_solidify(t)


## The water step in C++ (WaterStep): same rules as water_step's GDScript.
func _native_water_step() -> void:
	_water_native.call("configure", {
		"width_tiles": world.data.width, "height_tiles": world.data.height, "unit": UNIT,
		"sleep_steps": water_sleep_steps, "ocean_endless": ocean_endless,
		"salt_sink_units": salt_sink_units, "sim_radius_tiles": sim_radius_tiles, "step_budget_ms": step_budget_ms,
		"passes": water_passes, "reach": water_reach, "settle_max_run": settle_max_run,
		"momentum_tiles": momentum_tiles, "fringe_px": fringe_px, "view": _view_tiles().grow(2),
		"flow_min_units": water_fx.flow_min_units if water_fx else 8,
		"max_flow_events": water_fx.flow_per_step if water_fx else 0,
		"drops": pour_pixels, "drop_gravity": drop_gravity, "drop_max_speed": drop_max_speed,
		"drop_launch_speed": drop_launch_speed, "max_drops": max_drops, "ease_units": water_ease_units,
	})
	var at := Vector2i(0, -(1 << 30))
	if world.player:
		at = world.wrap_tile(world.world_to_tile(world.player.global_position))
	var tn := Time.get_ticks_usec()
	var out: Dictionary = _water_native.call("step", water, tiles, _wactive, at, _tick)
	PerfStats.add("water step (C++ call)", Time.get_ticks_usec() - tn)
	for k: String in ["us_loop", "us_settle", "us_write", "us_paint"]:
		if out.has(k):
			PerfStats.add("water C++ " + k, int(out[k]))
	tn = Time.get_ticks_usec()
	# Phase 106: C++ already drew what changed (WaterStep's picture data); here only the
	# chunks to save, the streams for droplets and the flow pixels.
	for c: Vector2i in out.get("chunks", []):
		_dirty[c] = true
	if water_fx:
		if not pour_pixels:
			for t: Vector2i in out.get("pours", []):
				water_fx.add_pour(t)
		water_fx.flow_events(out.get("flow", PackedInt32Array()))
		_splash(out.get("landed", PackedFloat32Array()))
	PerfStats.add("water step (after C++)", Time.get_ticks_usec() - tn)


## Phase 111: a few droplets jump up where fast drops hit water (x, y, speed triples).
func _splash(landed: PackedFloat32Array) -> void:
	if landed.is_empty():
		return
	var fresh := water_view_color(false)
	var n := 0
	for i in range(0, landed.size(), 3):
		if n >= 24:
			break
		if (i / 3) % 3 != 0:
			continue  # one in three drops splashes
		var p := Vector2(world.near_player_x(landed[i]), landed[i + 1] - 1.0)
		var sp := landed[i + 2] * 60.0 * 0.35
		var v := Vector2(randf_range(-0.6, 0.6) * sp, -randf_range(0.5, 1.0) * sp)
		water_fx.emit(p, v, 0.6, fresh)
		n += 1


## Draws the drops in the air (Phase 111), every frame.
func _draw_drops() -> void:
	if drops_view == null or not (native_on() and _water_native):
		return
	var count: int = _water_native.call("drops_count")
	var mm := drops_view.multimesh
	if count > _drops_capacity:
		_drops_capacity = maxi(1024, nearest_po2(count))
		mm.instance_count = _drops_capacity
	if _drops_capacity == 0:
		return
	mm.visible_instance_count = count
	if count == 0:
		return
	var cx := world.player.global_position.x if world.player else 0.0
	mm.buffer = _water_native.call("drops_buffer", _drops_capacity, cx, float(world.data.width * TILE),
		water_view_color(false), water_view_color(true))


## Starts the step's pass over (a load, tests).
func reset_pass() -> void:
	_wmom.clear()
	_pending.clear()
	_pending_at = 0
	_wpending.clear()
	_wpending_at = 0
	_wpass = 0
	if _water_native:
		_water_native.call("reset_pass")
	if _native:
		_native.call("reset_pass")


## One simulation step: sand cells, then water (Phase 97).
func step() -> void:
	_tick += 1
	_sand_step()
	water_step()


## One step of the sand and brick cells over the active tiles, bottom up.
func _sand_step() -> void:
	if _active.is_empty():
		return
	if native_on() and _native:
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
	var d := 1 if randf() < 0.5 else -1
	for dd: int in [d, -d]:
		var diag := c + Vector2i(dd, 1)
		if _terrain_blocks(c + Vector2i(dd, 0)):
			continue
		if _free(diag):
			_move(c, diag, byte)
			return true
	return false


# --- requests ----------------------------------------------------------------------------

## Fills a tile's empty cells with a material (dev console `water`). Returns cells added.
func request_fill(tile: Vector2i, material_id: StringName) -> int:
	if not Game.is_authority():
		return 0
	var t := world.wrap_tile(tile)
	if (material_id != &"water" and material_id != &"salt_water") or world.data.get_block(t.x, t.y) != WorldData.AIR:
		return 0
	var v: int = water.get(t, 0)
	var room := capacity(t) - _fresh(v) - _salt(v)
	if room <= 0:
		return 0
	if material_id == &"salt_water":
		_set_water(t, _fresh(v), _salt(v) + room)
	else:
		_set_water(t, _fresh(v) + room, _salt(v))
	return room / UNIT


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
	var wv: int = water.get(t, 0)
	if wv != 0:
		# The tile's water goes up, then to the sides; what doesn't fit is squeezed out.
		water.erase(t)
		_dirty[_chunk_of(t)] = true
		var f := _fresh(wv)
		var s := _salt(wv)
		for n: Vector2i in [Vector2i(t.x, t.y - 1), Vector2i(world.data.wrap_x(t.x - 1), t.y), Vector2i(world.data.wrap_x(t.x + 1), t.y)]:
			if n.y < 0 or world.data.get_block(n.x, n.y) != WorldData.AIR or f + s <= 0:
				continue
			var give := mini(f + s, capacity(n) - water_units(n))
			if give > 0:
				var gf := mini(f, give)
				_add_water(n, gf, give - gf)
				f -= gf
				s -= give - gf
		_water_touched(t)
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
	if native_on() and _water_native:
		_flush_paint_native(touched)
		_upload_sand(touched)
		water_view.flush()
		return
	# Phase 97c: changes too have a time budget; the rest is painted next frame.
	var until := Time.get_ticks_usec() + int(paint_budget_ms * 1000.0)
	var painted: Array[Vector2i] = []
	for t: Vector2i in _paint:
		if (painted.size() & 31) == 31 and Time.get_ticks_usec() > until:
			break
		_paint_one(t, touched, true)
		painted.append(t)
	if painted.size() == _paint.size():
		_paint.clear()
	else:
		for t in painted:
			_paint.erase(t)
	if not _paint_bulk.is_empty() and _paint.is_empty():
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
	water_view.flush()


## Updates one tile: its water in the water view (and the rock beside it, whose edge the
## water fills), its sand cells in its region's picture.
func _paint_one(t: Vector2i, touched: Dictionary[Vector2i, bool], _urgent: bool) -> void:
	if t.y < 0 or t.y >= world.data.height:
		return
	_encode_water(t)
	if water.has(t):
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := Vector2i(world.data.wrap_x(t.x + d.x), t.y + d.y)
			if n.y >= 0 and n.y < world.data.height and not water.has(n):
				_encode_water(n)
	_paint_sand_tile(t, touched)


## Phase 106: with the C++ step, the water is encoded there, all at once (it's fast);
## only sand pictures are painted here.
func _flush_paint_native(touched: Dictionary[Vector2i, bool]) -> void:
	if _paint.is_empty() and _paint_bulk.is_empty():
		return
	var list: Array = _paint.keys()
	_paint.clear()
	var n := 0
	for t: Vector2i in _paint_bulk.keys():
		list.append(t)
		_paint_bulk.erase(t)
		n += 1
		if n >= 8192:
			break
	_water_native.call("encode_tiles", water, tiles, list)
	for t: Vector2i in list:
		_paint_sand_tile(t, touched)


## Sends the sand pictures changed this frame to the GPU.
func _upload_sand(touched: Dictionary[Vector2i, bool]) -> void:
	for r: Vector2i in touched:
		var entry: Array = _regions[r]
		var img := entry[0] as Image
		if entry[1] == null:
			entry[1] = ImageTexture.create_from_image(img)
		else:
			(entry[1] as ImageTexture).update(img)


## A tile's sand and brick cells, in its region's picture.
func _paint_sand_tile(t: Vector2i, touched: Dictionary[Vector2i, bool]) -> void:
	var r := Vector2i(t.x / REGION, t.y / REGION)
	var entry: Array = _regions.get(r, [])
	if entry.is_empty():
		if not tiles.has(t):
			return
		var img := Image.create_empty(REGION * TILE * 2, REGION * TILE * 2, false, Image.FORMAT_RGBA8)
		entry = [img, null]
		_regions[r] = entry
	_paint_tile(entry[0] as Image, t, Vector2i((t.x - r.x * REGION) * TILE * 2, (t.y - r.y * REGION) * TILE * 2))
	touched[r] = true


## A tile's water for the water view (water.gdshader): kind 1 resting (the art rows it
## fills), 2 pouring (a column), 3 rock beside water (its edges filled where the water
## touches, `fringe_px` deep, over the terrain shader's rounded corners), 0 none.
func _encode_water(t: Vector2i) -> void:
	if not water.has(t):
		_encode_fringe(t)
		return
	var v: int = water[t]
	var open := open_mask(t)
	var a := _fresh(v) + _salt(v)
	var s: PackedInt32Array
	if a >= FULL and open == 0xFFFF and not _pours(t):
		s = PackedInt32Array([1, 0xFFFF, _fill_rows(open, _salt(v)), 0, 16])  # full: the common case
	else:
		s = _water_shape(t)
	var flags: int = s[0] | ((4 if _salt(v) * 2 > a else 0))
	if s[0] == 1:
		var above := Vector2i(t.x, t.y - 1)
		var covered := water.has(above) and (water_units(above) >= 8 or _pours(above))
		if not covered and _terrain_kind(above) != 1:
			flags |= 64  # Phase 102: a surface tile (its top ripples)
			if (s[1] & 1) == 1:
				flags |= 8  # the top row is filled: a surface line there
	if s[0] == 2:
		# Phase 102: which sides of the stream are open air (they break up as it falls).
		if not water.has(Vector2i(world.data.wrap_x(t.x - 1), t.y)):
			flags |= 16
		if not water.has(Vector2i(world.data.wrap_x(t.x + 1), t.y)):
			flags |= 32
		if not water.has(Vector2i(t.x, t.y - 1)):
			flags |= 128
	var span: int = s[3] * 17 + s[4]
	water_view.set_tile(t, Color8(flags, s[2] & 255, (s[2] >> 8) & 255, span),
		Color8(open & 255, (open >> 8) & 255, s[1] & 255, (s[1] >> 8) & 255))


## Rock beside water: which of its edges water touches (kind 3), or nothing.
func _encode_fringe(t: Vector2i) -> void:
	if fringe_px <= 0 or tiles.has(t) or world.data.peek_block(t.x, t.y) <= 0:
		water_view.set_tile(t, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
		return
	var left := Vector2i(world.data.wrap_x(t.x - 1), t.y)
	var right := Vector2i(world.data.wrap_x(t.x + 1), t.y)
	var lrows: int = _water_shape(left)[1] if water.has(left) and not _pours(left) else 0
	var rrows: int = _water_shape(right)[1] if water.has(right) and not _pours(right) else 0
	var up := water.has(Vector2i(t.x, t.y - 1)) and water_units(Vector2i(t.x, t.y - 1)) >= 8
	var down := Vector2i(t.x, t.y + 1)
	var dn := water.has(down) and not _pours(down) and (_water_shape(down)[1] & 1) == 1
	if lrows == 0 and rrows == 0 and not up and not dn:
		water_view.set_tile(t, Color(0, 0, 0, 0), Color(0, 0, 0, 0))
		return
	var salty := false
	for n: Vector2i in [left, right, Vector2i(t.x, t.y - 1), down]:
		if water.has(n) and _salt(water[n]) * 2 > water_units(n):
			salty = true
	var flags := 3 | (4 if salty else 0) | (16 if up else 0) | (32 if dn else 0)
	water_view.set_tile(t, Color8(flags, fringe_px, 0, 0),
		Color8(lrows & 255, (lrows >> 8) & 255, rrows & 255, (rrows >> 8) & 255))


## The water's base color (fresh or salt), for droplets.
func water_view_color(salt: bool) -> Color:
	var c := _palettes[code_of(&"salt_water" if salt else &"water") - 1][8]
	c.a = water_alpha
	return c


## The tiles on screen (for the water view).
func view_tiles() -> Rect2i:
	return _view_tiles()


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


## Paints a tile's sand and brick cells (water is drawn by the water view).
func _paint_tile(img: Image, t: Vector2i, at: Vector2i) -> void:
	var size := TILE * 2
	img.fill_rect(Rect2i(at, Vector2i(size, size)), Color(0, 0, 0, 0))
	var arr: PackedByteArray = tiles.get(t, PackedByteArray())
	var cp := CELL_PX * 2  # a cell's art pixels
	if arr.is_empty():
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
	if native_on() and _water_native:
		_water_native.call("drops_flush", water, tiles)  # drops in the air land where they are
	if tiles.is_empty() and water.is_empty() and _imported.is_empty():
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
	# Phase 97: water as amounts (fresh | salt << 9 a tile).
	var wet := {}
	for tw: Vector2i in water:
		if not skip.has(_chunk_of(tw)):
			wet["%d,%d" % [tw.x, tw.y]] = water[tw]
	return {"v": 2, "materials": names, "tiles": out, "water": wet, "imported": done}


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
		var tp := Vector2i(int(parts[0]), int(parts[1]))
		# Saves from before Phase 97 kept water as cells: those become amounts.
		var fresh_n := 0
		var salt_n := 0
		for i in CELLS:
			var m := material_of(arr[i])
			if m and m.behavior == VoxelMaterial.Behavior.LIQUID:
				if m.id == &"salt_water":
					salt_n += 1
				else:
					fresh_n += 1
				arr[i] = 0
		if fresh_n + salt_n > 0:
			water[tp] = (fresh_n * UNIT) | ((salt_n * UNIT) << 9)
			_paint_bulk[tp] = true
		if arr.count(0) < CELLS:
			var t := tp
			tiles[t] = arr
			# Quiet: it was at rest when saved (what was still moving starts again
			# when anything near it changes).
			_paint_bulk[t] = true
			_col_dirty[t] = true
	var wet: Dictionary = d.get("water", {})
	for key: String in wet:
		var parts := key.split(",")
		if parts.size() == 2:
			var tw := Vector2i(int(parts[0]), int(parts[1]))
			water[tw] = int(wet[key])
			_paint_bulk[tw] = true
	for key: String in d.get("imported", []):
		var parts := key.split(",")
		if parts.size() == 2:
			var c := Vector2i(int(parts[0]), int(parts[1]))
			_imported[c] = true
			_dirty[c] = true  # it was saved because it changed: keep saving it
