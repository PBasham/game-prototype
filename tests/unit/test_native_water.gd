extends GutTest
## Phase 112: water by Starbound's rules (C++ WaterStep only): it falls and levels smoothly,
## pressure from the water above pushes it through a body, squeezed water climbs slowly up
## the far side of a U-tube to the same level, heavier salt sorts under fresh without
## blending, nothing is made or lost, and still water goes to sleep.

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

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
	v.water.clear()
	v._wactive.clear()
	v.reset_pass()


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func _native() -> bool:
	if v._water_native == null or not v.native_on():
		pass_test("no C++ step")
		return false
	return true


## A stone tank `wide` wide, 14 tall (inside x 0..wide-1, y -1..-14), water `depth` deep.
func _tank(depth: int, wide := 10) -> void:
	for x in range(-1, wide + 1):
		w.request_set_block(floor_tile + Vector2i(x, 0), stone)
	for y in range(1, 15):
		w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
		w.request_set_block(floor_tile + Vector2i(wide, -y), stone)
	for y in range(1, depth + 1):
		for x in wide:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")


func _units(x0: int, x1: int, y0: int, y1: int) -> int:
	var n := 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			n += v.water_units(floor_tile + Vector2i(x, -y))
	return n


## Height of the water in column x (tiles, fractions), counted from the floor.
func _height(x: int, y0 := 1, y1 := 40) -> float:
	var n := 0
	for y in range(y0, y1 + 1):
		n += v.water_units(floor_tile + Vector2i(x, -y))
	return n / float(VoxelLayer.FULL)


func _steps(n: int) -> void:
	for i in n:
		v.step()


func test_both_steps_exist() -> void:
	assert_true(ClassDB.class_exists(&"VoxelStep"), "the sand step loaded")
	assert_true(ClassDB.class_exists(&"WaterStep"), "the water step loaded")
	assert_true(v.native_on())


## Two full columns poured into an empty tank level out flat; nothing lost; then it sleeps.
func test_water_levels_flat_and_sleeps() -> void:
	if not _native():
		return
	_tank(0)
	for y in range(1, 9):
		for x in 2:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")
	var before := _units(0, 9, 1, 14)
	_steps(600)
	assert_eq(_units(0, 9, 1, 14), before, "no water lost")
	var lo := 1e9
	var hi := 0.0
	for x in 10:
		lo = minf(lo, _height(x))
		hi = maxf(hi, _height(x))
	assert_lt(hi - lo, 0.1, "flat to a tenth of a tile: %.2f..%.2f" % [lo, hi])
	assert_eq(v._wactive.size(), 0, "still water sleeps")


## Water on a ledge pours off the edge and lands below.
func test_water_falls_off_a_ledge() -> void:
	if not _native():
		return
	_tank(0)
	for x in range(0, 6):
		w.request_set_block(floor_tile + Vector2i(x, -6), stone)
	v.request_fill(floor_tile + Vector2i(0, -7), &"water")
	v.request_fill(floor_tile + Vector2i(1, -7), &"water")
	_steps(300)
	assert_lte(_units(0, 9, 7, 14), 4 * VoxelLayer.UNIT, "at most a small puddle left on the ledge")
	assert_eq(_units(0, 9, 1, 14), 2 * VoxelLayer.FULL, "nothing lost")


## A body of water whose floor opens falls as one (no empty rows, stripes).
func test_a_body_of_water_falls_as_one() -> void:
	if not _native():
		return
	for x in range(-1, 6):
		w.request_set_block(floor_tile + Vector2i(x, -30), stone)  # a shelf high up
	for y in range(31, 37):
		w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
		w.request_set_block(floor_tile + Vector2i(5, -y), stone)
		for x in 5:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")
	_steps(40)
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
	assert_eq(rows[rows.size() - 1] - rows[0] + 1, rows.size(), "no empty rows in the falling body")


