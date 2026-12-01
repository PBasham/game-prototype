class_name CellWaterWorld
extends Node2D
## Phase 108 (dev toggle): the pixel water (CellWater, Phase 107) on a real world. Console
## `cellwater world` turns it on, `cellwater world off` back off. Meanwhile the tile water
## is frozen and hidden (VoxelLayer.pixel_world); it's never changed, so the world saves
## and reloads with its tile water as it was: the pixel water itself is never saved.
##
## The pixels live in a window of world chunks that follows the player. A chunk coming
## into it is made from the world (blocks, sand as solid, the tile water, the sea) or from
## what it held when it last left; a chunk leaving is kept in memory until you leave the
## world, if its water changed (Phase 108b; otherwise it's made again). Swimming reads
## the pixels (VoxelLayer.liquid_at). Phase 108c: the generator's sea stays full and
## takes in what runs into it or lands on it; water under weight fills spaces sideways. Buckets, bottles, the siphon,
## fish, rain and splashes still read the tile water (so they find none here).

const CELLS := 4  # cells per tile side
const CH := ChunkData.SIZE  # tiles per world chunk side

## Window size in world chunks (32 x 32 tiles each). The tile water is only loaded within
## VoxelLayer.water_load_tiles (144) of the player, so wider than 10 leaves edge chunks
## waiting (solid) until you walk closer.
@export var window_chunks := Vector2i(10, 8)
## Re-center once the player is this many chunks from the window's middle.
@export var recenter_chunks := 2
## World chunks turned into pixels a frame (each is a small hitch).
@export var converts_per_frame := 2
@export var fall := 2
@export var disperse := 5
@export var look := 128
## Phase 110: the most resting water is pushed sideways a step (cells; 16 = 2 tiles, the
## tile water's reach), reached under `depth_full` cells (16 = 4 tiles) of water. Less
## water over it, less push: a deep tank jets, a shallow one dribbles.
@export var weight_reach := 16
@export var depth_full := 16
## Phase 110b: cells a falling pixel runs along a water surface when it lands (spreads a
## stream over the pool it falls into; 0 = it stops where it hits).
@export var land_spread := 3
## Phase 107b pressure: a body of water moves up to this many of its top cells into its
## lowest open spots each pressure pass (0 = no pressure). Since Phase 110 it only levels:
## the spots it fills stand on something (spilling out is depth's push, as moving water).
@export var pressure_rate := 12
@export var pressure_every := 1
@export var climb := false
@export var pressure_max_body := 200000
## Pressure passes a body too big for pressure is left alone before it's looked at again.
@export var big_hold := 120
@export var steps_per_second := 60.0

var world: World
var sim: RefCounted
## The window's top-left world chunk (x not wrapped).
var origin := Vector2i.ZERO
## Chunks that left the window with changed water: wrapped chunk -> cells.
var _store: Dictionary[Vector2i, PackedByteArray] = {}
## Block id -> 1 when solid (for CellWater.put_chunk).
var _solid := PackedByteArray()
## Window chunks (local) not made yet (their cells are solid meanwhile).
var _pending: Dictionary[Vector2i, bool] = {}
var _sprite: Sprite2D
var _tex: ImageTexture
var _tex_size := Vector2i.ZERO
var _acc := 0.0
var _last_us := 0
var _moved := 0
var _convert_us := 0


func start(w: World) -> void:
	world = w
	sim = ClassDB.instantiate(&"CellWater")
	sim.call("setup", window_chunks * CH * CELLS)
	sim.call("configure", fall, disperse, look)
	sim.call("set_weight_reach", weight_reach)
	sim.call("set_depth_full", depth_full)
	sim.call("set_land_spread", land_spread)
	sim.call("configure_pressure", pressure_rate, pressure_every, climb, pressure_max_body)
	sim.call("set_big_hold", big_hold)
	var cells_size := window_chunks * CH * CELLS
	sim.call("fill_rect", 0, 0, cells_size.x, cells_size.y, 255)  # solid until made
	_solid.resize(world.blocks.size())
	for id in range(1, world.blocks.size()):
		_solid[id] = 1 if world.blocks.collision(id) == TileDef.Collision.SOLID else 0
	origin = _wanted_origin()
	for y in window_chunks.y:
		for x in window_chunks.x:
			_pending[Vector2i(x, y)] = true
	world.block_changed.connect(_on_block_changed)
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.scale = Vector2.ONE * (World.TILE / float(CELLS))
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/world/cell_water.gdshader")
	mat.set_shader_parameter("fresh", world.voxels.water_view_color(false))
	mat.set_shader_parameter("salt", world.voxels.water_view_color(true))
	_sprite.material = mat
	_sprite.z_index = VoxelLayer.Z
	add_child(_sprite)
	world.voxels.set_pixel_world(self)
	# The chunks around the player first, all of them now (one hitch at the start).
	for i in 6:
		_convert_some(1000)


func stop() -> void:
	DebugOverlay.unwatch("cell water")
	if world and world.voxels.pixel_world == self:
		world.voxels.set_pixel_world(null)


