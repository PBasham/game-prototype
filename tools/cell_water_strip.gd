extends SceneTree
## Phase 107 prototype: a filmstrip of CellWater (no world needed). Three rigs side by
## side: a tank draining through a hole in its wall, a lake over a tunnel, and a U-tube
## (left leg full). Each row of the strip is later in time.
##   godot --headless --path . --script res://tools/cell_water_strip.gd -- --out=/tmp/strip.png
##   options: --look=128 --rate=24 --every=2 --climb (pressure on spots on water) --nopressure
func _init() -> void:
	var out := "/tmp/cell_water_strip.png"
	var look := 128
	var rate := 24
	var every := 2
	var climb := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--look="): look = int(a.substr(7))
		if a.begins_with("--rate="): rate = int(a.substr(7))
		if a.begins_with("--every="): every = int(a.substr(8))
		if a == "--climb": climb = true
		if a == "--nopressure": rate = 0
	var W := 480
	var H := 160
	var sim: RefCounted = ClassDB.instantiate(&"CellWater")
	sim.call("setup", Vector2i(W, H))
	sim.call("configure", 2, 5, look)
	sim.call("configure_pressure", rate, every, climb, 200000)
	sim.call("fill_rect", 0, 150, W, 10, 255)
	sim.call("fill_rect", 0, 0, 4, H, 255)
	sim.call("fill_rect", W - 4, 0, 4, H, 255)
	# A: tank with a 2-tile hole low in its right wall.
	sim.call("fill_rect", 60, 10, 4, 72, 255)
	sim.call("fill_rect", 4, 78, 60, 4, 255)
	sim.call("fill_rect", 60, 66, 4, 8, 0)
	sim.call("fill_rect", 4, 20, 56, 58, 1)
	sim.call("fill_rect", 150, 0, 4, 150, 255)
	# B: lake over a tunnel (hole in the lake floor at its right end).
	sim.call("fill_rect", 154, 70, 166, 80, 255)
	sim.call("fill_rect", 160, 30, 70, 40, 1)       # lake
	sim.call("fill_rect", 154, 30, 6, 40, 255)
	sim.call("fill_rect", 230, 30, 4, 40, 255)
	sim.call("fill_rect", 222, 70, 8, 20, 0)        # shaft down
	sim.call("fill_rect", 222, 90, 94, 16, 0)       # tunnel
	sim.call("fill_rect", 320, 0, 4, 150, 255)
	# C: U-tube, left leg full.
	sim.call("fill_rect", 324, 10, 152, 140, 255)
	sim.call("fill_rect", 340, 20, 12, 110, 0)
	sim.call("fill_rect", 340, 118, 110, 12, 0)
	sim.call("fill_rect", 440, 20, 12, 110, 0)
	sim.call("fill_rect", 340, 20, 12, 98, 1)
	sim.call("fill_rect", 340, 118, 110, 12, 1)
	var frames := [0, 60, 180, 420, 900, 1800]
	var strip := Image.create_empty(W * 2, (H * 2 + 4) * frames.size(), false, Image.FORMAT_RGB8)
	strip.fill(Color(0.1, 0.1, 0.12))
	var step := 0
	var total := 0
	var worst := 0
	for fi in frames.size():
		while step < frames[fi]:
			var t0 := Time.get_ticks_usec()
			sim.call("step")
			var dt := Time.get_ticks_usec() - t0
			total += dt
			worst = maxi(worst, dt)
			step += 1
		var b: PackedByteArray = sim.call("bytes")
		for y in H:
			for x in W:
				var c := b[y * W + x]
				var col := Color(0.55, 0.78, 0.95)
				if c == 255: col = Color(0.35, 0.32, 0.3)
				elif c == 1: col = Color(0.22, 0.46, 0.86)
				elif c == 2: col = Color(0.2, 0.58, 0.6)
				if (c == 1 or c == 2) and y > 0 and b[(y - 1) * W + x] == 0:
					col = col.lerp(Color.WHITE, 0.4)
				strip.fill_rect(Rect2i(x * 2, fi * (H * 2 + 4) + y * 2, 2, 2), col)
	strip.save_png(out)
	print("Saved %s: %d steps, avg %.3f ms, worst %.3f ms, water %d" % [out, step, total / 1000.0 / step, worst / 1000.0, int(sim.call("water_count"))])
	quit()
