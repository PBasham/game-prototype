extends GutTest
## Phase 97: water as an amount per tile (Terraria style). Both steps (C++ WaterStep and the
## GDScript one) share the rules: water levels flat, floods a tunnel fast, never climbs,
## salt sits under fresh, and every active tile gets its turn on a tiny budget.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

const MOM := 0
var w: World
var v: VoxelLayer
var floor_tile: Vector2i
var stone: int


func before_each() -> void:
	Game.world_info = WorldInfo.test_course()
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)
	v = w.voxels
	v.set_physics_process(false)  # the tests step it by hand
	stone = w.blocks.index_of(&"stone")
	var feet := w.world_to_tile(w.player.global_position)
	floor_tile = Vector2i(feet.x + 12, feet.y - 30)


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


## A stone tank 10 wide, 14 tall; water `depth` tiles deep.
func _tank(depth: int) -> void:
	for x in range(-1, 11):
		w.request_set_block(floor_tile + Vector2i(x, 0), stone)
	for y in range(1, 15):
		w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
		w.request_set_block(floor_tile + Vector2i(10, -y), stone)
	for y in range(1, depth + 1):
		for x in 10:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")


func _units(x0: int, x1: int, y0: int, y1: int) -> int:
	var n := 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			n += v.water_units(floor_tile + Vector2i(x, -y))
	return n


func _steps(n: int) -> void:
	for i in n:
		v.step()


func _backends() -> Array[bool]:
	return [true, false] if v._water_native != null else [false]


func _reset(native: bool) -> void:
	v.use_native = native
	v.pour_pixels = false  # these compare tile rules; Phase 111 drops have their own tests
	v.water.clear()
	v._wactive.clear()
	v.reset_pass()
	v.momentum_tiles = MOM


func test_both_steps_exist() -> void:
	assert_true(ClassDB.class_exists(&"VoxelStep"), "the sand step loaded")
	assert_true(ClassDB.class_exists(&"WaterStep"), "the water step loaded")
	assert_true(v.native_on())


## Two full columns poured into an empty tank level out flat, nothing lost.
func test_water_levels_flat() -> void:
	for native in _backends():
		_reset(native)
		_tank(0)
		for y in range(1, 9):
			for x in 2:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		var before := _units(0, 9, 1, 14)
		_steps(400)
		assert_eq(_units(0, 9, 1, 14), before, "no water lost (native %s)" % native)
		var lo := 1 << 30
		var hi := 0
		for x in 10:
			var h := 0
			for y in range(1, 15):
				h += v.water_units(floor_tile + Vector2i(x, -y))
			lo = mini(lo, h)
			hi = maxi(hi, h)
		assert_lte(hi - lo, 1, "flat to a unit (native %s): %d..%d" % [native, lo, hi])


## The Terraria case: a tunnel dug sideways from under water fills all the way in; a room
## dug up from its end stays dry (water never goes up).
func test_tunnel_fills_and_the_room_above_stays_dry() -> void:
	for native in _backends():
		_reset(native)
		_tank(0)
		for y in range(1, 15):
			for x in range(5, 10):
				w.request_set_block(floor_tile + Vector2i(x, -y), stone)
		for y in range(1, 12):
			for x in 5:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		_steps(10)
		for at: Vector2i in [Vector2i(5, -3), Vector2i(6, -3), Vector2i(7, -3), Vector2i(8, -3),
				Vector2i(8, -4), Vector2i(8, -5), Vector2i(9, -5), Vector2i(8, -6), Vector2i(9, -6)]:
			w.request_set_block(floor_tile + at, WorldData.AIR)
		var before := _units(0, 9, 1, 14)
		_steps(200)
		for x in range(5, 9):
			assert_gte(v.water_units(floor_tile + Vector2i(x, -3)), VoxelLayer.FULL - VoxelLayer.UNIT,
				"the tunnel fills at x %d (native %s)" % [x, native])
		for at: Vector2i in [Vector2i(8, -5), Vector2i(9, -5), Vector2i(8, -6), Vector2i(9, -6)]:
			assert_eq(v.water_units(floor_tile + at), 0, "the room above stays dry (native %s)" % native)
		assert_eq(_units(0, 9, 1, 14), before, "no water made or lost (native %s)" % native)


