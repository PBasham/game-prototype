extends GutTest
## Phase 108: pixel water on a real world (CellWaterWorld), in the Water Test World.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World


func before_each() -> void:
	Game.world_info = WorldInfo.water_test(4242)
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func _lake() -> Rect2i:
	var gen := w.generator as WaterTestGenerator
	for s: Array in gen.shapes:
		if s[1] == &"fresh":
			return s[0]
	return Rect2i()


func _start() -> CellWaterWorld:
	var lake := _lake()
	w.teleport_player(w.tile_to_world(Vector2i(lake.get_center().x, lake.position.y - 4)))
	await wait_physics_frames(20)
	w.voxels._queue_generated()
	w.voxels.flush_imports()
	var pw := CellWaterWorld.new()
	pw.name = "CellWaterWorld"
	w.add_child(pw)
	pw.start(w)
	await wait_physics_frames(10)
	return pw


func test_the_lake_turns_into_pixels_and_you_can_swim_in_it() -> void:
	if not ClassDB.class_exists(&"CellWater"):
		pending("native library missing")
		return
	var pw: CellWaterWorld = await _start()
	var lake := _lake()
	var lake_water := _sum(lake)
	assert_gt(lake_water, 0)
	assert_eq(w.voxels.pixel_world, pw)
	assert_false(w.voxels.water_view.visible, "tile water hidden")
	assert_gt(int(pw.sim.call("water_count")), 1000, "the lake is pixels now")
	var deep := w.tile_to_world(Vector2i(lake.get_center().x, lake.end.y - 2)) + Vector2(4, 4)
	assert_true(w.voxels.liquid_at(deep), "swimming reads the pixels")
	assert_false(w.voxels.liquid_at(deep + Vector2(0, -lake.size.y * World.TILE - 40)), "air above the lake")
	pw.queue_free()
	await wait_physics_frames(2)
	assert_null(w.voxels.pixel_world)
	assert_true(w.voxels.water_view.visible, "tile water back")
	assert_eq(_sum(lake), lake_water, "the tile water was never touched")


func _sum(r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			n += w.voxels.water_units(Vector2i(x, y))
	return n


func test_the_window_follows_and_keeps_what_left() -> void:
	if not ClassDB.class_exists(&"CellWater"):
		pending("native library missing")
		return
	var pw: CellWaterWorld = await _start()
	var before := pw.origin
	# Change the lake (a hole in its floor), so its chunk is worth keeping.
	var lake0 := _lake()
	w.request_set_block(Vector2i(lake0.get_center().x, lake0.end.y), 0)
	await wait_physics_frames(10)
	w.teleport_player(w.player.global_position + Vector2(5 * 32 * World.TILE, 0))
	await wait_physics_frames(5)
	assert_ne(pw.origin, before, "the window moved")
	assert_gt(pw._store.size(), 0, "chunks whose water changed are kept")
	assert_lt(pw._store.size(), 10, "untouched ones aren't")
	w.teleport_player(w.player.global_position - Vector2(5 * 32 * World.TILE, 0))
	await wait_physics_frames(30)
	var lake := _lake()
	var deep := w.tile_to_world(Vector2i(lake.get_center().x, lake.end.y - 2)) + Vector2(4, 4)
	assert_true(w.voxels.liquid_at(deep), "the lake came back from what was kept")


func test_digging_opens_the_pixels() -> void:
	if not ClassDB.class_exists(&"CellWater"):
		pending("native library missing")
		return
	var pw: CellWaterWorld = await _start()
	var lake := _lake()
	var floor_tile := Vector2i(lake.get_center().x, lake.end.y)
	if not w.is_solid(floor_tile):
		pending("no floor under this lake")
		return
	var l := pw._local_cell(floor_tile * 4)
	assert_eq(int(pw.sim.call("get_cell", l.x, l.y)), 255, "the lake floor is solid")
	w.request_set_block(floor_tile, 0)
	await wait_physics_frames(1)
	assert_ne(int(pw.sim.call("get_cell", l.x, l.y)), 255, "mined: open")
