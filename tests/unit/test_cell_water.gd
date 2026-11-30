extends GutTest
## Phase 107 prototype: CellWater (C++) rules and cost.

var sim: RefCounted


func _u_tube(climb: bool) -> void:
	# Two legs joined at the bottom, left one full: pressure with climb levels them.
	sim.call("setup", Vector2i(64, 64))
	sim.call("configure", 2, 5, 128)
	sim.call("configure_pressure", 24, 2, climb, 200000)
	sim.call("fill_rect", 0, 0, 64, 64, 255)
	sim.call("fill_rect", 4, 0, 8, 60, 0)
	sim.call("fill_rect", 4, 52, 56, 8, 0)
	sim.call("fill_rect", 52, 0, 8, 60, 0)
	sim.call("fill_rect", 4, 4, 8, 56, 1)
	sim.call("fill_rect", 4, 52, 56, 8, 1)
	for i in 1500:
		sim.call("step")


func before_each() -> void:
	if not ClassDB.class_exists(&"CellWater"):
		pending("native library missing")
		return
	sim = ClassDB.instantiate(&"CellWater")


func _count(id: int) -> int:
	var n := 0
	for b in sim.call("bytes"):
		if b == id:
			n += 1
	return n


func test_water_is_kept_and_settles_flat() -> void:
	if sim == null:
		return
	sim.call("setup", Vector2i(64, 64))
	sim.call("configure", 2, 5, 128)
	sim.call("fill_rect", 0, 60, 64, 4, 255)
	sim.call("fill_rect", 20, 0, 10, 20, 1)
	for i in 600:
		sim.call("step")
	assert_eq(_count(1), 200, "no water lost or made")
	# 200 cells over a 64-wide floor: rows 58 and 59 hold it, nothing above row 57.
	for x in 64:
		assert_eq(int(sim.call("get_cell", x, 55)), 0)
	assert_eq(int(sim.call("dirty_chunks")), 0, "settled water sleeps")


func test_climb_levels_a_u_tube() -> void:
	if sim == null:
		return
	_u_tube(true)
	# 448 + 384 cells over two 8-wide legs and the 8-row bottom: legs end level, near row 30.
	var left := 0
	var right := 0
	for y in 52:
		if int(sim.call("get_cell", 6, y)) == 1:
			left += 1
		if int(sim.call("get_cell", 56, y)) == 1:
			right += 1
	assert_almost_eq(left, right, 1)
	assert_eq(int(sim.call("water_count")), 448 + 384)


func test_without_climb_water_does_not_rise() -> void:
	if sim == null:
		return
	_u_tube(false)
	var right := 0
	for y in 52:
		if int(sim.call("get_cell", 56, y)) == 1:
			right += 1
	assert_eq(right, 0, "nothing rises up the right leg")


func test_pressure_drains_a_tank_through_a_hole() -> void:
	if sim == null:
		return
	var steps := []
	for rate in [0, 24]:
		sim = ClassDB.instantiate(&"CellWater")
		sim.call("setup", Vector2i(128, 96))
		sim.call("configure", 2, 5, 128)
		sim.call("configure_pressure", rate, 2, false, 200000)
		sim.call("fill_rect", 0, 92, 128, 4, 255)
		sim.call("fill_rect", 0, 60, 40, 4, 255)  # tank floor
		sim.call("fill_rect", 36, 0, 4, 60, 255)  # wall, hole low in it
		sim.call("fill_rect", 36, 52, 4, 8, 0)
		sim.call("fill_rect", 0, 10, 36, 50, 1)
		var n := 0
		while n < 6000:
			sim.call("step")
			n += 1
			var left := 0
			for y in range(10, 52):
				if int(sim.call("get_cell", 18, y)) == 1:
					left += 1
			if left == 0:
				break
		steps.append(n)
	gut.p("tank drained to the hole: %d steps without pressure, %d with" % steps)
	assert_lt(steps[1], steps[0])


