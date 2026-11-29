class_name WaterRipples
extends Node
## Phase 102: ripples on water surfaces, a height every half tile (the shader blends
## between them, so the surface moves pixel by pixel), so water sloshes where a stream lands, a droplet drops in or you wade and
## jump through it, then settles flat. Only a picture: the water itself (VoxelLayer's tile
## amounts) never moves, so nothing here is shared in multiplayer; every player's game
## makes its own ripples.
##
## A ripple lives on a surface: the top water tile of a column (water in it, none above,
## not pouring). Heights are art pixels (+ = down into the water, - = a crest above it)
## and spread like a string (each column pulled toward its neighbors), fading out. Only
## disturbed columns are simulated. water.gdshader draws them from a small texture over
## the screen (`ripple_tex`).

## Pull toward the neighbors (how fast a ripple travels).
@export var spread := 400.0
## Pull back to flat.
@export var stiffness := 4.0
## How fast ripples fade (per second).
@export var damping := 2.2
## Largest height in art pixels either way.
@export var max_height := 5.0
## Simulation steps a second.
@export var steps_per_second := 30.0
## Most columns moving at once (the farthest from you stop first).
@export var max_columns := 3000
## Disturbance from you: crossing the surface, and wading along it (per tile a second).
@export var player_splash := 22.0
@export var player_wade := 1.2

const COL_PX := 4  # world pixels a column
const COLS := World.TILE / COL_PX  # columns a tile
const TEX_MAX_W := 4096

var layer: VoxelLayer
# (art column, tile row) -> height, velocity. Columns are in "near the player" x, like
# what's drawn, so they don't jump at the world's seam.
var _h: Dictionary[Vector2i, float] = {}
var _v: Dictionary[Vector2i, float] = {}
# Bit 1: no surface to the left (a wall), 2: none to the right.
var _walls: Dictionary[Vector2i, int] = {}
var _acc := 0.0
var _img: Image
var _tex: ImageTexture
var _bytes := PackedByteArray()
var _was_wet := false
# Surface or not, per tile, for this step (16 columns share a tile).
var _surf_cache: Dictionary[Vector2i, bool] = {}
var _last_player := Vector2.ZERO


func active_count() -> int:
	return _h.size()


## Pushes the surface near `pos` (world pixels) down by `strength` art pixels a second
## (negative lifts it), over `width_px` world pixels.
func disturb(pos: Vector2, strength: float, width_px: float = 2.0) -> void:
	if layer == null or layer.world == null:
		return
	var row := _surface_row_near(pos)
	if row == -2147483648:
		return
	var c0 := floori((pos.x - width_px * 0.5) / COL_PX)
	var c1 := floori((pos.x + width_px * 0.5) / COL_PX)
	for c in range(c0, c1 + 1):
		var k := Vector2i(c, row)
		if not _h.has(k):
			if _h.size() >= max_columns or not _is_surface_col(k):
				continue
			_add_column(k)
		_v[k] += strength


## Height in art pixels at world x `x` and a tile row (0 when still), at its column.
func height_at(x: float, row: int) -> float:
	return _h.get(Vector2i(floori(x / COL_PX), row), 0.0)


func clear() -> void:
	_h.clear()
	_v.clear()
	_walls.clear()


func _process(delta: float) -> void:
	if layer == null or layer.world == null:
		return
	_player_splashes(delta)
	_acc = minf(_acc + delta, 0.1)
	var dt := 1.0 / steps_per_second
	while _acc >= dt:
		_acc -= dt
		_step(dt)
	_upload()


## One step of the string: every moving column (and the still ones beside them) pulled
## toward its neighbors and back to flat. A column's walls (no surface beside it) are
## found once, when it starts moving.
func _step(dt: float) -> void:
	if _h.is_empty():
		return
	_surf_cache.clear()
	if (Engine.get_process_frames() & 63) == 0:
		_drop_dry()
	var keys := _h.keys()
	var n := keys.size()
	var acc := PackedFloat32Array()
	acc.resize(n)
	var spawn: Array[Vector2i] = []
	for i in n:
		var k: Vector2i = keys[i]
		var h: float = _h[k]
		var walls: int = _walls[k]
		var lk := Vector2i(k.x - 1, k.y)
		var rk := Vector2i(k.x + 1, k.y)
		var l: float = h if walls & 1 else _h.get(lk, 0.0)
		var r: float = h if walls & 2 else _h.get(rk, 0.0)
		acc[i] = spread * (l + r - 2.0 * h) - stiffness * h - damping * _v[k]
		if absf(h) > 0.02:
			if not (walls & 1) and not _h.has(lk):
				spawn.append(lk)
			if not (walls & 2) and not _h.has(rk):
				spawn.append(rk)
	for i in n:
		var k: Vector2i = keys[i]
		var v: float = _v[k] + acc[i] * dt
		var h: float = clampf(_h[k] + v * dt, -max_height, max_height)
		if absf(h) < 0.03 and absf(v) < 0.05:
			_h.erase(k)
			_v.erase(k)
			_walls.erase(k)
			continue
		_v[k] = v
		_h[k] = h
	for k in spawn:
		if _h.size() >= max_columns:
			break
		if not _h.has(k):
			_add_column(k)


