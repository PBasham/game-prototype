extends SceneTree
func _init() -> void:
	for mouth in ["flat", "stairs_up", "stairs_down"]:
		var sim: RefCounted = ClassDB.instantiate(&"CellWater")
		sim.call("setup", Vector2i(256, 96))
		sim.call("configure", 2, 5, 128)
		sim.call("configure_pressure", 24, 2, false, 200000)
		sim.call("fill_rect", 0, 0, 256, 96, 255)
		sim.call("fill_rect", 160, 0, 96, 96, 0)
		sim.call("fill_rect", 160, 4, 96, 92, 3)  # sea, surface row 4
		sim.call("set_sea_level", 4)
		sim.call("fill_rect", 20, 50, 140, 24, 0)  # tunnel rows 50..73 to x 160
		if mouth == "stairs_up":  # ceiling steps up toward the sea
			for k in 8: sim.call("fill_rect", 120 + k * 5, 50 - (k + 1) * 2, 5, (k + 1) * 2, 0)
		if mouth == "stairs_down":  # ceiling steps down toward the sea
			for k in 8: sim.call("fill_rect", 120 + k * 5, 50, 5, (k + 1) * 2, 255)
		var empty0 := -1
		var n := 0
		for i in 3000:
			sim.call("step")
			n = i
			var e := 0
			var b: PackedByteArray = sim.call("get_rect", 20, 30, 140, 44)
			for v in b:
				if v == 0: e += 1
			if i == 0: empty0 = e
			if e == 0: break
		var left := 0
		for v in sim.call("get_rect", 20, 30, 140, 44):
			if v == 0: left += 1
		print(mouth, ": steps ", n, ", empty left ", left, " of ", empty0)
	quit()
