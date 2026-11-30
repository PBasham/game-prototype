class_name SeaFlora
extends Node2D
## Plants of the sea and its shore (Phase 56): seagrass and swaying kelp on the sea and
## pond floors, dune grass on dry beach sand. Where they are comes from the world
## generator (WorldGenerator.sea_plant_at), and a plant shows while its ground is still
## there with room above it (dig the sand out and it's gone). Drawn behind the water
## (Phase 99b), so the water itself tints what's under it. Kelp can be mined (Phase 66): it drops
## Kelp and grows back after kelp_regrow_days.

const TILE := World.TILE

## How far kelp tips sway (world pixels at the top), and how fast.
@export var kelp_sway_px := 2.5
@export var kelp_sway_speed := 1.3
@export var grass_sway_px := 0.6
## Mining kelp: one Kelp for every kelp_tiles_per_item tiles of it (at least 1), and it
## grows back after this many in-game days.
@export var kelp_tiles_per_item := 3
@export var kelp_regrow_days := 1.0

var world: World
var _kelp: Texture2D
var _kelp_top: Texture2D
var _seagrass: Array[Texture2D] = []
var _dune: Array[Texture2D] = []
## Column -> generator plant (cached: the generator's answer never changes).
var _cache: Dictionary[int, Vector3i] = {}
## Kelp cut down: column -> the day (clock.day + clock.time) it was cut. Saved.
var cut: Dictionary[int, float] = {}
## Phase 109: the plants are drawn once for an area around the view (tiles) and only
## redrawn when the view leaves it, a block changes nearby or kelp is cut or regrows;
## the sway itself is the shader's (sea_flora.gdshader).
var _drawn := Rect2i()
var _redraw_left := 0.0
## Tiles drawn beyond the view each side, so moving doesn't redraw every frame.
@export var draw_margin_tiles := 24


func setup(w: World) -> void:
	world = w
	_kelp = load("res://assets/decor/kelp.png") as Texture2D
	_kelp_top = load("res://assets/decor/kelp_top.png") as Texture2D
	for i in 3:
		_seagrass.append(load("res://assets/decor/seagrass_%d.png" % i) as Texture2D)
	for i in 2:
		_dune.append(load("res://assets/decor/dune_grass_%d.png" % i) as Texture2D)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/world/sea_flora.gdshader")
	mat.set_shader_parameter("speed", kelp_sway_speed)
	material = mat
	w.block_changed.connect(func(t: Vector2i, _o: int, _n: int) -> void:
		if _drawn.grow(2).has_point(t):
			_drawn = Rect2i())


func plant_at(x: int) -> Vector3i:
	var wx := world.data.wrap_x(x)
	if not _cache.has(wx):
		_cache[wx] = world.generator.sea_plant_at(wx) if world.generator else Vector3i.ZERO
	return _cache[wx]


## The day now, counting the fraction (for regrowth).
func _today() -> float:
	return float(world.clock.day) + world.clock.time if world.clock else 0.0


## True while this column's kelp is cut (it grows back after kelp_regrow_days).
func is_cut(x: int) -> bool:
	var wx := world.data.wrap_x(x)
	if not cut.has(wx):
		return false
	if _today() - cut[wx] >= kelp_regrow_days:
		cut.erase(wx)
		return false
	return true


## True when tile t is a piece of standing kelp.
func kelp_at(t: Vector2i) -> bool:
	var p := plant_at(t.x)
	if p.x != 2 or t.y >= p.z or t.y < p.z - p.y or is_cut(t.x):
		return false
	var wx := world.data.wrap_x(t.x)
	if not world.is_solid(Vector2i(wx, p.z)):
		return false
	for y in range(t.y, p.z):
		if world.is_solid(Vector2i(wx, y)):
			return false
	return true


