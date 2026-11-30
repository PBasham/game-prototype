class_name WaterFx
extends Node2D
## Phase 100: little droplets falling beside pouring water and splashing up where it
## lands, so a fall reads as rushing, trickling water (the detail the old voxel water
## had). Only a picture: no water is made or moved. VoxelLayer tells it which tiles pour
## (`add_pour`); it drops the ones that stop.
## Phase 102: droplets are art pixels (half a world pixel), more of them, splashes
## spread out sideways along the surface, and where a stream lands or a droplet drops
## back in, the surface ripples (WaterRipples).
## Phase 102b: drawn on the GPU (water_drops.gdshader). A droplet's whole flight is
## worked out when it's made (where it starts, its speed, when it lands), so the CPU
## never touches it again: thousands cost about what a dozen did.

## Droplets a second from a fully pouring tile (fewer for thin streams).
@export var drops_per_second := 14.0
## Splash droplets a second where a full stream lands.
@export var splashes_per_second := 26.0
## Droplets alive at most (the oldest are reused).
@export var max_particles := 8192
## Size of a droplet in world pixels (0.5 = one art pixel).
@export var drop_px := 0.5
## How hard a full stream churns the surface where it lands, and how hard a droplet
## falling back in pushes it (WaterRipples). One droplet in `drop_push_every` pushes.
@export var stream_push := 9.0
@export var drop_push := 2.5
@export var drop_push_every := 3
## World pixels a second squared.
@export var gravity := 420.0
## Phase 103: pixels that show water flowing from tile to tile (the sim moves water a
## tile at a time; these show it moving pixel by pixel). One pixel per this many units
## moved (16 units = one art row of a tile), at most `flow_per_tile` from one move and
## `flow_per_step` in all each step. Flows smaller than `flow_min_units` (a lake evening
## itself out) make none.
@export var flow_units_per_pixel := 10.0
@export var flow_per_tile := 6
@export var flow_per_step := 160
@export var flow_min_units := 8
## How fast flowing pixels go: falling (px a second, down) and spreading sideways.
@export var flow_fall_speed := Vector2(40.0, 100.0)
@export var flow_side_speed := Vector2(25.0, 70.0)
## Pouring tiles followed at most (nearest the screen first).
@export var max_pours := 400
## Tiles a droplet is followed down before it's simply let go.
@export var max_fall_tiles := 48

var layer: VoxelLayer
var _pours: Dictionary[Vector2i, bool] = {}
var _clock := 0.0
var _next := 0
var _mm: MultiMesh
var _mmi: MultiMeshInstance2D
var _mat: ShaderMaterial
# When each slot's droplet lands (for particle_count and nothing else).
var _ends := PackedFloat32Array()
# Ripples due when droplets land: [time, position].
var _due: Array[Array] = []
var _push_count := 0


func _ready() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = _pixel_mesh()
	_mm.instance_count = max_particles
	_mm.custom_aabb = AABB(Vector3(-1e7, -1e7, -1.0), Vector3(2e7, 2e7, 2.0))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://src/world/water_drops.gdshader")
	_mmi = MultiMeshInstance2D.new()
	_mmi.multimesh = _mm
	_mmi.material = _mat
	add_child(_mmi)
	_ends.resize(max_particles)
	_ends.fill(-1.0)
	# Every slot starts long dead.
	for i in max_particles:
		_mm.set_instance_custom_data(i, Color(0, 0, -1000.0, 0.0))


## A quad one droplet big, its corner at the origin.
func _pixel_mesh() -> ArrayMesh:
	var s := drop_px
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(s, 0), Vector2(s, s), Vector2(0, 0), Vector2(s, s), Vector2(0, s)])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func add_pour(t: Vector2i) -> void:
	if _pours.size() < max_pours * 4:
		_pours[t] = true


func clear() -> void:
	_pours.clear()
	_due.clear()
	_ends.fill(-1.0)
	if _mm:
		for i in max_particles:
			_mm.set_instance_custom_data(i, Color(0, 0, -1000.0, 0.0))


## Droplets in the air right now.
func particle_count() -> int:
	var n := 0
	for e in _ends:
		if e > _clock:
			n += 1
	return n


