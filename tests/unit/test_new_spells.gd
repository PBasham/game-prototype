extends GutTest
## Phase 96: Abyssal Water Bolt and its tome, Arrow Shot, Air Bubble, Animate Weapon and
## Dancing Daggers.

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


func _node_ids(spell: SpellData) -> Array[StringName]:
	var out: Array[StringName] = []
	for n in EmpowerNode.for_spell(spell):
		out.append(n.id)
	return out


func test_the_abyssal_bolt_is_tome_only() -> void:
	var bolt := _spell(&"abyssal_water_bolt")
	assert_not_null(bolt)
	assert_eq(bolt.cast, SpellData.Cast.PROJECTILE)
	assert_true(bolt.tome_only)
	assert_false(bolt.learnable_at_table)
	assert_eq(bolt.projectile_style, 2, "glowing liquid")
	assert_null(ItemData.find(&"scroll_abyssal_water_bolt"), "no scroll")
	assert_null(ItemData.find(&"page_abyssal_water_bolt"), "no page")
	var tome := ItemData.find(&"tome_abyssal_water_bolt")
	assert_not_null(tome)
	assert_eq(tome.kind, ItemData.Kind.TOME)
	assert_eq(tome.tome_spell, &"abyssal_water_bolt")
	# Held, the tome casts it without knowing it.
	var p := w.player
	p.character.inventory.add(&"tome_abyssal_water_bolt", 1)
	p.held_item = tome
	assert_eq(p.use_item(), bolt)
	assert_eq(p.character.cast_problem(bolt, true), "", "castable from the tome")


func test_arrow_shot_flies_fast_and_has_its_own_ranks() -> void:
	var arrow := _spell(&"arrow_shot")
	assert_eq(arrow.cast, SpellData.Cast.PROJECTILE)
	assert_eq(arrow.projectile_style, 1, "drawn as an arrow")
	assert_gt(arrow.projectile_speed, _spell(&"spark").projectile_speed, "faster than Spark")
	var ids := _node_ids(arrow)
	for id: StringName in [&"potency", &"efficient", &"swift", &"rapid", &"homing"]:
		assert_has(ids, id)
	var fast := arrow.duplicate() as SpellData
	(Registry.get_def(&"empower", &"swift") as EmpowerNode).apply(fast, 2)
	assert_almost_eq(fast.projectile_speed, arrow.projectile_speed * 1.3, 0.01)
	(Registry.get_def(&"empower", &"rapid") as EmpowerNode).apply(fast, 3)
	assert_almost_eq(fast.cooldown, arrow.cooldown * 0.55, 0.001)


func test_air_bubble_keeps_your_breath_and_frees_swimming() -> void:
	var p := w.player
	var bubble := _spell(&"air_bubble")
	assert_eq(bubble.cast, SpellData.Cast.BUFF)
	assert_eq(bubble.tier, 2)
	p.add_buff(bubble)
	assert_true(p.has_buff(&"air_bubble"))
	assert_true(is_instance_valid(p._bubble_fx), "the sphere shows")
	p.head_under = true
	p._update_breath(30.0)
	assert_eq(p.breath, p.max_breath, "no breath lost in the bubble")
	p.end_buff(&"air_bubble")
	await wait_physics_frames(1)
	assert_false(is_instance_valid(p._bubble_fx), "the sphere goes")
	p.head_under = true
	p._update_breath(5.0)
	assert_lt(p.breath, p.max_breath)


func test_air_bubble_swims_up_down_and_holds_still() -> void:
	var p := w.player
	var bubble := _spell(&"air_bubble")
	p.add_buff(bubble)
	p.global_position.y -= 40 * World.TILE  # in open air: nothing to bump into
	p.velocity = Vector2.ZERO
	for i in 30:
		p._swim_in_bubble(0.0, 0.0, 1.0 / 60.0)
	assert_almost_eq(p.velocity.y, 0.0, 0.5, "no sinking")
	for i in 30:
		p._swim_in_bubble(0.0, 1.0, 1.0 / 60.0)
	var down := p.velocity.y
	assert_gt(down, 0.0, "S dives")
	var normal := p.swim_down_speed * World.TILE
	assert_gt(down, normal * 0.9, "about as fast as a normal dive, or more")
	for i in 30:
		p._swim_in_bubble(1.0, 0.0, 1.0 / 60.0)
	assert_almost_eq(absf(p.velocity.x), p._current_speed() * p.swim_speed_mult * bubble.bubble_swim_mult * World.TILE,
		1.0, "faster sideways than swimming")


