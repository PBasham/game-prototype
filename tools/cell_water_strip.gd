extends SceneTree
## Phase 107 prototype: a filmstrip of CellWater (no world needed). A tank drains
## through a gap in its wall past a ledge; a salt pool settles on the right.
##   godot --headless --path . --script res://tools/cell_water_strip.gd -- --out=/tmp/strip.png --look=128
func _init() -> void:
	var out := "/tmp/cell_water_strip.png"
	var look := 128
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--look="): look = int(a.substr(7))
	var W := 240
	var H := 160
	var sim: RefCounted = ClassDB.instantiate(&"CellWater")
	sim.call("setup", Vector2i(W, H))
	sim.call("configure", 2, 5, look)
	sim.call("fill_rect", 0, 150, W, 10, 255)
	sim.call("fill_rect", 0, 0, 4, H, 255)
	sim.call("fill_rect", 236, 0, 4, H, 255)
	sim.call("fill_rect", 60, 10, 4, 70, 255)    # tank wall with a gap at 70..78
	sim.call("fill_rect", 4, 78, 60, 4, 255)     # tank floor
	sim.call("fill_rect", 60, 66, 4, 12, 0)
	sim.call("fill_rect", 4, 20, 56, 58, 1)
	sim.call("fill_rect", 90, 110, 60, 4, 255)   # ledge
	sim.call("fill_rect", 180, 120, 4, 30, 255)  # pit wall
	sim.call("fill_rect", 190, 100, 40, 30, 2)   # salt pool to the right
	var frames := [0, 30, 80, 160, 400, 1200]
	var strip := Image.create_empty(W * 2, (H * 2 + 4) * frames.size(), false, Image.FORMAT_RGB8)
	strip.fill(Color(0.1, 0.1, 0.12))
	var step := 0
	for fi in frames.size():
		while step < frames[fi]:
			sim.call("step")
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
	print("Saved ", out)
	quit()