func _process(delta: float) -> void:
	if layer == null or layer.world == null:
		return
	delta = minf(delta, 0.05)
	_clock += delta
	_mat.set_shader_parameter("now", _clock)
	_mat.set_shader_parameter("gravity", gravity)
	_mat.set_shader_parameter("px", drop_px)
	_spawn(delta)
	_land_due()


## Makes a droplet at `p` (world pixels) moving `v` (px a second), falling under gravity,
## that lands on the first ground or still water below it (or after `life` seconds if
## that's sooner). Returns its slot.
func emit(p: Vector2, v: Vector2, life: float, col: Color, push := true) -> int:
	if _mm == null:
		return -1
	var land := _flight_time(p, v)
	if land > 0.0:
		life = minf(life, land)
	var i := _next
	_next = (_next + 1) % max_particles
	var at := (p / drop_px).floor() * drop_px
	_mm.set_instance_transform_2d(i, Transform2D(0.0, at))
	_mm.set_instance_color(i, col)
	_mm.set_instance_custom_data(i, Color(v.x, v.y, _clock, life))
	_ends[i] = _clock + life
	if push and land > 0.0 and land <= life + 0.001:
		_push_count += 1
		if _push_count % maxi(drop_push_every, 1) == 0:
			_due.append([_clock + land, p + v * land + Vector2(0, 0.5 * gravity * land * land)])
	return i


## Seconds until a droplet from `p` moving `v` meets ground or still water below it
## (straight down from where it ends up sideways is close enough), or -1.
func _flight_time(p: Vector2, v: Vector2) -> float:
	var surface := _landing_y(p)
	if surface == INF:
		return -1.0
	var d := surface - p.y
	if d <= 0.0 and v.y >= 0.0:
		return 0.02
	# p.y + v.y t + g t^2 / 2 = surface: the later root (on the way down).
	var disc := v.y * v.y + 2.0 * gravity * d
	if disc < 0.0:
		return -1.0
	return maxf((-v.y + sqrt(disc)) / gravity, 0.02)


## The y (world pixels) of the first ground or still water at or below `p`, or INF.
func _landing_y(p: Vector2) -> float:
	var t := layer.world.world_to_tile(p)
	for dy in max_fall_tiles:
		var tt := layer.world.wrap_tile(Vector2i(t.x, t.y + dy))
		if tt.y >= layer.world.data.height:
			return INF
		if layer.world.is_solid(tt):
			return float(tt.y * World.TILE)
		if layer.water.has(tt) and not layer._pours(tt):
			var top := float(tt.y * World.TILE) + World.TILE * (1.0 - float(layer.water_units(tt)) / VoxelLayer.FULL)
			if dy > 0 or top >= p.y:
				return top
	return INF


## Droplets that have landed in water push its surface.
func _land_due() -> void:
	if _due.is_empty() or layer.water_ripples == null:
		return
	var keep: Array[Array] = []
	for d: Array in _due:
		if float(d[0]) <= _clock:
			layer.water_ripples.disturb(d[1] as Vector2, drop_push, 1.0)
		else:
			keep.append(d)
	_due = keep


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
		if randf() < drops_per_second * amount * delta:
			var side := -1.0 if randf() < 0.5 else 1.0
			emit(Vector2(x + side * (half + randf_range(0.0, 1.5)), t.y * World.TILE + randf() * World.TILE),
				Vector2(side * randf_range(0.0, 8.0), randf_range(30.0, 80.0)), 3.0, col)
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
				# Mostly out to the sides, low: the stream spreading as it hits.
				var dir := -1.0 if randf() < 0.5 else 1.0
				emit(Vector2(x + randf_range(-half, half), surface - 0.5),
					Vector2(dir * randf_range(15.0, 55.0), randf_range(-60.0, -15.0)), randf_range(0.25, 0.6), col, false)


