class_name Wiring
extends Node2D
## Phase 105: Terraria-style wiring. Wire runs tile to tile (one color, copper); a
## Lever or Button on a wire fires its circuit (every tile joined to it by wire, side by
## side); every actuator on the circuit toggles its block: a solid block goes inactive
## (you, water and light pass through it, drawn dimmed) and back again.
##
## Stored per chunk (ChunkData.wiring: bit 0 wire, bit 1 actuator; ChunkData.held: the
## block an inactive tile brings back). While inactive the tile is air, so collision,
## water and light need nothing special. Host-authoritative: changes go through the
## request_ functions.
##
## Wire and actuators show only while you hold a wiring item (ItemData.wiring_tool);
## inactive blocks always show.

const WIRE := 1
const ACTUATOR := 2
const TILE := World.TILE

## Most wire tiles one circuit follows (a guard against huge wire nets).
@export var max_circuit := 20000
## Wire color (copper), its darker edge, and how thick it's drawn (world pixels;
## Phase 105b: 3, was 1).
@export var wire_color := Color(0.93, 0.6, 0.32, 1.0)
@export var wire_edge := Color(0.5, 0.26, 0.12, 1.0)
@export var wire_px := 3.0
## A Wrench drag's run before you let go: laid (copper, see-through) or taken up (red).
var preview: Array[Vector2i] = []
var preview_take := false
@export var actuator_color := Color(0.95, 0.85, 0.6, 1.0)
## How an inactive block is drawn: its art at this see-through, darkened.
@export var inactive_alpha := 0.4
@export var inactive_tint := Color(0.7, 0.7, 0.75)

var world: World
## True while an actuator toggles a block (so World doesn't treat it as mining).
var toggling := false
var _icons: Dictionary[int, Texture2D] = {}


func _ready() -> void:
	z_index = 8
	world.block_changed.connect(_on_block_changed)


func _process(_delta: float) -> void:
	queue_redraw()


# --- queries -----------------------------------------------------------------------------

func _chunk_of(t: Vector2i) -> ChunkData:
	return world.data.peek_chunk(Vector2i(floori(t.x / float(ChunkData.SIZE)), floori(t.y / float(ChunkData.SIZE))))


func _index(t: Vector2i) -> int:
	return ChunkData.local_index(posmod(t.x, ChunkData.SIZE), posmod(t.y, ChunkData.SIZE))


func bits_at(t: Vector2i) -> int:
	t = world.wrap_tile(t)
	var c := _chunk_of(t)
	if c == null or c.wiring.is_empty():
		return 0
	return c.wiring[_index(t)]


func wire_at(t: Vector2i) -> bool:
	return bits_at(t) & WIRE != 0


func actuator_at(t: Vector2i) -> bool:
	return bits_at(t) & ACTUATOR != 0


## The block an inactive tile brings back (0: not inactive).
func held_at(t: Vector2i) -> int:
	t = world.wrap_tile(t)
	var c := _chunk_of(t)
	if c == null or c.held.is_empty():
		return 0
	return c.held[_index(t)]


# --- changes (host) ------------------------------------------------------------------------

func _set_bits(t: Vector2i, bits: int) -> void:
	t = world.wrap_tile(t)
	var c := world.data.get_chunk(Vector2i(floori(t.x / float(ChunkData.SIZE)), floori(t.y / float(ChunkData.SIZE))))
	if c.wiring.is_empty():
		if bits == 0:
			return
		c.wiring.resize(ChunkData.AREA)
	c.wiring[_index(t)] = bits
	c.modified = true
	c.revision += 1


func _set_held(t: Vector2i, id: int) -> void:
	t = world.wrap_tile(t)
	var c := world.data.get_chunk(Vector2i(floori(t.x / float(ChunkData.SIZE)), floori(t.y / float(ChunkData.SIZE))))
	if c.held.is_empty():
		if id == 0:
			return
		c.held.resize(ChunkData.AREA)
	c.held[_index(t)] = id
	c.modified = true


## Lays (or removes) wire on a tile. True if it changed.
func request_wire(t: Vector2i, on: bool) -> bool:
	if not Game.is_authority() or not world.data.in_bounds_y(t.y):
		return false
	var b := bits_at(t)
	if (b & WIRE != 0) == on:
		return false
	_set_bits(t, (b | WIRE) if on else (b & ~WIRE))
	return true


## Puts an actuator on a block (or takes it off). Only on a solid block or an inactive
## one. True if it changed.
func request_actuator(t: Vector2i, on: bool) -> bool:
	if not Game.is_authority() or not world.data.in_bounds_y(t.y):
		return false
	var b := bits_at(t)
	if (b & ACTUATOR != 0) == on:
		return false
	if on and not world.is_solid(t) and held_at(t) == 0:
		return false
	_set_bits(t, (b | ACTUATOR) if on else (b & ~ACTUATOR))
	return true


## Fires the circuit through `from`: every actuator joined to it by wire toggles.
## Returns how many blocks toggled.
func trigger(from: Vector2i) -> int:
	if not Game.is_authority():
		return 0
	from = world.wrap_tile(from)
	if not wire_at(from):
		return 0
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var queue: Array[Vector2i] = [from]
	var at := 0
	var hits: Array[Vector2i] = []
	while at < queue.size() and queue.size() < max_circuit:
		var t := queue[at]
		at += 1
		if actuator_at(t):
			hits.append(t)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := world.wrap_tile(t + d)
			if not seen.has(n) and wire_at(n):
				seen[n] = true
				queue.append(n)
	for t in hits:
		toggle_block(t)
	EventBus.sound_requested.emit(&"wire_trigger", world.tile_to_world(from))
	return hits.size()


