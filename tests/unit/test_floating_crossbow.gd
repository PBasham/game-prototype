extends GutTest
## Phase 101: the Wooden Crossbow, Wooden Bolts, rope, and the Floating Crossbow spell
## with its ranks.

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


func _hold_crossbow() -> int:
	var inv := w.player.character.inventory
	inv.add(&"wooden_crossbow", 1)
	var slot := inv.ids.find(&"wooden_crossbow")
	w.player.selected = slot
	w.player.refresh_held()
	return slot


func _bolts_flying() -> Array[SpellProjectile]:
	var out: Array[SpellProjectile] = []
	for n in w.effects.get_children():
		if n is SpellProjectile and not n.is_queued_for_deletion():
			out.append(n)
	return out


func test_items_and_recipes() -> void:
	var xbow := ItemData.find(&"wooden_crossbow")
	assert_not_null(xbow)
	assert_eq(xbow.ammo, &"wooden_bolt")
	assert_eq(xbow.held.type, &"crossbow")
	var bolt := ItemData.find(&"wooden_bolt")
	assert_gt(bolt.ammo_damage, 0.0)
	var r := Registry.get_def(&"recipes", &"wooden_bolt") as RecipeData
	assert_eq(r.output_count, 10, "10 a craft")
	assert_has(r.inputs, &"wood")
	assert_has(r.inputs, &"stone")
	var c := Registry.get_def(&"recipes", &"wooden_crossbow") as RecipeData
	assert_has(c.inputs, &"rope")
	assert_not_null(Registry.get_def(&"recipes", &"rope"), "rope can be crafted")


func test_held_crossbow_shoots_real_bolts() -> void:
	_hold_crossbow()
	var iu := w.item_user
	assert_eq(iu.ammo_for(w.player.held_item), null, "no bolts yet")
	w.player.character.inventory.add(&"wooden_bolt", 5)
	assert_true(iu.fire_ammo(w.player.held_item, w.player.chest(), w.player.chest() + Vector2(100, -40)))
	assert_eq(w.player.character.inventory.count_of(&"wooden_bolt"), 4, "one bolt used")
	var shots := _bolts_flying()
	assert_eq(shots.size(), 1)
	assert_eq(shots[0].spell.projectile_style, 3, "drawn as a bolt")
	assert_almost_eq(shots[0].spell.damage, 9.0, 0.001, "crossbow 5 + bolt 4")
	assert_eq(shots[0].drop_item, &"wooden_bolt")


func test_floating_crossbow_fires_with_ranks() -> void:
	var slot := _hold_crossbow()
	w.player.character.inventory.add(&"wooden_bolt", 20)
	var spell := _spell(&"floating_crossbow").duplicate() as SpellData
	var ids: Array[StringName] = []
	for n in EmpowerNode.for_spell(spell):
		ids.append(n.id)
	for id: StringName in [&"bow_reload", &"bow_speed", &"bow_power", &"bow_pierce", &"bow_multishot", &"bow_homing"]:
		assert_has(ids, id)
	(Registry.get_def(&"empower", &"bow_multishot") as EmpowerNode).apply(spell, 2)
	(Registry.get_def(&"empower", &"bow_pierce") as EmpowerNode).apply(spell, 1)
	(Registry.get_def(&"empower", &"bow_reload") as EmpowerNode).apply(spell, 3)
	(Registry.get_def(&"empower", &"bow_power") as EmpowerNode).apply(spell, 2)
	assert_eq(spell.bow_multishot, 2)
	assert_eq(spell.projectile_pierce, 2)
	assert_almost_eq(spell.bow_reload_mult, 0.55, 0.001)
	# Needs a crossbow.
	assert_true(w.item_user.animate_arms(spell))
	var arms := w.player.arms
	assert_eq(w.player.arms_slot, slot)
	assert_true(arms.shoot(w.player.chest() + Vector2(200, -60)))
	assert_eq(w.player.character.inventory.count_of(&"wooden_bolt"), 19, "a multishot costs one bolt")
	var shots := _bolts_flying()
	assert_eq(shots.size(), 3, "three bolts in a spread")
	assert_eq(shots[0].spell.projectile_pierce, 2)
	assert_almost_eq(shots[0].spell.damage, 9.0 * 1.3, 0.001, "Shot Power")
	assert_false(arms.shoot(w.player.chest() + Vector2(200, -60)), "reloading")
	assert_almost_eq(arms.reload_left(), 0.8 * 0.55, 0.01)
	# Switching slots ends it.
	w.player.selected = (slot + 1) % 10
	await wait_seconds(0.2)
	assert_null(w.player.arms)


func test_floating_crossbow_needs_a_crossbow() -> void:
	w.player.selected = w.player.character.inventory.ids.find(&"copper_dagger")
	w.player.refresh_held()
	assert_false(w.item_user.animate_arms(_spell(&"floating_crossbow")))
