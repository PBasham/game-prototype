extends GutTest
## Phase 96b: shots live for a time like Terraria (not a short range), Arrow Shot's
## Homing rank, the Abyssal Water Bolt pierces and glows, summons reach farther, and
## Dancing Daggers cast from a quick key.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World


func before_each() -> void:
	Game.world_info = WorldInfo.test_course()
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)
	w.spawner.peaceful = true


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func _spell(id: StringName) -> SpellData:
	return ItemData.find(ItemData.spell_key(id)) as SpellData


func _open_spot() -> Vector2:
	# High in the open sky above the player.
	return w.player.global_position + Vector2(0, -40 * World.TILE)


func test_shots_fly_past_the_old_range() -> void:
	var spark := _spell(&"spark")
	assert_almost_eq(spark.projectile_lifetime, 10.0, 0.001, "Terraria bullet's 10 s")
	var b := w.request_spawn_projectile(spark, _open_spot(), Vector2.UP, 1.0, w.player)
	var start := b.global_position
	await wait_seconds(0.8)
	if is_instance_valid(b) and b._dying <= 0.0:
		assert_gt(start.distance_to(b.global_position), 25.0 * World.TILE, "past Spark's old 20 tiles")
	else:
		fail_test("the bolt died early")


func test_shots_fizzle_when_their_time_runs_out() -> void:
	var spark := _spell(&"spark").duplicate() as SpellData
	spark.projectile_lifetime = 0.1
	var b := w.request_spawn_projectile(spark, _open_spot(), Vector2.UP, 1.0, w.player)
	await wait_seconds(0.4)
	assert_false(is_instance_valid(b), "gone after its lifetime")


func test_homing_rank_and_turning() -> void:
	var arrow := _spell(&"arrow_shot")
	assert_eq(arrow.projectile_homing_turn, 0.0, "flies straight without the rank")
	var ids: Array[StringName] = []
	for n in EmpowerNode.for_spell(arrow):
		ids.append(n.id)
	assert_has(ids, &"homing")
	var homing := arrow.duplicate() as SpellData
	(Registry.get_def(&"empower", &"homing") as EmpowerNode).apply(homing, 1)
	assert_almost_eq(homing.projectile_homing_tiles, 6.0, 0.001)
	assert_gt(homing.projectile_homing_turn, 0.0)
	# An enemy off to the side of its path: the arrow turns toward it.
	var from := _open_spot()
	var slime := Registry.get_def(&"enemies", &"green_slime") as EnemyData
	var e := w.request_spawn_enemy(slime, from + Vector2(4 * World.TILE, -3 * World.TILE))
	e.set_physics_process(false)
	var b := w.request_spawn_projectile(homing, from, Vector2.RIGHT, 1.0, w.player)
	b.set_physics_process(false)
	b._home_in(0.1)
	assert_lt(b.direction.y, 0.0, "turned up toward the slime")


func test_abyssal_bolt_pierces_and_lights() -> void:
	var bolt := _spell(&"abyssal_water_bolt")
	assert_eq(bolt.projectile_pierce, -1, "through every enemy")
	assert_gt(bolt.projectile_light_radius, 0.0)
	var b := w.request_spawn_projectile(bolt, _open_spot(), Vector2.RIGHT, 1.0, w.player)
	assert_true(b.is_in_group(&"light_sources"))
	var found := false
	for entry: Array in w.dynamic_lights():
		if (entry[0] as Vector2).distance_to(b.global_position / World.TILE) < 0.01:
			found = true
	assert_true(found, "its glow is a moving light")
	# Two slimes in a row: both hit.
	var slime := Registry.get_def(&"enemies", &"green_slime") as EnemyData
	var from := _open_spot()
	var e1 := w.request_spawn_enemy(slime, from + Vector2(5 * World.TILE, 0))
	var e2 := w.request_spawn_enemy(slime, from + Vector2(10 * World.TILE, 0))
	e1.set_physics_process(false)
	e2.set_physics_process(false)
	var h1 := e1.health
	var h2 := e2.health
	var r1 := e1.hit_rect().get_center()
	var b2 := w.request_spawn_projectile(bolt, Vector2(from.x, r1.y), Vector2.RIGHT, 1.0, w.player)
	await wait_seconds(0.6)
	assert_true(not is_instance_valid(e1) or e1.health < h1, "first slime hit")
	assert_true(not is_instance_valid(e2) or e2.health < h2, "second slime hit too")
	if is_instance_valid(b2):
		b2.queue_free()


func test_summons_reach_farther() -> void:
	assert_gte(_spell(&"familiar").summon_tiles, 40.0)
	assert_gte(_spell(&"call_spirit").summon_tiles, 40.0)


func test_dancing_daggers_from_a_quick_key_stay() -> void:
	var p := w.player
	p.character.learn_spell(&"dancing_daggers")
	p.selected = p.character.inventory.ids.find(&"copper_dagger")
	p.refresh_held()
	p.mana = 100.0
	var dance := _spell(&"dancing_daggers")
	var tier := dance.tier
	dance.tier = 1  # the starting book's tier
	assert_true(p.quick_cast(&"dancing_daggers"))
	await wait_seconds(1.0)
	dance.tier = tier
	assert_not_null(p.arms, "the dagger is still dancing")
	assert_eq(p.arms_slot, p.selected, "from the slot you're on")
