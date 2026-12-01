extends GutTest
## Phase 97e: water is drawn on the GPU from per-tile data (WaterView, water.gdshader).

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World
var v: VoxelLayer
var spot: Vector2i


func before_each() -> void:
	Game.world_info = WorldInfo.test_course()
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)
	v = w.voxels
	v.set_physics_process(false)
	var feet := w.world_to_tile(w.player.global_position)
	spot = Vector2i(feet.x + 12, feet.y - 30)


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func _data(t: Vector2i) -> Array[Color]:
	var r := Vector2i(t.x / WaterView.REGION, t.y / WaterView.REGION)
	var entry: Array = v.water_view._regions.get(r, [])
	if entry.is_empty():
		return [Color(0, 0, 0, 0), Color(0, 0, 0, 0)]
	var img := entry[0] as Image
	var lx := t.x - r.x * WaterView.REGION
	var ly := t.y - r.y * WaterView.REGION
	return [img.get_pixel(lx, ly), img.get_pixel(lx + WaterView.REGION, ly)]


func test_a_full_tile_is_encoded_resting_and_full() -> void:
	w.request_set_block(spot + Vector2i(0, 1), w.blocks.index_of(&"stone"))  # on the ground
	v.request_fill(spot, &"water")
	v._flush_paint()
	var d := _data(spot)
	assert_eq(d[0].r8 & 3, 1, "resting")
	assert_eq(d[1].b8 | (d[1].a8 << 8), 0xFFFF, "every art row filled")
	assert_eq(d[1].r8 | (d[1].g8 << 8), 0xFFFF, "every cell open")


func test_emptied_water_is_cleared() -> void:
	v.request_fill(spot, &"water")
	v._flush_paint()
	v.take_liquid(Rect2i(spot, Vector2i.ONE), VoxelLayer.CELLS)
	v._flush_paint()
	assert_eq(_data(spot)[0].r8 & 3, 0, "nothing drawn")


func test_rock_beside_water_gets_a_fringe() -> void:
	var stone := w.blocks.index_of(&"stone")
	w.request_set_block(spot + Vector2i(1, 0), stone)
	w.request_set_block(spot + Vector2i(0, 1), stone)
	v.request_fill(spot, &"water")
	v._flush_paint()
	var d := _data(spot + Vector2i(1, 0))
	assert_eq(d[0].r8 & 3, 3, "rock edge kind")
	assert_ne(d[1].r8 | (d[1].g8 << 8), 0, "filled beside the water on its left")


## A few units above a nearly full tile rest on it; they aren't drawn as a tall falling
## column (Phase 97f: those flickered on lake surfaces).
func test_drops_on_a_nearly_full_tile_dont_draw_as_a_column() -> void:
	var stone := w.blocks.index_of(&"stone")
	w.request_set_block(spot + Vector2i(0, 1), stone)
	v._set_water(spot, VoxelLayer.FULL - 6, 0)
	v._set_water(spot + Vector2i(0, -1), 10, 0)
	v._flush_paint()
	assert_ne(_data(spot + Vector2i(0, -1))[0].r8 & 3, 2, "not a pouring column")


func test_liquid_at_a_full_tile() -> void:
	v.request_fill(spot, &"water")
	assert_true(v.liquid_at(Vector2(spot * World.TILE) + Vector2(4, 4)))
	assert_false(v.liquid_at(Vector2((spot + Vector2i(0, -3)) * World.TILE) + Vector2(4, 4)))


func test_pouring_water_makes_droplets_that_survive_beside_it() -> void:
	# Half a tile of water in open air pours; WaterFx follows it and drops beside it.
	v.water[spot] = VoxelLayer.FULL / 2
	v._repaint_water(spot, 0, VoxelLayer.FULL / 2)
	assert_true(v._pours(spot), "half a tile in the air pours")
	assert_true(v.water_fx._pours.has(spot), "WaterFx follows the pour")
	v.water_fx.drops_per_second = 100000.0
	v.water_fx.splashes_per_second = 0.0
	v.water_fx._spawn(0.1)
	assert_gt(v.water_fx.particle_count(), 0, "droplets spawned")
	v.water_fx._clock += 0.05
	assert_gt(v.water_fx.particle_count(), 0, "droplets beside the stream aren't killed at once")
	v.water.erase(spot)
	v.water_fx._spawn(0.0)
	assert_false(v.water_fx._pours.has(spot), "a stopped pour is dropped")