func test_tiles_rects_and_shift() -> void:
	if sim == null:
		return
	sim.call("setup", Vector2i(256, 128))
	# One tile of each: solid, 8 cells of salt, a full sea tile, air.
	sim.call("put_tiles", 0, 0, 4, 1, PackedByteArray([255, 8 | 32, 16 | 32 | 64, 0]))
	var cells: PackedByteArray = sim.call("get_rect", 0, 0, 16, 4, 0)
	assert_eq(cells[0], 255, "solid")
	assert_eq(cells[4], 0, "half a tile of water: top rows empty")
	assert_eq(cells[3 * 16 + 4], 2, "bottom rows salt")
	assert_eq(cells[8], 2, "the sea tile is full")
	var sea: PackedByteArray = sim.call("get_rect", 0, 0, 16, 4, 1)
	assert_eq(sea[8], 1, "and marked as sea")
	sim.call("shift", -32, 0)  # the window moves left: contents move right
	assert_eq(int(sim.call("get_cell", 32, 0)), 255, "moved with the shift")
	assert_eq(int(sim.call("get_cell", 0, 0)), 255, "new area is solid")


func test_the_sea_refills() -> void:
	if sim == null:
		return
	sim.call("setup", Vector2i(32, 64))
	var kinds := PackedByteArray()
	for ty in 16:
		for tx in 8:
			kinds.append(255 if ty >= 14 or tx == 0 or tx == 7 else (16 | 32 | 64 if ty < 8 else 0))
	# Sea above, a dry room below it with a wall between.
	for tx in range(1, 7):
		kinds[8 * 8 + tx] = 255
	sim.call("put_tiles", 0, 0, 8, 16, kinds)
	var before: int = sim.call("water_count")
	sim.call("set_cell", 12, 35, 0)  # a hole in the wall
	sim.call("set_cell", 13, 35, 0)
	sim.call("set_cell", 12, 34, 0)
	sim.call("set_cell", 13, 34, 0)
	sim.call("set_cell", 12, 33, 0)
	sim.call("set_cell", 13, 33, 0)
	sim.call("set_cell", 12, 32, 0)
	sim.call("set_cell", 13, 32, 0)
	for i in 400:
		sim.call("step")
	assert_gt(int(sim.call("water_count")), before + 200, "the room filled from the sea")
	assert_eq(int(sim.call("get_cell", 10, 0)), 2, "and the sea is still full to the top")


func test_salt_sinks_under_fresh() -> void:
	if sim == null:
		return
	sim.call("setup", Vector2i(8, 32))
	sim.call("configure", 2, 5, 128)
	sim.call("fill_rect", 0, 28, 8, 4, 255)
	sim.call("fill_rect", 0, 20, 8, 4, 1)
	sim.call("fill_rect", 0, 16, 8, 4, 2)
	for i in 400:
		sim.call("step")
	assert_eq(int(sim.call("get_cell", 3, 27)), 2)
	assert_eq(int(sim.call("get_cell", 3, 20)), 1)


func test_flood_cost() -> void:
	if sim == null:
		return
	# The flood tank rig, in cells: 30 x 60 tiles of water = 120 x 240 cells
	# (28,800 cells) dropped into a 120 x 80 tile box.
	sim.call("setup", Vector2i(480, 320))
	sim.call("configure", 2, 5, 128)
	sim.call("fill_rect", 0, 316, 480, 4, 255)
	sim.call("fill_rect", 0, 0, 4, 320, 255)
	sim.call("fill_rect", 476, 0, 4, 320, 255)
	sim.call("fill_rect", 10, 20, 120, 240, 1)
	var worst := 0
	var total := 0
	var n := 0
	var settled_at := -1
	for i in 3000:
		var t0 := Time.get_ticks_usec()
		var moved: int = sim.call("step")
		var dt := Time.get_ticks_usec() - t0
		worst = maxi(worst, dt)
		total += dt
		n += 1
		if moved == 0 and settled_at < 0:
			settled_at = i
			break
	var t1 := Time.get_ticks_usec()
	var b: PackedByteArray = sim.call("bytes")
	var up := Time.get_ticks_usec() - t1
	gut.p("cell water flood: %d steps, avg %.2f ms, worst %.2f ms, bytes() %.2f ms, settled at %d" % [
		n, total / 1000.0 / n, worst / 1000.0, up / 1000.0, settled_at])
	assert_eq(_count(1), 28800)
	assert_eq(b.size(), 480 * 320)