func test_animate_weapon_fights_on_its_own() -> void:
	var p := w.player
	var inv := p.character.inventory
	var slot := inv.ids.find(&"copper_dagger")
	assert_gte(slot, 0, "everyone starts with a dagger")
	p.selected = slot
	p.refresh_held()
	var spell := _spell(&"animate_weapon")
	assert_true(w.item_user.animate_arms(spell))
	assert_not_null(p.arms)
	assert_eq(p.arms_slot, slot)
	assert_null(p.held, "it's not in your hand")
	var slime := Registry.get_def(&"enemies", &"green_slime") as EnemyData
	var e := w.request_spawn_enemy(slime, p.global_position + Vector2(5 * World.TILE, -8))
	var hp := e.health
	await wait_seconds(1.5)
	assert_lt(e.health, hp, "it struck the slime")
	# Moving the dagger out of its slot ends it.
	inv.clear(slot)
	await wait_physics_frames(2)
	assert_null(p.arms, "ended when the weapon left its slot")
	assert_eq(p.arms_slot, -1)


func test_animate_weapon_needs_a_weapon() -> void:
	var p := w.player
	p.selected = p.character.inventory.size - 1  # an empty slot
	assert_false(w.item_user.animate_arms(_spell(&"animate_weapon")))
	assert_null(p.arms)


func test_dancing_daggers_throw_and_end_on_switching() -> void:
	var p := w.player
	var inv := p.character.inventory
	var slot := inv.ids.find(&"copper_dagger")
	p.selected = slot
	p.refresh_held()
	var dance := _spell(&"dancing_daggers")
	assert_true(w.item_user.animate_arms(dance))
	var arms := p.arms
	assert_eq(arms.blades.size(), 1, "no afterimages yet")
	assert_true(arms.throw(p.chest() + Vector2(10 * World.TILE, 0)))
	assert_eq(arms.blades[0].state, AnimatedArms.State.OUT)
	assert_false(arms.throw(p.chest() + Vector2(10 * World.TILE, 0)), "nothing ready to throw")
	await wait_seconds(1.5)
	assert_eq(arms.blades[0].state, AnimatedArms.State.IDLE, "it came back")
	p.selected = (slot + 1) % 10
	await wait_physics_frames(2)
	assert_null(p.arms, "switching slots ends it")


func test_dancing_daggers_ranks() -> void:
	var dance := _spell(&"dancing_daggers")
	var ids := _node_ids(dance)
	for id: StringName in [&"dance_damage", &"dance_rate", &"dance_whirl", &"dance_images", &"dance_image_share", &"lasting"]:
		assert_has(ids, id)
	var e := dance.duplicate() as SpellData
	(Registry.get_def(&"empower", &"dance_images") as EmpowerNode).apply(e, 2)
	(Registry.get_def(&"empower", &"dance_image_share") as EmpowerNode).apply(e, 3)
	(Registry.get_def(&"empower", &"dance_whirl") as EmpowerNode).apply(e, 1)
	assert_eq(e.arms_images, 2)
	assert_almost_eq(e.arms_image_share, 0.5, 0.001, "20% up to 50%")
	assert_eq(e.arms_whirl, 1)
	# Two afterimages juggle: three blades, each thrown in turn.
	var p := w.player
	p.selected = p.character.inventory.ids.find(&"copper_dagger")
	p.refresh_held()
	assert_true(w.item_user.animate_arms(e))
	assert_eq(p.arms.blades.size(), 3)
	assert_almost_eq(p.arms.blades[1].share, 0.5, 0.001)
	assert_true(p.arms.throw(p.chest() + Vector2(8 * World.TILE, 0)))
	p.arms._next_throw = 0.0
	assert_true(p.arms.throw(p.chest() + Vector2(8 * World.TILE, 0)), "the next copy goes")
	assert_eq(p.arms.blades[1].state, AnimatedArms.State.OUT)
	# Animate Weapon shares Keen Edge and Tempo, not the dagger-only ranks.
	var animate := _node_ids(_spell(&"animate_weapon"))
	assert_has(animate, &"dance_damage")
	assert_does_not_have(animate, &"dance_whirl")