func _pool(width: int) -> Array[Vector2i]:
	# A row of full water tiles in open air with stone under it (a one-tile-deep pool).
	var stone := w.blocks.index_of(&"stone")
	var tiles: Array[Vector2i] = []
	for x in range(-1, width + 1):
		w.request_set_block(spot + Vector2i(x, 1), stone)
	w.request_set_block(spot + Vector2i(-1, 0), stone)
	w.request_set_block(spot + Vector2i(width, 0), stone)
	for x in width:
		v.request_fill(spot + Vector2i(x, 0), &"water")
		tiles.append(spot + Vector2i(x, 0))
	v._flush_paint()
	return tiles


func test_a_pool_surface_is_flagged_for_ripples() -> void:
	var tiles := _pool(4)
	assert_eq(_data(tiles[1])[0].r8 & 64, 64, "surface tile")
	assert_true(v.water_ripples._is_surface(tiles[1]))


func test_ripples_spread_and_settle() -> void:
	var tiles := _pool(10)
	var r := v.water_ripples
	var at := Vector2(tiles[5] * World.TILE) + Vector2(4, 0)
	r.disturb(at, 40.0, 2.0)
	assert_gt(r.active_count(), 0)
	for i in 3:
		r._step(1.0 / 30.0)
	assert_gt(absf(r.height_at(at.x, tiles[5].y)), 0.1, "pushed down")
	for i in 9:
		r._step(1.0 / 30.0)
	assert_gt(absf(r.height_at(at.x + 2 * World.TILE, tiles[5].y)), 0.0001, "spread along the surface")
	for i in 600:
		r._step(1.0 / 30.0)
	assert_eq(r.active_count(), 0, "settled flat again")


func test_a_full_tile_in_the_air_pours() -> void:
	# Phase 102: falling full water is drawn as a stream with broken-up edges.
	v.request_fill(spot, &"water")
	v._flush_paint()
	var d := _data(spot)
	assert_eq(d[0].r8 & 3, 2, "pouring")
	assert_eq(d[0].r8 & (16 | 32 | 128), 16 | 32 | 128, "open left, right and above")


func test_ripples_stay_on_the_water() -> void:
	var tiles := _pool(2)
	var r := v.water_ripples
	r.disturb(Vector2(tiles[0] * World.TILE) + Vector2(4, 0), 60.0, 2.0)
	for i in 30:
		r._step(1.0 / 30.0)
	var wall_x := (tiles[1].x + 1) * World.TILE + 2.0
	assert_eq(r.height_at(wall_x, tiles[0].y), 0.0, "nothing beyond the pool's wall")
	r.disturb(Vector2(spot * World.TILE) + Vector2(4, -40 * World.TILE), 60.0)
	assert_lte(r.active_count(), 2 * WaterRipples.COLS, "no ripples in the air")


func test_flowing_water_makes_pixels() -> void:
	# Phase 103: water moving from tile to tile shows as flying pixels.
	var fx := v.water_fx
	var before := fx.particle_count()
	var below := spot + Vector2i(0, 1)
	var beside := spot + Vector2i(1, 0)
	v.water[below] = 64
	v.water[beside] = 64
	var deltas: Dictionary[Vector2i, int] = {spot: -128, below: 64, beside: 64}
	fx.flow(deltas)
	assert_gt(fx.particle_count(), before, "pixels for the fall and the spread")
	var calm: Dictionary[Vector2i, int] = {spot: -2, beside: 2}
	var n := fx.particle_count()
	fx.flow(calm)
	assert_eq(fx.particle_count(), n, "a lake evening out by a couple of units makes none")


func test_water_steps_feed_flow_pixels() -> void:
	v.pour_pixels = false  # Phase 111: with drops on, the fall is drops instead
	v.request_fill(spot, &"water")
	v.set_physics_process(true)
	await wait_physics_frames(10)
	assert_gt(v.water_fx.particle_count(), 0, "falling water made pixels")
