extends GutTest
## Phase 113, the first day: survival tiers (Well Fed, Hungry, Starving), a gentler forest
## day, a pond always near spawn, a new character starting a bit hungry and thirsty, and
## the journal (the character's thoughts, each once).

const WORLD_SCENE := preload("res://scenes/world/world.tscn")


func _make_world(character: CharacterData) -> World:
	Game.world_info = WorldInfo.test_course()
	Game.character = character
	var w := WORLD_SCENE.instantiate() as World
	add_child_autofree(w)
	await wait_physics_frames(3)
	return w


func after_each() -> void:
	Game.world_info = null
	Game.character = null


func test_survival_tiers() -> void:
	var w := await _make_world(null)
	var p := w.player
	p.hunger_on = true
	p.thirst_on = true
	p.hunger = 90.0
	p.thirst = 90.0
	assert_eq(p.nourishment(), 1, "well fed")
	assert_almost_eq(p.nourish_stat(&"mana_regen"), p.well_fed_mana_regen, 0.001)
	p.thirst = 50.0
	assert_eq(p.nourishment(), 0, "fine")
	assert_eq(p.nourish_stat(&"magic_damage"), 0.0)
	p.thirst = 10.0
	assert_eq(p.nourishment(), -1, "thirsty")
	assert_lt(p.stat(&"magic_damage"), 0.0, "weaker spells")
	assert_lt(p.stat(&"mining_speed"), 0.0, "slower mining")
	var names := p.nourish_effects().map(func(e: Array) -> String: return e[1])
	assert_has(names, "Thirsty")
	p.hunger = 0.0
	assert_eq(p.nourishment(), -2, "starving")
	assert_has(p.nourish_effects().map(func(e: Array) -> String: return e[1]), "Starving")
	p.hunger_on = false
	p.thirst_on = false
	assert_eq(p.nourishment(), 0, "off when hunger and thirst don't drain")
	assert_eq(p.nourish_effects().size(), 0)


func test_a_new_character_wakes_up_hungry_and_writes_the_journal() -> void:
	var c := CharacterData.create("Tester")
	assert_false(c.started)
	var w := await _make_world(c)
	assert_true(c.started)
	if w.info.hunger:
		assert_almost_eq(w.player.hunger, w.player.max_hunger * w.player.start_hunger, 1.0)
	if w.info.thirst:
		assert_almost_eq(w.player.thirst, w.player.max_thirst * w.player.start_thirst, 1.0)
	await wait_seconds(2.5)
	assert_true(c.journal_seen.has(&"woke"), "the first thought")
	var n := c.journal.size()
	assert_gt(n, 0)
	assert_eq(w.journal.fire(&"woke"), 0, "each line only once")
	assert_eq(c.journal.size(), n)
	var back := _round_trip(c.to_dict())
	assert_eq(back.journal.size(), n, "the journal is saved")
	assert_true(back.started and back.journal_seen.has(&"woke"))


## Writes a character's save dictionary to a temp file and loads it back.
func _round_trip(d: Dictionary) -> CharacterData:
	var path := "user://test_first_day.char"
	var f := FileAccess.open(path, FileAccess.WRITE)
	SaveHeader.write(f, SaveHeader.KIND_CHARACTER)
	f.store_var(d)
	f.close()
	var back := CharacterData.load_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return back


func test_old_saves_count_as_started() -> void:
	var d := CharacterData.create("Old").to_dict()
	d.erase("started")
	assert_true(_round_trip(d).started)


func test_journal_entries_are_valid() -> void:
	var all := Registry.get_all(&"journal")
	assert_gt(all.size(), 5)
	for e: GameData in all:
		assert_eq(e.validate().size(), 0, "%s: %s" % [e.id, e.validate()])


func test_forest_days_are_gentler() -> void:
	var t := load("res://data/spawns/forest_surface.tres") as SpawnTable
	assert_gt(t.seconds(false), t.seconds(true) * 2.0, "fewer by day than by night")
	assert_lt(t.cap(false), t.cap(true))


func test_a_pond_is_always_near_spawn() -> void:
	for sd: int in [1, 42, 777, 2001917836, 31337]:
		var g := ForestGenerator.new(TileTypes.new(&"tiles"), TileTypes.new(&"walls"), 6400, 2048, sd,
			ForestGenerator.default_settings())
		var best := 100000
		for p in g.ponds():
			best = mini(best, absi(g.wrap_delta(roundi(p.x), g.settings.spawn_x)))
		assert_lte(best, g.settings.spawn_pond_far, "seed %d: a pond %d tiles from spawn" % [sd, best])
		assert_gt(best, 4, "seed %d: not on the spawn spot" % sd)