## Starbound's pressure: a U-tube's empty side fills up slowly to the same level.
func test_a_u_tube_climbs_slowly_to_the_same_level() -> void:
	if not _native():
		return
	# Two shafts 3 wide (x 0..2 and x 6..8), 20 tall, joined by a pipe along the bottom.
	for y in range(0, 22):
		for x in range(-1, 10):
			var inside := (x >= 0 and x <= 2) or (x >= 6 and x <= 8) or (y >= 1 and y <= 2 and x >= 0 and x <= 8)
			if y == 0 or y == 21 or not inside:
				w.request_set_block(floor_tile + Vector2i(x, -y), stone)
			else:
				w.request_set_block(floor_tile + Vector2i(x, -y), WorldData.AIR)
	for y in range(3, 20):
		for x in 3:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")  # the left shaft
	for y in range(1, 3):
		for x in 9:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")  # the pipe
	var before := _units(0, 8, 1, 20)
	_steps(60)
	var right_early := _height(7, 3, 20)
	_steps(3000)
	var left := _height(1, 3, 20)
	var right := _height(7, 3, 20)
	gut.p("U-tube: right side %.2f tiles after 60 steps; at the end left %.2f, right %.2f" % [right_early, left, right])
	assert_lt(right_early, 6.0, "it climbs slowly, not at once")
	assert_gt(right, 3.0, "water climbed the right side")
	assert_lt(absf(left - right), 1.0, "both sides end near the same level")
	assert_eq(_units(0, 8, 1, 20), before, "no water made or lost")


## Heavier salt water sorts under fresh, and the layers don't blend.
func test_salt_sinks_under_fresh_without_blending() -> void:
	if not _native():
		return
	_tank(0, 4)
	for y in range(1, 4):
		for x in 4:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")
	for y in range(4, 7):
		for x in 4:
			v.request_fill(floor_tile + Vector2i(x, -y), &"salt_water")
	_steps(800)
	var mixed := 0
	for y in range(1, 7):
		for x in 4:
			var p: int = v.water.get(floor_tile + Vector2i(x, -y), 0)
			var f := VoxelLayer._fresh(p)
			var s := VoxelLayer._salt(p)
			if y <= 3:
				assert_gt(s, f, "salt at the bottom (row %d)" % y)
			else:
				assert_gt(f, s, "fresh on top (row %d)" % y)
			if f > VoxelLayer.UNIT and s > VoxelLayer.UNIT:
				mixed += 1
	assert_lte(mixed, 4, "at most the boundary row holds both")


## Saves from before Phase 97 kept water as cells: they load as amounts.
func test_old_saves_convert_cells_to_amounts() -> void:
	var cells := PackedByteArray()
	cells.resize(VoxelLayer.CELLS)
	for i in 8:
		cells[VoxelLayer.CELLS - 1 - i] = 1  # water is code 1 in the materials list below
	var d := {"materials": ["water"], "tiles": {"%d,%d" % [floor_tile.x, floor_tile.y - 3]: cells}}
	v.from_dict(d)
	assert_eq(v.water_units(floor_tile + Vector2i(0, -3)), 8 * VoxelLayer.UNIT, "8 cells became 8 units of 16")
	assert_false(v.tiles.has(floor_tile + Vector2i(0, -3)), "no water cells left behind")


## A wide basin: water poured at one end spreads and ends flat.
func test_a_wide_lake_ends_flat() -> void:
	if not _native():
		return
	for x in range(-1, 41):
		w.request_set_block(floor_tile + Vector2i(x, 0), stone)
	for y in range(1, 8):
		w.request_set_block(floor_tile + Vector2i(-1, -y), stone)
		w.request_set_block(floor_tile + Vector2i(40, -y), stone)
	for y in range(1, 7):
		for x in 6:
			v.request_fill(floor_tile + Vector2i(x, -y), &"water")
	_steps(1500)
	var lo := 1e9
	var hi := 0.0
	for x in 40:
		lo = minf(lo, _height(x, 1, 7))
		hi = maxf(hi, _height(x, 1, 7))
	assert_lt(hi - lo, 0.15, "flat: %.2f..%.2f" % [lo, hi])
	assert_eq(v._wactive.size(), 0, "and asleep")