## A long tunnel from a big body of water floods quickly, as a body, not cell by cell.
func test_a_tunnel_floods_fast() -> void:
	for native in _backends():
		_reset(native)
		# A pool 10 wide and 10 deep, a tunnel 25 long off its bottom right.
		for x in range(-1, 37):
			w.request_set_block(floor_tile + Vector2i(x, 0), stone)
			w.request_set_block(floor_tile + Vector2i(x, -2), stone)
		for y in range(1, 13):
			w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
			w.request_set_block(floor_tile + Vector2i(10, -y), stone)
		for x in range(10, 37):
			w.request_set_block(floor_tile + Vector2i(x, -1), WorldData.AIR)
		w.request_set_block(floor_tile + Vector2i(36, -1), stone)
		for x in 10:
			w.request_set_block(floor_tile + Vector2i(x, -2), WorldData.AIR)
		w.request_set_block(floor_tile + Vector2i(10, -1), stone)
		for y in range(1, 11):
			for x in 10:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		_steps(5)
		w.request_set_block(floor_tile + Vector2i(10, -1), WorldData.AIR)
		_steps(60)
		assert_gte(v.water_units(floor_tile + Vector2i(30, -1)), 96,
			"20 tiles down the tunnel in 60 steps (the old model got 21) (native %s)" % native)


## Salt water poured on fresh doesn't turn it salty: it sinks under it.
func test_salt_sits_under_fresh() -> void:
	for native in _backends():
		_reset(native)
		_tank(0)
		for y in range(1, 4):
			for x in 10:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		var fresh_before := 0
		for y in range(1, 15):
			for x in 10:
				fresh_before += VoxelLayer._fresh(v.water.get(floor_tile + Vector2i(x, -y), 0))
		v.request_fill(floor_tile + Vector2i(4, -6), &"salt_water")
		_steps(300)
		var fresh := 0
		var salt := 0
		for y in range(1, 15):
			for x in 10:
				var u: int = v.water.get(floor_tile + Vector2i(x, -y), 0)
				fresh += VoxelLayer._fresh(u)
				salt += VoxelLayer._salt(u)
		assert_eq(fresh, fresh_before, "the fresh water is all still fresh (native %s)" % native)
		assert_eq(salt, VoxelLayer.FULL, "the salt is all still there (native %s)" % native)
		var bottom := 0
		for x in 10:
			bottom += VoxelLayer._salt(v.water.get(floor_tile + Vector2i(x, -1), 0))
		assert_gt(bottom, VoxelLayer.FULL / 2, "the salt sank to the bottom (native %s)" % native)


func test_every_tile_gets_a_turn_on_a_tiny_budget() -> void:
	for native in _backends():
		_reset(native)
		_tank(12)
		var drop := floor_tile + Vector2i(14, -14)  # high up, outside the tank: last in a pass
		v.request_fill(drop, &"water")
		v.step_budget_ms = 0.0001
		_steps(8)
		v.step_budget_ms = 5.0
		assert_lt(v.water_units(drop), VoxelLayer.FULL, "the top tile moved (native %s)" % native)


## Water on a ledge pours off the edge and lands below; a small puddle may stay behind.
func test_water_falls_off_a_ledge() -> void:
	for native in _backends():
		_reset(native)
		_tank(0)
		for x in range(0, 6):
			w.request_set_block(floor_tile + Vector2i(x, -6), stone)
		v.request_fill(floor_tile + Vector2i(0, -7), &"water")
		v.request_fill(floor_tile + Vector2i(1, -7), &"water")
		_steps(200)
		assert_lte(_units(0, 9, 7, 14), 4 * VoxelLayer.UNIT, "at most a small puddle left on the ledge (native %s)" % native)
		assert_eq(_units(0, 9, 1, 14), 2 * VoxelLayer.FULL, "nothing lost (native %s)" % native)


## Saves from before Phase 97 kept water as cells: they load as amounts.
func test_old_saves_convert_cells_to_amounts() -> void:
	_reset(false)
	var cells := PackedByteArray()
	cells.resize(VoxelLayer.CELLS)
	for i in 8:
		cells[VoxelLayer.CELLS - 1 - i] = 1  # water is code 1 in the materials list below
	var d := {"materials": ["water"], "tiles": {"%d,%d" % [floor_tile.x, floor_tile.y - 3]: cells}}
	v.from_dict(d)
	assert_eq(v.water_units(floor_tile + Vector2i(0, -3)), 8 * VoxelLayer.UNIT, "8 cells became 8 units of 16")
	assert_false(v.tiles.has(floor_tile + Vector2i(0, -3)), "no water cells left behind")


