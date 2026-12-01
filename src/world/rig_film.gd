class_name RigFilm
extends Node
## Dev (Phases 110, 111): filmstrips of the Water Test World's rigs, so the water's look can
## be checked without playing. Console `rigfilm [rig] [folder]` (rig 0: all): for each rig,
## its plugs open, then snapshots of the tile water and the falling drops over time go into
## <folder>/rig_N.png (1 pixel a world pixel). Scripted:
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
	var v := world.voxels
	world.teleport_player(world.tile_to_world(Vector2i(crop.get_center().x, gen.ground + 30)))
	for i in 40:
		await get_tree().physics_frame
	v._queue_generated()
	v.flush_imports()
	for r: Rect2i in gen.plug_rects():
		if r.position.x >= crop.position.x and r.position.x < crop.end.x:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					world.request_set_block(Vector2i(x, y), WorldData.AIR)
	var tile := World.TILE
	var cw := crop.size.x * tile
	var ch := crop.size.y * tile
	var img := Image.create_empty(cw, (ch + 6) * frames.size(), false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.1, 0.12))
	var done := 0
	var most_drops := 0
	var worst_ms := 0.0
	for fi in frames.size():
		while done < frames[fi]:
			await get_tree().physics_frame
			done += 1
			if v._water_native:
				most_drops = maxi(most_drops, int(v._water_native.call("drops_count")))
			worst_ms = maxf(worst_ms, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		var oy := fi * (ch + 6)
		img.fill_rect(Rect2i(0, oy, cw, ch), Color(0.55, 0.78, 0.95))
		for ty in crop.size.y:
			for tx in crop.size.x:
				var t := world.wrap_tile(crop.position + Vector2i(tx, ty))
				var r := Rect2i(tx * tile, oy + ty * tile, tile, tile)
				if world.is_solid(t):
					img.fill_rect(r, Color(0.35, 0.32, 0.3))
					continue
				var packed: int = v.water.get(t, 0)
				var u := VoxelLayer._fresh(packed) + VoxelLayer._salt(packed)
				if u <= 0:
					continue
				var h := clampi(roundi(u * tile / float(VoxelLayer.FULL)), 1, tile)
				var col := Color(0.2, 0.58, 0.6) if VoxelLayer._salt(packed) * 2 > u else Color(0.22, 0.46, 0.86)
				img.fill_rect(Rect2i(r.position.x, r.end.y - h, tile, h), col)
		if v._water_native:
			var n: int = v._water_native.call("drops_count")
			var buf: PackedFloat32Array = v._water_native.call("drops_buffer", n, 0.0, 0.0, Color(0.1, 0.3, 0.8), Color(0.1, 0.45, 0.5))
			for i in n:
				var dx := int(buf[i * 12 + 3]) - crop.position.x * tile
				var dy := int(buf[i * 12 + 7]) - crop.position.y * tile
				var c := Color(buf[i * 12 + 8], buf[i * 12 + 9], buf[i * 12 + 10])
				if dx >= 0 and dy >= 0 and dx < cw - 1 and dy < ch - 1:
					img.fill_rect(Rect2i(dx, oy + dy, 2, 2), c)
	var path := "%s/rig_%d.png" % [folder, rig]
	img.save_png(path)
	print("[rigfilm] saved %s (%s): most drops in the air %d, worst physics frame %.1f ms" % [path,
		gen.labels[rig - 1][1], most_drops, worst_ms])
