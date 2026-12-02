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


## Phase 116: edit mode lifts the protection; prologuesave writes the world back into the
## scene (a copy here, never the real one), keeping areas, trees and unchanged furniture.
func test_edit_mode_and_saving_back_to_the_scene() -> void:
	var p := w.prologue
	var outside := (w.generator as PrologueGenerator).spawn_tile()
	assert_true(w.locked(outside))
	p.set_editing(true)
	assert_false(w.locked(outside), "edit mode: nothing protected")
	var copy := "user://test_prologue_copy.tscn"
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PrologueMap.SCENE), ProjectSettings.globalize_path(copy))
	var before := PrologueMap.load_scene(copy)
	# Build: a stone brick on the spawn ground, a timber wall beside it, a crate removed or added.
	var t := outside + Vector2i(0, -1)
	w.request_place_block(t, w.blocks.index_of(&"stone_bricks"))
	w.request_set_wall(t + Vector2i(1, 0), w.walls.index_of(&"timber_frame_wall"))
	var report := PrologueSaver.save(w, copy)
	assert_false(report.begins_with("Error"), report)
	var after := PrologueMap.load_scene(copy)
	var st := t - PrologueGenerator.ORIGIN
	assert_eq(after.blocks.get(st, &""), &"stone_bricks", "the new block is in the scene")
	assert_eq(after.walls.get(st + Vector2i(1, 0), &""), &"timber_frame_wall", "and the wall")
	assert_eq(after.areas.size(), before.areas.size(), "areas untouched")
	assert_eq(after.spawn, before.spawn, "spawn untouched")
	var trees := func(m: PrologueMap) -> int: return m.objects.filter(func(o: Array) -> bool: return o[0] == &"tree").size()
	assert_eq(trees.call(after), trees.call(before), "trees untouched")
	assert_eq(after.objects.size(), before.objects.size(), "the same furniture (nothing moved)")
	var same := 0
	for k: Vector2i in before.blocks:
		if k != st and after.blocks.get(k, &"") == before.blocks[k]:
			same += 1
	assert_gt(same, before.blocks.size() * 0.98, "the rest of the blocks are as they were")
	p.set_editing(false)
	assert_true(w.locked(outside), "protected again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(copy))


## Phase 117b: beams join along their line and into blocks and other beams.
func test_beams_join_what_they_touch() -> void:
	var p := w.prologue
	p.set_editing(true)
	var base := (w.generator as PrologueGenerator).spawn_tile() + Vector2i(30, -1)
	var beam := w.objects.index_of(&"beam")
	var cross := w.objects.index_of(&"cross_beam")
	for t in [base, base + Vector2i(0, -1), base + Vector2i(0, -2)]:
		w.request_set_object(t, beam)
	w.request_set_object(base + Vector2i(1, -2), cross)
	var layer := w.object_layer
	var top := base + Vector2i(0, -2)
	var ground_below := w.is_solid(base + Vector2i.DOWN)
	assert_eq(layer.join_frame(ObjectDef.Joins.VERTICAL, top, beam), 1 if not w.is_solid(top + Vector2i.UP) else 2, "the top of the column")
	assert_eq(layer.join_frame(ObjectDef.Joins.VERTICAL, base + Vector2i(0, -1), beam), 2, "the middle")
	assert_eq(layer.join_frame(ObjectDef.Joins.VERTICAL, base, beam), 2 if ground_below else 3, "the bottom runs into the ground")
	assert_eq(layer.join_frame(ObjectDef.Joins.HORIZONTAL, base + Vector2i(1, -2), cross), 3 if not w.is_solid(base + Vector2i(2, -2)) else 2, "a crosspiece joins the post on its left")
	p.set_editing(false)


## Phase 117c: two-tile braces join the next piece along their slope.
func test_shallow_braces_join_along_their_line() -> void:
	var p := w.prologue
	p.set_editing(true)
	var a := (w.generator as PrologueGenerator).spawn_tile() + Vector2i(40, -6)
	var id := w.objects.index_of(&"shallow_beam")
	assert_true(w.request_place_object(a, id, false), "a 2x1 brace fits")
	assert_true(w.request_place_object(a + Vector2i(2, -1), id, false), "the next one up the slope")
	var layer := w.object_layer
	assert_eq(layer.join_frame(ObjectDef.Joins.SHALLOW_RIGHT, a + Vector2i(2, -1), id), 3, "the upper one joins the lower")
	assert_eq(layer.join_frame(ObjectDef.Joins.SHALLOW_RIGHT, a, id), 1, "the lower one joins the upper")
	p.set_editing(false)