## Phase 106: the C++ step's flow events, [x, y, from (0 above, -1 left, 1 right),
## units] each, already limited to the screen and to flow_per_step.
func flow_events(ev: PackedInt32Array) -> void:
	if ev.is_empty() or _mm == null or layer == null or layer.world == null:
		return
	var fresh := layer.water_view_color(false)
	var salt := layer.water_view_color(true)
	var budget := flow_per_step
	for i in range(0, ev.size(), 4):
		var t := Vector2i(ev[i], ev[i + 1])
		var from := ev[i + 2]
		var moved := ev[i + 3]
		var v: int = layer.water.get(t, 0)
		var col: Color = salt if VoxelLayer._salt(v) * 2 > VoxelLayer._fresh(v) + VoxelLayer._salt(v) else fresh
		var n := mini(ceili(moved / flow_units_per_pixel), flow_per_tile)
		var x0 := layer.world.near_player_x(float(t.x * World.TILE))
		var y0 := float(t.y * World.TILE)
		if from == 0:
			for k in n:
				emit(Vector2(x0 + randf() * World.TILE, y0 - randf() * World.TILE),
					Vector2(randf_range(-4.0, 4.0), randf_range(flow_fall_speed.x, flow_fall_speed.y)), 3.0, col, false)
		else:
			var s := Vector2i(layer.world.data.wrap_x(t.x + from), t.y)
			var su := layer.water_units(s)
			var top := y0 + World.TILE * (1.0 - clampf(float(su + moved) / VoxelLayer.FULL, 0.1, 1.0))
			var edge := x0 + (0.0 if from < 0 else float(World.TILE))
			for k in n:
				emit(Vector2(edge + from * randf() * 2.0, top + randf() * 2.0),
					Vector2(-from * randf_range(flow_side_speed.x, flow_side_speed.y), randf_range(-40.0, -8.0)), 1.5, col, false)
		budget -= n
		if budget <= 0:
			return


## Phase 103: the water step's changes (units gained or lost per tile): where a tile
## gained what the tile above or beside it lost, pixels fly that way.
func flow(deltas: Dictionary[Vector2i, int]) -> void:
	if deltas.is_empty() or _mm == null or layer == null or layer.world == null:
		return
	var view := layer.view_tiles().grow(2)
	var budget := flow_per_step
	var fresh := layer.water_view_color(false)
	var salt := layer.water_view_color(true)
	var w := layer.world.data.width
	for t: Vector2i in deltas:
		var gain: int = deltas[t]
		if gain < flow_min_units:
			continue
		if view.size.x > 0 and not _in_view(view, t):
			continue
		var v: int = layer.water.get(t, 0)
		var col: Color = salt if VoxelLayer._salt(v) * 2 > VoxelLayer._fresh(v) + VoxelLayer._salt(v) else fresh
		var x0 := layer.world.near_player_x(float(t.x * World.TILE))
		var y0 := float(t.y * World.TILE)
		# From above: falling pixels across the column.
		var up := Vector2i(t.x, t.y - 1)
		var lost_up: int = -deltas.get(up, 0)
		if lost_up >= flow_min_units:
			var n := mini(ceili(minf(gain, lost_up) / flow_units_per_pixel), flow_per_tile)
			for i in n:
				emit(Vector2(x0 + randf() * World.TILE, y0 - randf() * World.TILE),
					Vector2(randf_range(-4.0, 4.0), randf_range(flow_fall_speed.x, flow_fall_speed.y)), 3.0, col, false)
			budget -= n
		# From the sides: pixels skipping over from the higher tile.
		for d in [-1, 1]:
			var s := Vector2i(posmod(t.x + d, w), t.y)
			var lost: int = -deltas.get(s, 0)
			if lost < flow_min_units:
				continue
			var n := mini(ceili(minf(gain, lost) / flow_units_per_pixel), flow_per_tile)
			var su := layer.water_units(s)
			# The top of the water it came from (it's lower now; this is close enough).
			var top := y0 + World.TILE * (1.0 - clampf(float(su + lost) / VoxelLayer.FULL, 0.1, 1.0))
			var edge := x0 + (0.0 if d < 0 else float(World.TILE))
			for i in n:
				emit(Vector2(edge + d * randf() * 2.0, top + randf() * 2.0),
					Vector2(-d * randf_range(flow_side_speed.x, flow_side_speed.y), randf_range(-40.0, -8.0)), 1.5, col, false)
			budget -= n
		if budget <= 0:
			return


func _in_view(view: Rect2i, t: Vector2i) -> bool:
	var w := layer.world.data.width
	var dx := posmod(t.x - view.position.x, w)
	return dx < view.size.x and t.y >= view.position.y and t.y < view.end.y
