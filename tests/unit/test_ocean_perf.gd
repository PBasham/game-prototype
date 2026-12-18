extends GutTest
## Phase 109: the world map works a little each frame and never makes chunks; the sea
## plants aren't redrawn every frame.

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


func test_the_map_never_makes_chunks() -> void:
	var m := w.world_map
	var far := Vector2i(posmod(w.world_to_tile(w.player.global_position).x + w.data.width / 2, w.data.width), w.data.height - 40)
	var chunk := Vector2i(far.x / ChunkData.SIZE, far.y / ChunkData.SIZE)
	assert_null(w.data.peek_chunk(chunk), "a chunk nobody made")
	var c := m.cell_color(far.x / WorldMap.CELL, far.y / WorldMap.CELL)
	assert_lt(c.a, 0.0, "not colored yet")
	m.reveal_around(far, 10.0)
	assert_null(w.data.peek_chunk(chunk), "still not made by the map")
	assert_false(m.is_explored(far.x / WorldMap.CELL, far.y / WorldMap.CELL))


func test_the_map_spreads_a_look_over_frames() -> void:
	var m := w.world_map
	m.budget_ms = 0.0  # as little as possible a frame
	m._plan(w.world_to_tile(w.player.chest()), 48.0)
	var total := m._todo.size()
	m._work(Time.get_ticks_usec())
	assert_lt(m._next, total, "not all in one go")
	assert_gt(m._next, 0, "but some")


func test_sea_plants_dont_redraw_every_frame() -> void:
	var f := w.sea_flora
	await wait_physics_frames(5)
	var drawn := f._drawn
	assert_ne(drawn.size.x, 0, "drawn once")
	await wait_physics_frames(10)
	assert_eq(f._drawn, drawn, "the same area: no redraw while standing still")
	assert_not_null(f.material, "the sway is the shader's")
