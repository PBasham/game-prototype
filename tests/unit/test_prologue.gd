extends GutTest
## Phase 114: the prologue is built from its hand-made scene (scenes/prologue/prologue.tscn):
## its blocks, walls, decor, water, furniture and areas land in a real world; everything
## is protected but the breakable areas; checkpoints move the respawn point.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World


func before_each() -> void:
	Game.world_info = WorldInfo.prologue()
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child_autofree(w)
	await wait_physics_frames(3)


func after_each() -> void:
	Game.world_info = null


func test_the_scene_is_read() -> void:
	var m := PrologueMap.load_scene()
	assert_true(m.ok, "the scene has blocks")
	assert_gt(m.objects.size(), 3, "furniture and trees")
	assert_gt(m.areas.size(), 2, "areas")
	assert_false(m.water.is_empty(), "the pond")
	assert_false(m.decor.is_empty(), "beams")


func test_the_world_is_built_from_it() -> void:
	assert_not_null(w.prologue, "the prologue is running")
	var g := w.generator as PrologueGenerator
	for t: Vector2i in g.map.blocks:
		var want := w.blocks.index_of(g.map.blocks[t])
		var at := t + PrologueGenerator.ORIGIN
		assert_eq(w.data.get_block(at.x, at.y), want, "block at scene %s" % t)
		break
	var placed := 0
	for o: Array in g.map.objects:
		if o[0] != &"tree" and w.object_def_at(o[1] + PrologueGenerator.ORIGIN) != null:
			placed += 1
	assert_gt(placed, 0, "the furniture is placed")
	assert_eq(w.clock.speed, 0.0, "time stands still")
	assert_false(w.player.hunger_on, "no hunger in the prologue")


func test_only_breakable_areas_can_be_broken() -> void:
	var p := w.prologue
	assert_gt(p.breakable.size(), 0)
	var inside := p.breakable[0].position
	assert_false(w.locked(inside), "inside a breakable area")
	var outside := (w.generator as PrologueGenerator).spawn_tile()
	assert_true(w.locked(outside), "the ground where you wake is protected")
	var before := w.data.get_block(outside.x, outside.y)
	w.request_damage_block(outside, INF)
	assert_eq(w.data.get_block(outside.x, outside.y), before, "a protected block doesn't break")


func test_checkpoints_move_the_respawn_point() -> void:
	var start := w.respawn_position()
	w.prologue.checkpoint = Vector2(1234, 567)
	assert_eq(w.respawn_position(), Vector2(1234, 567))
	w.prologue.checkpoint = Vector2.INF
	assert_eq(w.respawn_position(), start)


func test_normal_worlds_are_never_locked() -> void:
	Game.world_info = WorldInfo.test_course()
	var other := WORLD_SCENE.instantiate() as World
	add_child_autofree(other)
	await wait_physics_frames(3)
	assert_null(other.prologue)
	assert_false(other.locked(other.generator.spawn_tile()))


func test_the_test_character_has_no_dev_kit() -> void:
	var c := Prologue.test_character()
	assert_true(c.temporary)
	for e: Array in CharacterData.DEV_KIT:
		if not e[0] in [&"copper_dagger"]:
			assert_eq(c.inventory.count_of(e[0]), 0, "no dev kit item %s" % e[0])


func test_sunlight_uses_one_ground_line() -> void:
	var g := w.generator as PrologueGenerator
	var line := g.light_floor_at(0)
	for x in [10, 150, 300]:
		assert_eq(g.light_floor_at(x), line, "the same row in every column")
