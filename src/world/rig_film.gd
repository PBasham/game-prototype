class_name RigFilm
extends Node
## Phase 110 (dev): filmstrips of the Water Test World's rigs with pixel water, so the
## water's look can be checked without playing. Console `rigfilm [rig] [folder]` (rig 0:
## all): for each rig, pixel water starts fresh around it, its plugs open, and snapshots
## of the cells over time go into <folder>/rig_N.png. Scripted:
##   godot --headless --path . -- --world=water_test --seed=4242 --console=20:"rigfilm 0 /tmp/rigs quit"

## Physics frames after the plugs open at which a snapshot is taken.
@export var frames: Array[int] = [0, 30, 60, 120, 240, 480]

var world: World
var folder := "/tmp/rigs"
var only := 0
var quit_after := false


func run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var gen := world.generator as WaterTestGenerator
	for rig in range(1, gen.labels.size() + 1):
		if only > 0 and rig != only:
			continue
		await _film(gen, rig)
	if quit_after:
		get_tree().quit()
	queue_free()


func _crop(gen: WaterTestGenerator, rig: int) -> Rect2i:
	var xs: Array[int] = []
	for l: Array in gen.labels:
		xs.append((l[0] as Vector2i).x)
	var x0 := (xs[rig - 2] + xs[rig - 1]) / 2 if rig > 1 else xs[0] - 50
	var x1 := (xs[rig - 1] + xs[rig]) / 2 if rig < xs.size() else xs[rig - 1] + 90
	return Rect2i(x0, gen.ground - 16, x1 - x0, 96)


func _film(gen: WaterTestGenerator, rig: int) -> void:
	var crop := _crop(gen, rig)
	var old := world.get_node_or_null(^"CellWaterWorld")
	if old:
		old.queue_free()
		world.voxels.set_pixel_world(null)
	world.teleport_player(world.tile_to_world(Vector2i(crop.get_center().x, gen.ground + 30)))
	for i in 40:
		await get_tree().physics_frame
	world.voxels._queue_generated()
	world.voxels.flush_imports()
	var pw := CellWaterWorld.new()
	pw.name = "CellWaterWorld"
	world.add_child(pw)
	pw.start(world)
	for i in 10:
		await get_tree().physics_frame
	for r: Rect2i in gen.plug_rects():
		if r.position.x >= crop.position.x and r.position.x < crop.end.x:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					world.request_set_block(Vector2i(x, y), WorldData.AIR)
	var cw := crop.size.x * 4
	var ch := crop.size.y * 4
	var img := Image.create_empty(cw, (ch + 6) * frames.size(), false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.1, 0.12))
	var done := 0
	var total_us := 0
	var worst_us := 0
	for fi in frames.size():
		while done < frames[fi]:
			await get_tree().physics_frame
			done += 1
			total_us += pw._last_us
			worst_us = maxi(worst_us, pw._last_us)
		var lc := pw._local_cell(crop.position * 4)
		var b: PackedByteArray = pw.sim.call("get_rect", lc.x, lc.y, cw, ch)
		var oy := fi * (ch + 6)
		for y in ch:
			for x in cw:
				var c := b[y * cw + x]
				var col := Color(0.55, 0.78, 0.95)
				if c == 255:
					col = Color(0.35, 0.32, 0.3)
				elif c == 1:
					col = Color(0.22, 0.46, 0.86)
				elif c == 2 or c == 3:
					col = Color(0.2, 0.58, 0.6)
				if c >= 1 and c <= 3 and y > 0 and b[(y - 1) * cw + x] == 0:
					col = col.lerp(Color.WHITE, 0.4)
				img.set_pixel(x, oy + y, col)
	var path := "%s/rig_%d.png" % [folder, rig]
	img.save_png(path)
	print("[rigfilm] saved %s (%s): step avg %.2f ms, worst %.2f ms" % [path, gen.labels[rig - 1][1],
		total_us / 1000.0 / maxf(done, 1.0), worst_us / 1000.0])
	pw.queue_free()
	world.voxels.set_pixel_world(null)
	await get_tree().physics_frame
