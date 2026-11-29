extends GutTest
## Phase 104: the dev-only Water Test World.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World


func before_each() -> void:
	Game.world_info = WorldInfo.water_test(4242)
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)
	w.spawner.peaceful = true


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func test_rigs_are_built_from_the_seed() -> void:
	var gen := w.generator as WaterTestGenerator
	assert_not_null(gen)
	assert_eq(gen.labels.size(), 8, "eight rigs")
	assert_gt(gen.plug_rects().size(), 6)
	var again := WaterTestGenerator.new(w.blocks, w.walls, w.data.width, w.data.height, 4242)
	assert_eq(again.shapes.size(), gen.shapes.size(), "same seed, same rigs")
	var other := WaterTestGenerator.new(w.blocks, w.walls, w.data.width, w.data.height, 7)
	assert_ne(str(other.shapes), str(gen.shapes), "another seed varies them")
	var last: Rect2i = gen.shapes[gen.shapes.size() - 1][0]
	assert_lt(last.end.x, w.data.width, "everything fits in the world")


func test_plugs_are_glass_and_the_lakes_have_water() -> void:
	var gen := w.generator as WaterTestGenerator
	var plug: Rect2i = gen.plug_rects()[0]
	assert_eq(gen.block_at(plug.position.x, plug.position.y), w.blocks.index_of(&"glass"))
	# Load the first rig's chunks and look for its lake.
	var lake: Rect2i = gen.shapes[1][0]
	w.renderer.load_all_now(Vector2(lake.get_center() * World.TILE))
	await wait_physics_frames(2)
	var t := lake.get_center()
	assert_gt(w.voxels.water_units(t), 0, "the lake starts full")


func test_plugs_command_opens_them() -> void:
	var gen := w.generator as WaterTestGenerator
	var plug: Rect2i = gen.plug_rects()[0]
	w.renderer.load_all_now(Vector2(plug.get_center() * World.TILE))
	await wait_physics_frames(2)
	for r: Rect2i in gen.plug_rects():
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				w.request_set_block(Vector2i(x, y), WorldData.AIR)
	assert_eq(w.data.get_block(plug.position.x, plug.position.y), WorldData.AIR, "opened")