func _exit_tree() -> void:
	stop()


## Console `cellwater climb on|off`, `cellwater pressure N`.
func set_pressure(rate: int, climbs: bool) -> void:
	pressure_rate = rate
	climb = climbs
	if sim:
		sim.call("configure_pressure", pressure_rate, pressure_every, climb, pressure_max_body)
		sim.call("wake_all")  # Phase 110b: settled water only feels the change if it's looked at


## True when the point (world pixels) is in pixel water (VoxelLayer.liquid_at).
func liquid_at(p: Vector2) -> bool:
	var l := _local_cell(Vector2i(floori(p.x / 2.0), floori(p.y / 2.0)))
	if l.x < 0:
		return false
	var c: int = sim.call("get_cell", l.x, l.y)
	return c >= 1 and c <= 3


func _world_chunks() -> Vector2i:
	return Vector2i(world.data.width / CH, world.data.height / CH)


func _wanted_origin() -> Vector2i:
	var pc := world.world_to_tile(world.player.global_position) / CH
	var o := pc - window_chunks / 2
	o.y = clampi(o.y, 0, maxi(_world_chunks().y - window_chunks.y, 0))
	return o


## World cell (x wrapped or not) to window cell, or (-1, -1) outside.
func _local_cell(c: Vector2i) -> Vector2i:
	var wc := world.data.width * CELLS
	var x := posmod(c.x - origin.x * CH * CELLS, wc)
	var y := c.y - origin.y * CH * CELLS
	var size := window_chunks * CH * CELLS
	if x >= size.x or y < 0 or y >= size.y:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


func _wrapped_chunk(local: Vector2i) -> Vector2i:
	return Vector2i(posmod(origin.x + local.x, _world_chunks().x), origin.y + local.y)


func _physics_process(delta: float) -> void:
	if sim == null or world.player == null:
		return
	_follow()
	var t0 := Time.get_ticks_usec()
	_convert_some(converts_per_frame)
	_convert_us = Time.get_ticks_usec() - t0
	_acc = minf(_acc + delta * steps_per_second, 3.0)
	while _acc >= 1.0:
		_acc -= 1.0
		var t1 := Time.get_ticks_usec()
		_moved = int(sim.call("step"))
		_last_us = Time.get_ticks_usec() - t1
		PerfStats.add("pixel water step", _last_us)
	DebugOverlay.watch("cell water", "WORLD %dx%d chunks, %d moved (%d by pressure, climb %s), %d dirty, step %.2f ms, %d chunks waiting, %d kept" % [
		window_chunks.x, window_chunks.y, _moved, int(sim.call("pressure_moved")), "on" if climb else "off",
		int(sim.call("dirty_chunks")), _last_us / 1000.0, _pending.size(), _store.size()])


## Moves the window with the player: chunks leaving are kept, chunks coming in are made.
func _follow() -> void:
	var want := _wanted_origin()
	var wcx := _world_chunks().x
	var d := Vector2i(posmod(want.x - origin.x + wcx / 2, wcx) - wcx / 2, want.y - origin.y)
	if absi(d.x) < recenter_chunks and absi(d.y) < recenter_chunks:
		return
	var t0 := Time.get_ticks_usec()
	for y in window_chunks.y:
		for x in window_chunks.x:
			var l := Vector2i(x, y)
			var n := l - d
			if n.x >= 0 and n.y >= 0 and n.x < window_chunks.x and n.y < window_chunks.y:
				continue  # stays in the window
			if _pending.has(l):
				continue  # never made: nothing to keep
			var o := l * CH * CELLS
			var s := CH * CELLS
			if sim.call("touched_in", o.x, o.y, s, s):
				_store[_wrapped_chunk(l)] = sim.call("get_rect", o.x, o.y, s, s)
	sim.call("shift", d.x * CH * CELLS, d.y * CH * CELLS)
	var moved: Dictionary[Vector2i, bool] = {}
	for l: Vector2i in _pending:
		var n := l - d
		if n.x >= 0 and n.y >= 0 and n.x < window_chunks.x and n.y < window_chunks.y:
			moved[n] = true
	_pending = moved
	origin += d
	for y in window_chunks.y:
		for x in window_chunks.x:
			var l := Vector2i(x, y)
			var old := l + d
			if old.x >= 0 and old.y >= 0 and old.x < window_chunks.x and old.y < window_chunks.y:
				continue  # was in the window already
			_pending[l] = true
	PerfStats.add("pixel water follow", Time.get_ticks_usec() - t0)


## Makes up to `n` waiting chunks, nearest the player first.
func _convert_some(n: int) -> void:
	if _pending.is_empty():
		return
	var mid := window_chunks / 2
	var order := _pending.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - mid).length_squared() < (b - mid).length_squared())
	var done := 0
	for l: Vector2i in order:
		if done >= n:
			break
		if _convert(l):
			_pending.erase(l)
			done += 1