## The C++ step and the GDScript step move water exactly the same way.
func test_both_steps_agree() -> void:
	if v._water_native == null:
		pass_test("no C++ step")
		return
	var results: Array[Dictionary] = []
	v.step_budget_ms = 10000.0  # whole passes every step on both (the GDScript one is slower)
	for native in [true, false]:
		_reset(native)
		_tank(0)
		for y in range(1, 9):
			for x in 2:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		v.request_fill(floor_tile + Vector2i(6, -10), &"salt_water")
		_steps(60)
		results.append(v.water.duplicate())
	v.step_budget_ms = 5.0
	var diff := 0
	for t: Vector2i in results[0]:
		if results[1].get(t, -1) != results[0][t]:
			diff += 1
	assert_eq(diff, 0, "tiles that differ")
	assert_eq(results[0].size(), results[1].size(), "same wet tiles")


## A wide basin: water poured at one end spreads and ends dead flat (small differences
## between neighbors mustn't add up into a slope, Phase 97b).
func test_a_wide_lake_ends_flat() -> void:
	for native in _backends():
		_reset(native)
		for x in range(-1, 81):
			w.request_set_block(floor_tile + Vector2i(x, 0), stone)
		for y in range(1, 6):
			w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
			w.request_set_block(floor_tile + Vector2i(80, -y), stone)
		for y in range(1, 4):
			for x in 10:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		_steps(900)
		var lo := 1 << 30
		var hi := 0
		for x in 80:
			var u := v.water_units(floor_tile + Vector2i(x, -1))
			lo = mini(lo, u)
			hi = maxi(hi, u)
		assert_eq(_units(0, 79, 1, 4), 30 * VoxelLayer.FULL, "nothing lost (native %s)" % native)
		assert_lte(hi - lo, 1, "flat across 80 tiles (native %s): %d..%d" % [native, lo, hi])


## A long tunnel off a lake fills right up to its ceiling (no slope along it).
func test_a_long_tunnel_fills_to_the_ceiling() -> void:
	for native in _backends():
		_reset(native)
		for x in range(-1, 52):
			w.request_set_block(floor_tile + Vector2i(x, 0), stone)
		for y in range(1, 13):
			w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
			w.request_set_block(floor_tile + Vector2i(10, -y), stone)
		for x in range(10, 52):
			w.request_set_block(floor_tile + Vector2i(x, -2), stone)
		w.request_set_block(floor_tile + Vector2i(51, -1), stone)
		for y in range(1, 11):
			for x in 10:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		_steps(5)
		w.request_set_block(floor_tile + Vector2i(10, -1), WorldData.AIR)
		_steps(900)
		for x in range(10, 51):
			assert_gte(v.water_units(floor_tile + Vector2i(x, -1)), VoxelLayer.FULL - 2,
				"the tunnel is full at x %d (native %s)" % [x, native])


## A few units on top of a still pool spread out over it and stop: nothing zips back and
## forth on the surface and no bumps stay on it (Phase 97d).
func test_a_little_water_on_a_pool_settles() -> void:
	for native in _backends():
		_reset(native)
		_tank(3)
		_steps(60)
		v._set_water(floor_tile + Vector2i(4, -4), 20, 0)
		v._wake_water(floor_tile + Vector2i(4, -4))
		_steps(400)
		assert_eq(v._wactive.size(), 0, "everything at rest (native %s)" % native)
		for x in 10:
			assert_lt(v.water_units(floor_tile + Vector2i(x, -4)), 8, "no bump at x %d (native %s)" % [x, native])
		assert_eq(_units(0, 9, 1, 14), 3 * 10 * VoxelLayer.FULL + 20, "nothing lost (native %s)" % native)


## Phase 106: water spilling off a ledge keeps going sideways as it falls (momentum), so
## it lands farther out; both steps agree.
func _ledge_spill(native: bool, mom: int) -> Dictionary:
	_reset(native)
	v.momentum_tiles = mom
	_tank(0)
	for x in range(0, 3):
		w.request_set_block(floor_tile + Vector2i(x, -8), stone)
	for y in range(9, 13):
		for x in 2:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")
	_steps(150)
	return v.water.duplicate()


func _mean_x(water: Dictionary) -> float:
	var sum := 0.0
	var n := 0.0
	for t: Vector2i in water:
		if t.y > floor_tile.y - 8:  # below the ledge
			var u := float(VoxelLayer._fresh(water[t]) + VoxelLayer._salt(water[t]))
			sum += (t.x - floor_tile.x) * u
			n += u
	return sum / maxf(n, 1.0)


func test_momentum_carries_a_spill_outward() -> void:
	var still := _mean_x(_ledge_spill(false, 0))
	var moving := _mean_x(_ledge_spill(false, 3))
	assert_gt(moving, still, "with momentum the water lands farther from the ledge")