## Starts a still column moving (its walls found now).
func _add_column(k: Vector2i) -> void:
	_h[k] = 0.0
	_v[k] = 0.0
	var walls := 0
	if not _is_surface_col(Vector2i(k.x - 1, k.y)):
		walls |= 1
	if not _is_surface_col(Vector2i(k.x + 1, k.y)):
		walls |= 2
	_walls[k] = walls


## Columns whose water is gone (drained, mined out) stop.
func _drop_dry() -> void:
	for k: Vector2i in _h.keys():
		if not _is_surface_col(k):
			_h.erase(k)
			_v.erase(k)
			_walls.erase(k)


## True when the art column's tile at that row is a water surface (water, none above,
## not pouring).
func _is_surface_col(k: Vector2i) -> bool:
	var t := Vector2i(floori(k.x / float(COLS)), k.y)
	var hit: Variant = _surf_cache.get(t)
	if hit == null:
		hit = _is_surface(layer.world.wrap_tile(t))
		_surf_cache[t] = hit
	return hit


func _is_surface(t: Vector2i) -> bool:
	if not layer.water.has(t) or layer._pours(t):
		return false
	# Uncovered, as VoxelLayer._encode_water decides (a few drops above don't count).
	var up := Vector2i(t.x, t.y - 1)
	var covered := layer.water.has(up) and (layer.water_units(up) >= 8 or layer._pours(up))
	return not covered and not layer.world.is_solid(up)


## The tile row of the surface at `pos` (its tile or one above or below), or the
## smallest int when there's none.
func _surface_row_near(pos: Vector2) -> int:
	var t := layer.world.wrap_tile(layer.world.world_to_tile(pos))
	for dy in [0, 1, -1, 2]:
		var s := Vector2i(t.x, t.y + dy)
		if _is_surface(s):
			return s.y
	return -2147483648


## You splash: a big push crossing the surface (falling in, jumping out), ripples while
## you wade along it.
func _player_splashes(delta: float) -> void:
	var p := layer.world.player
	if p == null:
		return
	var feet := p.global_position
	var moved := feet - _last_player
	_last_player = feet
	if moved.length() > 64.0:
		return  # teleported
	# The surface in your column, from your feet up to your head.
	var col := layer.world.wrap_tile(layer.world.world_to_tile(feet))
	var surface := Vector2i(0, -2147483648)
	for dy in range(0, 9):
		var t := Vector2i(col.x, col.y - dy)
		if _is_surface(t):
			surface = t
			break
	var wet := surface.y != -2147483648
	if wet != _was_wet and delta > 0.0:
		var speed := absf(moved.y) / delta / World.TILE
		var at := Vector2(feet.x, surface.y * World.TILE if wet else feet.y)
		disturb(at, player_splash * clampf(speed / 10.0, 0.4, 2.0) * (1.0 if moved.y > 0.0 else -0.7), 20.0)
	elif wet and absf(moved.x) > 0.0 and delta > 0.0:
		var wade := absf(moved.x) / delta / World.TILE
		disturb(Vector2(feet.x + signf(moved.x) * 10.0, surface.y * World.TILE), player_wade * wade, 6.0)
	_was_wet = wet


## The heights near the screen go to the shader as an R8 texture: one texel a column
## (half a tile) and tile row, 128 = flat, 1 = one art pixel.
func _upload() -> void:
	var view := layer.view_tiles()
	if view.size.x <= 0:
		return
	var w := mini(view.size.x * COLS, TEX_MAX_W)
	var h := view.size.y
	if _img == null or _img.get_width() != w or _img.get_height() != h:
		_img = Image.create_empty(w, h, false, Image.FORMAT_R8)
		_tex = null
		_bytes.resize(w * h)
	_bytes.fill(128)
	var ox := view.position.x * COLS
	var oy := view.position.y
	for k: Vector2i in _h:
		var x := k.x - ox
		var y := k.y - oy
		if x >= 0 and x < w and y >= 0 and y < h:
			_bytes[y * w + x] = clampi(128 + roundi(_h[k]), 1, 255)
	_img.set_data(w, h, false, Image.FORMAT_R8, _bytes)
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
	else:
		_tex.update(_img)
	var m := layer.water_view.material as ShaderMaterial
	m.set_shader_parameter("ripple_tex", _tex)
	m.set_shader_parameter("ripple_origin", Vector2(ox, oy))
	m.set_shader_parameter("ripple_size", Vector2(w, h))
