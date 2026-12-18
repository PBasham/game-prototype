extends GutTest
## Phase 105: wire, actuators, levers and buttons.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World
var spot: Vector2i


func before_each() -> void:
	Game.world_info = WorldInfo.test_course()
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)
	w.spawner.peaceful = true
	var feet := w.world_to_tile(w.player.global_position)
	spot = feet + Vector2i(4, -6)


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func _place_lever(t: Vector2i) -> void:
	w.request_set_object(t, w.objects.index_of(&"lever"))


func test_a_lever_toggles_actuated_blocks() -> void:
	var stone := w.blocks.index_of(&"stone")
	var block := spot + Vector2i(3, 0)
	w.request_set_block(block, stone)
	var wr := w.wiring
	for x in range(0, 4):
		assert_true(wr.request_wire(spot + Vector2i(x, 0), true))
	assert_true(wr.request_actuator(block, true))
	assert_false(wr.request_actuator(spot + Vector2i(1, 0), true), "only on a block")
	_place_lever(spot)
	assert_true(w._interact_object(spot))
	assert_eq(w.data.get_block(block.x, block.y), WorldData.AIR, "switched off: air")
	assert_eq(wr.held_at(block), stone, "the block is kept")
	assert_false(w.is_solid(block), "you pass through it")
	assert_eq(w.object_at(spot).id, &"lever_on", "the lever flipped")
	assert_false(w.request_set_block(block, stone), "nothing can be placed in an inactive tile")
	w._interact_object(spot)
	assert_eq(w.data.get_block(block.x, block.y), stone, "back on")
	assert_eq(wr.held_at(block), 0)


func test_mining_an_inactive_block_drops_it_and_its_actuator() -> void:
	var stone := w.blocks.index_of(&"stone")
	var block := spot + Vector2i(1, 0)
	w.request_set_block(block, stone)
	w.wiring.request_wire(spot, true)
	w.wiring.request_wire(block, true)
	w.wiring.request_actuator(block, true)
	w.wiring.trigger(spot)
	var drops := w.drop_count()
	assert_true(w.request_damage_block(block, 1000.0))
	assert_eq(w.wiring.held_at(block), 0)
	assert_false(w.wiring.actuator_at(block))
	assert_eq(w.drop_count(), drops + 2, "the stone and the actuator")


func test_water_passes_an_inactive_block() -> void:
	var stone := w.blocks.index_of(&"stone")
	var block := spot + Vector2i(0, 1)
	w.request_set_block(block, stone)
	w.request_set_block(block + Vector2i(0, 1), stone)
	w.wiring.request_wire(block, true)
	w.wiring.request_actuator(block, true)
	w.wiring.trigger(block)
	assert_eq(w.voxels.capacity(block), VoxelLayer.FULL, "water can fill it")


func test_the_wrench_lays_wire_from_your_inventory() -> void:
	var p := w.player
	var inv := p.character.inventory
	inv.set_slot(0, &"wrench", 1)
	inv.add(&"wire", 3)
	p.selected = 0
	p.refresh_held()
	await wait_physics_frames(2)
	var iu := w.item_user
	var t := w.world_to_tile(p.chest()) + Vector2i(2, 0)
	assert_true(iu.wire_use(t, false))
	assert_true(w.wiring.wire_at(t))
	assert_eq(inv.count_of(&"wire"), 2, "one wire used")
	assert_false(iu.wire_use(t, false), "already wired")
	assert_true(iu.wire_use(t, true), "right click takes it up")
	assert_eq(inv.count_of(&"wire"), 3, "and gives it back")


func test_wiring_is_saved() -> void:
	var t := spot
	w.wiring.request_wire(t, true)
	var c := w.data.peek_chunk(Vector2i(floori(t.x / 32.0), floori(t.y / 32.0)))
	var d := w._wiring_to_dict([c])
	assert_eq(d.size(), 1)
	var pair: Array = d.values()[0]
	assert_true((pair[0] as PackedByteArray).size() == ChunkData.AREA)


func test_water_test_plugs_have_levers() -> void:
	var gen := WaterTestGenerator.new(w.blocks, w.walls, 1024, 512, 5)
	assert_eq(gen.levers.size(), gen.plug_rects().size(), "a lever for every plug")
	var plug: Rect2i = gen.plug_rects()[0]
	assert_eq(gen.wiring.get(plug.position, 0), Wiring.WIRE | Wiring.ACTUATOR)
	assert_eq(gen.wiring.get(gen.levers[0], 0) & Wiring.WIRE, Wiring.WIRE)


func test_a_wrench_drag_snaps_to_two_legs() -> void:
	var iu := w.item_user
	var path := iu.wire_path(Vector2i(0, 0), Vector2i(5, 2))
	assert_eq(path[0], Vector2i(0, 0))
	assert_eq(path[5], Vector2i(5, 0), "across first (the longer leg)")
	assert_eq(path[path.size() - 1], Vector2i(5, 2), "then down")
	assert_eq(path.size(), 8, "no tile twice")
	var up := iu.wire_path(Vector2i(0, 0), Vector2i(1, -4))
	assert_eq(up[4], Vector2i(0, -4), "up first when that's longer")


func test_letting_go_lays_the_run_from_your_wire() -> void:
	var p := w.player
	var inv := p.character.inventory
	inv.add(&"wire", 4)
	var run := w.item_user.wire_path(spot, spot + Vector2i(9, 0))
	var have := inv.count_of(&"wire")
	assert_eq(w.item_user.apply_wire(run, false), have, "as far as the wire goes")
	assert_eq(inv.count_of(&"wire"), 0)
	assert_eq(w.item_user.apply_wire(run, true), have, "taken up")
	assert_eq(inv.count_of(&"wire"), have, "and given back")