func test_both_steps_agree_with_momentum() -> void:
	if v._water_native == null:
		pass_test("no C++ step")
		return
	v.step_budget_ms = 10000.0
	var a := _ledge_spill(true, 3)
	var b := _ledge_spill(false, 3)
	v.step_budget_ms = 5.0
	var diff := 0
	for t: Vector2i in a:
		if b.get(t, -1) != a[t]:
			diff += 1
	assert_eq(diff, 0, "tiles that differ")
	assert_eq(a.size(), b.size(), "same wet tiles")


## Phase 106: a body of water whose floor opens falls as one (no empty rows, stripes).
func test_a_body_of_water_falls_as_one() -> void:
	for native in _backends():
		_reset(native)
		for x in range(-1, 6):
			w.request_set_block(floor_tile + Vector2i(x, -30), stone)  # a shelf high up
		for y in range(31, 37):
			w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
			w.request_set_block(floor_tile + Vector2i(5, -y), stone)
			for x in 5:
				v.request_fill(floor_tile + Vector2i(x, -y), &"water")
		_steps(40)  # settles and sleeps
		for x in range(0, 5):
			w.request_set_block(floor_tile + Vector2i(x, -30), WorldData.AIR)
		_steps(6)
		var rows: Array[int] = []
		for y in range(0, 40):
			var n := 0
			for x in 5:
				n += v.water_units(floor_tile + Vector2i(x, -y))
			if n > 0:
				rows.append(y)
		assert_gt(rows.size(), 0)
		assert_eq(rows[rows.size() - 1] - rows[0] + 1, rows.size(), "no empty rows in the falling body (native %s)" % native)


## Phase 111: water falling into open air leaves as drops, lands back in tiles, and none is lost.
func _drop_total() -> int:
	return int(v._water_native.call("drops_units"))


func _all_units() -> int:
	var n := 0
	for t: Vector2i in v.water:
		n += VoxelLayer._fresh(v.water[t]) + VoxelLayer._salt(v.water[t])
	return n


## A full tile on a shelf next to a drop: it falls as drops, they land on the floor below.
func _ledge_drop() -> void:
	_reset(true)
	v.pour_pixels = true
	v.step_budget_ms = 10000.0
	for x in range(0, 4):
		w.request_set_block(floor_tile + Vector2i(x, -20), stone)  # the shelf
	for x in range(-20, 40):
		w.request_set_block(floor_tile + Vector2i(x, 0), stone)  # the floor
	for y in range(1, 4):
		w.request_set_block(floor_tile + Vector2i(-21, -y), stone)  # its walls
		w.request_set_block(floor_tile + Vector2i(40, -y), stone)
	for y in range(21, 23):
		for x in range(0, 4):
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")


func test_falling_water_becomes_drops_and_lands() -> void:
	if v._water_native == null:
		pass_test("no C++ step")
		return
	_ledge_drop()
	var start := _all_units()
	var most := 0
	for i in 400:
		v.step()
		most = maxi(most, int(v._water_native.call("drops_count")))
		assert_eq(_all_units() + _drop_total(), start, "water in tiles plus drops stays the same")
		if _all_units() + _drop_total() != start:
			break
	if int(v._water_native.call("drops_count")) > 0:
		var buf: PackedFloat32Array = v._water_native.call("drops_buffer", 4, 0.0, 0.0, Color.WHITE, Color.WHITE)
		gut.p("left in the air, at %s,%s (floor at %s)" % [buf[3], buf[7], floor_tile * World.TILE])
	assert_gt(most, 0, "the spill flew as drops")
	assert_eq(int(v._water_native.call("drops_count")), 0, "every drop landed")
	assert_gt(_units(-20, 39, 1, 2), 0, "the water reached the floor")
	v.step_budget_ms = 5.0


func test_saving_lands_the_drops() -> void:
	if v._water_native == null:
		pass_test("no C++ step")
		return
	_ledge_drop()
	var start := _all_units()
	for i in 12:
		v.step()
	assert_gt(int(v._water_native.call("drops_count")), 0, "drops in the air when saving")
	v.to_dict()
	assert_eq(int(v._water_native.call("drops_count")), 0, "saving put them in tiles")
	assert_eq(_all_units(), start, "nothing lost")
	v.step_budget_ms = 5.0


func test_drops_off_falls_as_tiles() -> void:
	if v._water_native == null:
		pass_test("no C++ step")
		return
	_ledge_drop()
	v.pour_pixels = false
	for i in 30:
		v.step()
		assert_eq(int(v._water_native.call("drops_count")), 0)
	v.step_budget_ms = 5.0