## Cuts the kelp at tile t: drops Kelp (one per kelp_tiles_per_item of its height).
func request_harvest(t: Vector2i) -> bool:
	if not Game.is_authority() or not kelp_at(t):
		return false
	var p := plant_at(t.x)
	var wx := world.data.wrap_x(t.x)
	var tall := 0
	for i in p.y:
		if world.is_solid(Vector2i(wx, p.z - 1 - i)):
			break
		tall += 1
	cut[wx] = _today()
	_drawn = Rect2i()
	var at := world.tile_to_world(t) + Vector2(4, 4)
	world.request_spawn_drop(&"kelp", maxi(1, tall / maxi(kelp_tiles_per_item, 1)), at)
	EventBus.sound_requested.emit(&"mine_hit", at)
	return true


func to_dict() -> Dictionary:
	var out := {}
	for x: int in cut:
		out[str(x)] = cut[x]
	return out


func from_dict(d: Dictionary) -> void:
	for key: String in d:
		cut[int(key)] = float(d[key])


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	# Kelp regrowing shows within a second.
	_redraw_left -= delta
	if _redraw_left <= 0.0:
		_redraw_left = 1.0
		if not cut.is_empty():
			_drawn = Rect2i()
	var view := _view_tiles()
	if _drawn.encloses(view):
		return
	_drawn = view.grow(draw_margin_tiles)
	queue_redraw()


func _view_tiles() -> Rect2i:
	var vp := get_viewport()
	var view := vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	var x0 := floori(view.position.x / TILE) - 1
	var y0 := floori(view.position.y / TILE) - 1
	return Rect2i(x0, y0, ceili(view.end.x / TILE) + 1 - x0, ceili(view.end.y / TILE) + 24 - y0)


## A sway as a vertex color for sea_flora.gdshader (see there).
func _sway(k: float, phase: float, amp: float, speed := 1.0) -> Color:
	return Color(k, fposmod(phase / TAU, 1.0), amp / 8.0, speed)


func _draw() -> void:
	if world == null or world.player == null or world.generator == null or _drawn.size.x == 0:
		return
	var x0 := _drawn.position.x
	var x1 := _drawn.end.x
	var y0 := _drawn.position.y
	var y1 := _drawn.end.y
	for x in range(x0, x1 + 1):
		var p := plant_at(x)
		if p.x == 0 or p.z < y0 or p.z > y1:
			continue
		var wx := world.data.wrap_x(x)
		if not world.is_solid(Vector2i(wx, p.z)) or world.is_solid(Vector2i(wx, p.z - 1)):
			continue
		var base := Vector2(x * TILE, p.z * TILE)
		var phase := x * 0.7
		match p.x:
			1:
				_draw_tuft(_seagrass[p.y % _seagrass.size()], base, Vector2(TILE, TILE), _sway(1.0, phase, grass_sway_px))
			3:
				_draw_tuft(_dune[p.y % _dune.size()], base, Vector2(TILE, TILE * 1.5), _sway(1.0, phase * 0.6, grass_sway_px, 0.6))
			2:
				if is_cut(x):
					continue
				for i in p.y:
					var ty := p.z - 1 - i
					if world.is_solid(Vector2i(wx, ty)):
						break
					var k := float(i + 1) / float(p.y)
					var tex := _kelp_top if i == p.y - 1 else _kelp
					draw_texture_rect(tex, Rect2(Vector2(base.x, ty * TILE), Vector2(TILE, TILE)), false,
						_sway(k, phase - i * 0.35, kelp_sway_px))


func _draw_tuft(tex: Texture2D, base: Vector2, size: Vector2, sway: Color) -> void:
	# Lean the top: two halves, the upper one sways (the shader moves it), the lower doesn't.
	var half := size.y * 0.5
	var still := Color(0.0, 0.0, 0.0, 1.0)
	draw_texture_rect_region(tex, Rect2(base + Vector2(0.0, -size.y), Vector2(size.x, half)),
		Rect2(Vector2.ZERO, Vector2(tex.get_width(), tex.get_height() * 0.5)), sway)
	draw_texture_rect_region(tex, Rect2(base + Vector2(0.0, -half), Vector2(size.x, half)),
		Rect2(Vector2(0.0, tex.get_height() * 0.5), Vector2(tex.get_width(), tex.get_height() * 0.5)), still)