## Switches an actuated block off (inactive: the tile becomes air, the block kept) or
## back on. Back on fails while something solid is in the tile.
func toggle_block(t: Vector2i) -> bool:
	t = world.wrap_tile(t)
	var held := held_at(t)
	toggling = true
	var ok := false
	if held > 0:
		if world.data.get_block(t.x, t.y) == WorldData.AIR:
			_set_held(t, 0)
			ok = world.request_set_block(t, held, true)
	else:
		var id := world.data.get_block(t.x, t.y)
		if id > 0 and world.is_solid(t):
			_set_held(t, id)
			ok = world.request_set_block(t, WorldData.AIR, true)
	toggling = false
	return ok


## Mining an inactive block: it breaks (drops its item, and its actuator).
func request_break_held(t: Vector2i) -> bool:
	t = world.wrap_tile(t)
	var held := held_at(t)
	if held <= 0 or not Game.is_authority():
		return false
	_set_held(t, 0)
	var def := world.blocks.def(held)
	var pos := world.tile_to_world(t) + Vector2(TILE * 0.5, TILE * 0.5)
	if def:
		world.request_spawn_drop(def.drop_item if def.drop_item != &"" else def.id, 1, pos)
	if actuator_at(t):
		_set_bits(t, bits_at(t) & ~ACTUATOR)
		world.request_spawn_drop(&"actuator", 1, pos)
	EventBus.sound_requested.emit(&"block_break", pos)
	return true


## A block mined away (not toggled) drops its actuator.
func _on_block_changed(t: Vector2i, old: int, id: int) -> void:
	if toggling or old <= 0 or id != WorldData.AIR or not actuator_at(t):
		return
	_set_bits(t, bits_at(t) & ~ACTUATOR)
	world.request_spawn_drop(&"actuator", 1, world.tile_to_world(t) + Vector2(TILE * 0.5, TILE * 0.5))


# --- drawing -----------------------------------------------------------------------------

func _shows_wiring() -> bool:
	var p := world.player
	return p != null and p.held_item != null and p.held_item.wiring_tool != &""


func _icon(id: int) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var def := world.blocks.def(id)
	var item := ItemData.find(def.drop_item if def and def.drop_item != &"" else (def.id if def else &""))
	var tex: Texture2D = item.icon if item else null
	_icons[id] = tex
	return tex


func _draw() -> void:
	if world == null or world.data == null:
		return
	var view := world.voxels.view_tiles() if world.voxels else Rect2i()
	if view.size.x <= 0:
		return
	var show := _shows_wiring()
	var c0 := Vector2i(floori(view.position.x / float(ChunkData.SIZE)), floori(view.position.y / float(ChunkData.SIZE)))
	var c1 := Vector2i(floori((view.end.x - 1) / float(ChunkData.SIZE)), floori((view.end.y - 1) / float(ChunkData.SIZE)))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var c := world.data.peek_chunk(Vector2i(cx, cy))
			if c == null or (c.held.is_empty() and (not show or c.wiring.is_empty())):
				continue
			for ly in ChunkData.SIZE:
				for lx in ChunkData.SIZE:
					var i := ChunkData.local_index(lx, ly)
					var t := Vector2i(cx * ChunkData.SIZE + lx, cy * ChunkData.SIZE + ly)
					var p := Vector2(world.near_player_x(t.x * TILE), t.y * TILE)
					if not c.held.is_empty() and c.held[i] > 0:
						var tex := _icon(c.held[i])
						if tex:
							draw_texture_rect(tex, Rect2(p, Vector2(TILE, TILE)), false, Color(inactive_tint, inactive_alpha))
					if not show or c.wiring.is_empty():
						continue
					var b := c.wiring[i]
					if b & WIRE:
						# Fainter over furniture (a Lever), so it still shows.
						var k := 0.4 if c.objects[i] > 0 or (ly > 0 and c.objects[i - ChunkData.SIZE] > 0) else 1.0
						_draw_wire(p, t, Color(wire_edge, wire_edge.a * k), wire_px + 1.0)
						_draw_wire(p, t, Color(wire_color, wire_color.a * k), wire_px - 1.0)
					if b & ACTUATOR:
						draw_rect(Rect2(p + Vector2(1.5, 1.5), Vector2(TILE - 3, TILE - 3)), actuator_color, false, 1.0)
	for t in preview:
		var p := Vector2(world.near_player_x(t.x * TILE), t.y * TILE)
		var c := Color(1.0, 0.3, 0.25, 0.6) if preview_take else Color(wire_color, 0.55)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(TILE - 2, TILE - 2)), c)


## One wire tile: a square in the middle and a bar to each wired neighbor.
func _draw_wire(p: Vector2, t: Vector2i, col: Color, px: float) -> void:
	var mid := p + Vector2(TILE * 0.5, TILE * 0.5)
	draw_rect(Rect2(mid - Vector2(px, px) * 0.5, Vector2(px, px)), col)
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if wire_at(t + d):
			var end := mid + Vector2(d) * TILE * 0.5
			var r := Rect2(mid, Vector2.ZERO).expand(end).grow(px * 0.5)
			draw_rect(r, col)

