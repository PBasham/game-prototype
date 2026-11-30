extends SceneTree
## Phase 107c: can pixel water (CellWater) carry a whole ocean? Builds an ocean-sized grid
## (no world, no tile water), then times it still and disturbed. Run on your own PC:
##   godot --headless --path . --script res://tools/cell_water_bench.gd
## Options: --tiles=800x220 (ocean size), --pmax=200000 (biggest body pressure looks at),
## --steps=600 (steps timed per test), --rate=24 (pressure cells a pass; 0 = none).

var sim: RefCounted
var W := 0
var H := 0
var sea_y := 0  # first water row (cells)
var steps := 600


func _init() -> void:
	var tiles := Vector2i(800, 220)
	var pmax := 200000
	var rate := 24
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tiles="):
			var p := a.substr(8).split("x")
			tiles = Vector2i(int(p[0]), int(p[1]))
		if a.begins_with("--pmax="): pmax = int(a.substr(7))
		if a.begins_with("--steps="): steps = int(a.substr(8))
		if a.begins_with("--rate="): rate = int(a.substr(7))
	W = tiles.x * 4
	H = tiles.y * 4
	sea_y = 120
	var t0 := Time.get_ticks_usec()
	sim = ClassDB.instantiate(&"CellWater")
	sim.call("setup", Vector2i(W, H))
	sim.call("configure", 2, 5, 128)
	sim.call("configure_pressure", rate, 2, false, pmax)
	_build()
	var setup_ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("Ocean %d x %d tiles = %d pixels (%.1f M), %d water. Setup %.0f ms. Memory about %.0f MB." % [
		tiles.x, tiles.y, W * H, W * H / 1e6, int(sim.call("water_count")), setup_ms, W * H * 7 / 1e6])
	_time("first step (everything marked)", 1)
	_time("settling", steps)
	_time("still", 120)
	# A: a channel dug from the beach toward the sea, opened into it.
	var shore := int(W * 0.12)
	sim.call("fill_rect", shore - 300, sea_y + 10, 500, 16, 0)
	_time("A: channel dug from the beach into the sea (500 x 16 px), flooding", steps)
	# B: a cave under the sea floor, breached.
	var cx := int(W * 0.5)
	var floor_y := _floor_at(cx)
	sim.call("fill_rect", cx - 60, floor_y + 20, 120, 80, 0)
	sim.call("fill_rect", cx - 4, floor_y, 8, 20, 0)
	_time("B: cave under the sea floor (120 x 80 px) breached", steps)
	# C: bomb crater in the sea floor.
	var bx := int(W * 0.7)
	var by := _floor_at(bx)
	for dy in range(-24, 25):
		for dx in range(-24, 25):
			if dx * dx + dy * dy <= 24 * 24 and int(sim.call("get_cell", bx + dx, by + dy)) == 255:
				sim.call("set_cell", bx + dx, by + dy, 0)
	_time("C: bomb crater in the sea floor (24 px radius)", steps)
	# D: all three at once, fresh.
	sim.call("fill_rect", shore - 300, sea_y + 40, 500, 16, 0)
	var cx2 := int(W * 0.3)
	var f2 := _floor_at(cx2)
	sim.call("fill_rect", cx2 - 60, f2 + 20, 120, 80, 0)
	sim.call("fill_rect", cx2 - 4, f2, 8, 20, 0)
	_time("D: another channel and cave at once", steps)
	# Picture: the copy the drawing needs each frame.
	var t1 := Time.get_ticks_usec()
	var b: PackedByteArray = sim.call("bytes")
	var copy_ms := (Time.get_ticks_usec() - t1) / 1000.0
	var img := Image.create_empty(W, H, false, Image.FORMAT_R8)
	t1 = Time.get_ticks_usec()
	img.set_data(W, H, false, Image.FORMAT_R8, b)
	print("Picture of the whole ocean: copy %.2f ms + image %.2f ms (the game would only draw what's on screen)." % [
		copy_ms, (Time.get_ticks_usec() - t1) / 1000.0])
	quit()


## Sea floor: sloping up to a beach on the left, bumpy, deep in the middle.
func _build() -> void:
	sim.call("fill_rect", 0, 0, W, H, 0)
	for x in W:
		var f := _floor_at(x)
		sim.call("fill_rect", x, f, 1, H - f, 255)
		if f > sea_y:
			sim.call("fill_rect", x, sea_y, 1, f - sea_y, 2)


func _floor_at(x: int) -> int:
	var shore := W * 0.12
	var depth: float
	if x < shore:
		depth = -40.0 + 30.0 * (x / shore)
	else:
		depth = minf((x - shore) * 0.5, H - sea_y - 40.0)
	depth += sin(x * 0.02) * 12.0
	return clampi(int(sea_y + depth), 8, H - 8)


func _time(label: String, n: int) -> void:
	var total := 0
	var worst := 0
	var moved_max := 0
	var press := 0
	for i in n:
		var t0 := Time.get_ticks_usec()
		var m: int = sim.call("step")
		var dt := Time.get_ticks_usec() - t0
		total += dt
		worst = maxi(worst, dt)
		moved_max = maxi(moved_max, m)
		press += int(sim.call("pressure_moved"))
	print("  %s: avg %.2f ms, worst %.2f ms a step (%d steps); most moved %d, by pressure %d, %d dirty chunks after" % [
		label, total / 1000.0 / n, worst / 1000.0, n, moved_max, press, int(sim.call("dirty_chunks"))])