## One window chunk from what it held before or from the world. False when the world
## hasn't loaded it (or its water) yet.
func _convert(l: Vector2i) -> bool:
	var wc := _wrapped_chunk(l)
	var o := l * CH * CELLS
	var s := CH * CELLS
	if _store.has(wc):
		sim.call("set_rect", o.x, o.y, s, s, _store[wc])
		_store.erase(wc)
		var kept_chunk := world.data.peek_chunk(wc)
		if kept_chunk and world.voxels.ocean_endless:
			sim.call("set_sea_tiles", l.x * CH, l.y * CH, CH, kept_chunk.water)
		return true
	var chunk := world.data.peek_chunk(wc)
	var v := world.voxels
	if chunk == null or not v.water_ready(wc):
		return false
	var water := PackedInt32Array()
	water.resize(CH * CH)
	var sand := PackedByteArray()
	sand.resize(CH * CH)
	var base := wc * CH
	for ty in CH:
		for tx in CH:
			var t := base + Vector2i(tx, ty)
			water[ty * CH + tx] = v.water.get(t, 0)
			if v.tiles.has(t):
				sand[ty * CH + tx] = 1
	var sea := chunk.water if v.ocean_endless else PackedByteArray()
	sim.call("put_chunk", l.x * CH, l.y * CH, CH, chunk.blocks, _solid, sea, water, sand)
	return true


func _on_block_changed(t: Vector2i, _old: int, _new: int) -> void:
	var l := _local_cell(t * CELLS)
	if l.x < 0 or _pending.has(l / (CH * CELLS)):
		return
	var solid := world.is_solid(t)
	if not solid and int(sim.call("get_cell", l.x, l.y)) != 255:
		return  # was open already: keep its water
	var kinds := PackedByteArray([255 if solid else 0])
	if not solid and world.voxels.ocean_endless and world.voxels.is_sea_source(t):
		kinds[0] = 64 | 32  # mined out of the sea: a sea cell again (refills)
	sim.call("put_tiles", l.x / CELLS, l.y / CELLS, 1, 1, kinds)


func _process(_delta: float) -> void:
	if sim == null:
		return
	# Only what's on screen is drawn.
	var view := get_viewport().get_visible_rect()
	var inv := get_canvas_transform().affine_inverse()
	var a := inv * view.position
	var b := inv * view.end
	var win_px := Vector2(world.near_player_x(origin.x * CH * World.TILE), origin.y * CH * World.TILE)
	var size := window_chunks * CH * CELLS
	var x0 := clampi(floori((a.x - win_px.x) / 2.0) - 4, 0, size.x)
	var y0 := clampi(floori((a.y - win_px.y) / 2.0) - 4, 0, size.y)
	var x1 := clampi(ceili((b.x - win_px.x) / 2.0) + 4, 0, size.x)
	var y1 := clampi(ceili((b.y - win_px.y) / 2.0) + 4, 0, size.y)
	if x1 <= x0 or y1 <= y0:
		_sprite.visible = false
		return
	_sprite.visible = true
	var rs := Vector2i(x1 - x0, y1 - y0)
	var img := Image.create_from_data(rs.x, rs.y, false, Image.FORMAT_R8, sim.call("get_rect", x0, y0, rs.x, rs.y))
	if _tex == null or rs != _tex_size:
		_tex = ImageTexture.create_from_image(img)
		_tex_size = rs
		_sprite.texture = _tex
		(_sprite.material as ShaderMaterial).set_shader_parameter("cells", Vector2(rs))
	else:
		_tex.update(img)
	_sprite.position = win_px + Vector2(x0, y0) * 2.0


var _dbg_prev := PackedByteArray()


## Dev: which window chunks changed since the last call (console `cellwater diff`).
func debug_diff() -> String:
	var now: PackedByteArray = sim.call("bytes")
	var out := ""
	if _dbg_prev.size() == now.size():
		var size := window_chunks * CH * CELLS
		var counts: Dictionary[Vector2i, int] = {}
		var sample: Dictionary[Vector2i, String] = {}
		for i in now.size():
			if now[i] != _dbg_prev[i]:
				var c := Vector2i(i % size.x, i / size.x) / (CH * CELLS)
				counts[c] = counts.get(c, 0) + 1
				if not sample.has(c):
					sample[c] = "%d,%d %d->%d" % [i % size.x, i / size.x, _dbg_prev[i], now[i]]
		for c: Vector2i in counts:
			out += "%s(%s pending=%s): %d e.g. %s\n" % [c, _wrapped_chunk(c), _pending.has(c), counts[c], sample[c]]
	_dbg_prev = now
	var nul := 0
	var noimp := 0
	for l: Vector2i in _pending:
		var wc := _wrapped_chunk(l)
		if world.data.peek_chunk(wc) == null:
			nul += 1
		elif not world.voxels.water_ready(wc):
			noimp += 1
	out += "origin %s, pending %d: %d not made, %d water not loaded; kept %d" % [origin, _pending.size(), nul, noimp, _store.size()]
	return out
