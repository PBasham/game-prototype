class_name WaterFx
extends Node2D
## Phase 100: little droplets falling beside pouring water and splashing up where it
## lands, so a fall reads as rushing, trickling water (the detail the old voxel water
## had). Only a picture: no water is made or moved. VoxelLayer tells it which tiles pour
## (`add_pour`); it drops the ones that stop.
## Phase 102: droplets are art pixels (half a world pixel), more of them, splashes
## spread out sideways along the surface, and where a stream lands or a droplet drops
## back in, the surface ripples (WaterRipples).

## Droplets a second from a fully pouring tile (fewer for thin streams).
@export var drops_per_second := 14.0
## Splash droplets a second where a full stream lands.
@export var splashes_per_second := 26.0
@export var max_particles := 1200
## Size of a droplet in world pixels (0.5 = one art pixel).
@export var drop_px := 0.5
## How hard a full stream churns the surface where it lands, and how hard a droplet
## falling back in pushes it (WaterRipples).
@export var stream_push := 9.0
@export var drop_push := 2.5
## World pixels a second squared.
@export var gravity := 420.0
## Pouring tiles followed at most (nearest the screen first).
@export var max_pours := 400

var layer: VoxelLayer
var _pours: Dictionary[Vector2i, bool] = {}
# Particles: position, velocity (px), life left (s), color.
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _col := PackedColorArray()


func add_pour(t: Vector2i) -> void:
	if _pours.size() < max_pours * 4:
		_pours[t] = true


func clear() -> void:
	_pours.clear()
	_pos.clear()
	_vel.clear()
	_life.clear()
	_col.clear()


func particle_count() -> int:
	return _pos.size()


func _process(delta: float) -> void:
	if layer == null or layer.world == null:
		return
	delta = minf(delta, 0.05)
	_spawn(delta)
	_move(delta)
	queue_redraw()


func _spawn(delta: float) -> void:
	var view := layer.view_tiles().grow(4)
	var fresh := layer.water_view_color(false)
	var salt := layer.water_view_color(true)
	var n := 0
	for t: Vector2i in _pours.keys():
		if not layer._pours(t):
			_pours.erase(t)
			continue
		if view.size.x > 0 and not _in_view(view, t):
			continue
		n += 1
		if n > max_pours:
			break
		var v: int = layer.water[t]
		var amount := float(VoxelLayer._fresh(v) + VoxelLayer._salt(v)) / VoxelLayer.FULL
		var col: Color = salt if VoxelLayer._salt(v) * 2 > VoxelLayer._fresh(v) + VoxelLayer._salt(v) else fresh
		var x := layer.world.near_player_x(t.x * World.TILE + World.TILE * 0.5)
		var half := clampf(amount * World.TILE, 1.0, World.TILE) * 0.5
		# Droplets beside the stream.
		if randf() < drops_per_second * amount * delta and _pos.size() < max_particles:
			var side := -1.0 if randf() < 0.5 else 1.0
			_add(Vector2(x + side * (half + randf_range(0.0, 1.5)), t.y * World.TILE + randf() * World.TILE),
				Vector2(side * randf_range(0.0, 8.0), randf_range(30.0, 80.0)), randf_range(0.4, 0.9), col)
		# A splash where it lands: the first tile under it that isn't pouring.
		var below := Vector2i(t.x, t.y + 1)
		if layer._pours(below):
			continue
		var surface := float(below.y * World.TILE)
		var bu := layer.water_units(below)
		if bu > 0:
			surface += World.TILE * (1.0 - float(bu) / VoxelLayer.FULL)
		if bu > 0 and layer.water_ripples:
			# A steady push, unevenly (it churns rather than just dipping).
			layer.water_ripples.disturb(Vector2(x + randf_range(-half, half), surface), stream_push * amount * delta * randf_range(0.0, 2.0) * 10.0, maxf(half, 1.0))
		if randf() < splashes_per_second * amount * delta * 2.0:
			for k in randi_range(2, 4):
				if _pos.size() >= max_particles:
					break
				# Mostly out to the sides, low: the stream spreading as it hits.
				var dir := -1.0 if randf() < 0.5 else 1.0
				_add(Vector2(x + randf_range(-half, half), surface - 0.5),
					Vector2(dir * randf_range(15.0, 55.0), randf_range(-60.0, -15.0)), randf_range(0.25, 0.6), col)


func _in_view(view: Rect2i, t: Vector2i) -> bool:
	var w := layer.world.data.width
	var dx := posmod(t.x - view.position.x, w)
	return dx < view.size.x and t.y >= view.position.y and t.y < view.end.y


func _add(p: Vector2, v: Vector2, life: float, c: Color) -> void:
	_pos.append(p)
	_vel.append(v)
	_life.append(life)
	_col.append(c)


func _move(delta: float) -> void:
	var i := 0
	while i < _pos.size():
		_life[i] -= delta
		var v := _vel[i]
		v.y += gravity * delta
		_vel[i] = v
		var p := _pos[i] + v * delta
		_pos[i] = p
		var gone := _life[i] <= 0.0
		if not gone and v.y > 0.0:
			# Falling back into water or onto ground: it's gone.
			var t := Vector2i(floori(p.x / World.TILE), floori(p.y / World.TILE))
			# Passing through a falling stream is fine; resting water ends it.
			var wt := layer.world.wrap_tile(t)
			if layer.world.is_solid(wt):
				gone = true
			elif layer.liquid_at(p) and not layer._pours(wt):
				gone = true
				if layer.water_ripples:
					layer.water_ripples.disturb(p, drop_push, 1.0)
		if gone:
			var last := _pos.size() - 1
			_pos[i] = _pos[last]
			_vel[i] = _vel[last]
			_life[i] = _life[last]
			_col[i] = _col[last]
			_pos.resize(last)
			_vel.resize(last)
			_life.resize(last)
			_col.resize(last)
			continue
		i += 1


func _draw() -> void:
	for i in _pos.size():
		var c := _col[i]
		c.a = clampf(_life[i] * 2.5, 0.0, 0.85)
		draw_rect(Rect2((_pos[i] / drop_px).floor() * drop_px, Vector2(drop_px, drop_px)), c)
