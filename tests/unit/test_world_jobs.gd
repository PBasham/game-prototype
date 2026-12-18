extends GutTest
## Background world jobs (generation, chunk builds, lighting) must match the
## main-thread results exactly.

const W := 6400
const H := 2048

var blocks: TileTypes
var walls: TileTypes
var gen: CourseGenerator


func before_all() -> void:
	blocks = TileTypes.new(&"tiles")
	walls = TileTypes.new(&"walls")
	gen = CourseGenerator.new(blocks, walls, W, H, 1337)


func _world() -> WorldData:
	var data := WorldData.new(W, H)
	data.generator = gen.generate_chunk
	return data


func test_background_generation_matches_main_thread() -> void:
	var sync := _world()
	var bg := _world()
	var coords: Array[Vector2i] = [Vector2i(6, 19), Vector2i(-1, 20), Vector2i(150, 30)]
	for c in coords:
		assert_false(bg.request_chunk(c), "not ready before the job runs")
	bg.wait_all()
	for c in coords:
		assert_true(bg.request_chunk(c))
		assert_eq(bg.peek_chunk(c).blocks, sync.get_chunk(c).blocks)
		assert_eq(bg.peek_chunk(c).walls, sync.get_chunk(c).walls)
	assert_eq(bg.pending_generation_count(), 0)


func test_get_chunk_waits_for_a_running_job() -> void:
	var data := _world()
	data.request_chunk(Vector2i(3, 19))
	var chunk := data.get_chunk(Vector2i(3, 19))
	assert_eq(data.pending_generation_count(), 0)
	assert_eq(chunk, data.peek_chunk(Vector2i(3, 19)), "uses the job's chunk, not a second one")


func _job(data: WorldData, c: Vector2i) -> ChunkBuildJob:
	var job := ChunkBuildJob.new()
	job.coord = c
	job.world_width = W
	job.world_height = H
	job.collision = blocks.collision_table()
	job.atlas_row = blocks.atlas_row_table()
	job.block_slot.resize(blocks.size())
	job.wall_slot.resize(walls.size())
	job.kinds = blocks.kinds
	job.generator = gen
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var chunk: ChunkData = data.get_chunk(n) if n.y >= 0 and n.y < data.chunks_y else null
			job.chunks.append(chunk)
			job.revisions.append(chunk.revision if chunk else 0)
			job.blocks.append(chunk.blocks if chunk else PackedInt32Array())
			job.walls.append(chunk.walls if chunk else PackedInt32Array())
	return job


func test_build_job_reads_the_same_tiles_as_world_data() -> void:
	var data := _world()
	# Across the wrap seam, at the top row of the world and on the surface.
	for c: Vector2i in [Vector2i(-1, 19), Vector2i(0, 0), Vector2i(6, 19)]:
		var job := _job(data, c)
		var origin := c * ChunkData.SIZE
		for ly in range(-2, ChunkData.SIZE + 2):
			for lx in range(-2, ChunkData.SIZE + 2):
				var t := origin + Vector2i(lx, ly)
				if job.block(lx, ly) != data.get_block(t.x, t.y) or job.wall(lx, ly) != data.get_wall(t.x, t.y):
					fail_test("tile mismatch at %s in chunk %s" % [t, c])
					return
	pass_test("all tiles match")


func test_build_job_collision_matches_tile_types() -> void:
	var data := _world()
	var c := Vector2i(6, 19)
	var job := _job(data, c)
	job.run()
	var expected := 0
	for ly in ChunkData.SIZE:
		for lx in ChunkData.SIZE:
			var id := data.get_block(c.x * ChunkData.SIZE + lx, c.y * ChunkData.SIZE + ly)
			if id > 0 and blocks.collision(id) != TileDef.Collision.NONE:
				expected += 1
	assert_eq(job.collision_cells.size(), expected * 4)  # x, y, atlas row, shape
	assert_eq(job.tile_bytes.size(), ChunkBuildJob.TEX * ChunkBuildJob.TEX * 4)


func test_build_job_goes_stale_on_edit() -> void:
	var data := _world()
	var job := _job(data, Vector2i(6, 19))
	assert_false(job.is_stale())
	data.set_block(6 * ChunkData.SIZE + 33, 19 * ChunkData.SIZE, WorldData.AIR)  # right neighbor
	assert_true(job.is_stale())


func test_build_job_on_a_worker_matches_inline() -> void:
	var data := _world()
	var a := _job(data, Vector2i(9, 19))
	var b := _job(data, Vector2i(9, 19))
	a.run()
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(b.run))
	assert_eq(a.tile_bytes, b.tile_bytes)
	assert_eq(a.collision_cells, b.collision_cells)
	assert_eq(a.prop_cells, b.prop_cells)
	assert_eq(a.decor, b.decor)


func test_light_sky_is_lit_and_deep_rock_is_ambient() -> void:
	# One column of chunks: open sky on top, solid stone below.
	var stone := blocks.index_of(&"stone")
	var sky := PackedInt32Array()
	sky.resize(ChunkData.AREA)
	var rock := PackedInt32Array()
	rock.resize(ChunkData.AREA)
	rock.fill(stone)
	var no_walls := PackedInt32Array()
	no_walls.resize(ChunkData.AREA)
	var job := LightJob.new()
	job.rect = Rect2i(0, 0, ChunkData.SIZE, ChunkData.SIZE * 2)
	job.blocks = [sky, rock]
	job.walls = [no_walls, no_walls]
	var table := blocks.collision_table()
	job.solid.resize(table.size())
	for i in table.size():
		job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
	job.run()
	var w := ChunkData.SIZE
	var at := func(x: int, y: int) -> int: return job.bytes[(y * w + x) * 4 + 3]  # sky light (A)
	assert_eq(at.call(5, 5), 255, "sky")
	assert_lt(at.call(5, ChunkData.SIZE + 3), 255, "3 tiles into rock is dimmer")
	assert_gt(at.call(5, ChunkData.SIZE + 3), at.call(5, ChunkData.SIZE * 2 - 1), "fades with depth")
	assert_eq(at.call(5, ChunkData.SIZE * 2 - 1), 0, "deep rock is dark (the shader adds ambient)")


func test_dug_out_air_underground_isnt_sky() -> void:
	# Ground starts at row SIZE (the generator's surface). A pocket dug out of the rock,
	# no back wall, deep down: it must stay dark, not shine like open sky.
	var stone := blocks.index_of(&"stone")
	var sky := PackedInt32Array()
	sky.resize(ChunkData.AREA)
	var rock := PackedInt32Array()
	rock.resize(ChunkData.AREA)
	rock.fill(stone)
	for y in range(20, 24):
		for x in range(4, 10):
			rock[y * ChunkData.SIZE + x] = 0
	var no_walls := PackedInt32Array()
	no_walls.resize(ChunkData.AREA)
	var job := LightJob.new()
	job.rect = Rect2i(0, 0, ChunkData.SIZE, ChunkData.SIZE * 2)
	job.blocks = [sky, rock]
	job.walls = [no_walls, no_walls]
	job.sky_floor.resize(ChunkData.SIZE)
	job.sky_floor.fill(ChunkData.SIZE)
	var table := blocks.collision_table()
	job.solid.resize(table.size())
	for i in table.size():
		job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
	job.run()
	var w := ChunkData.SIZE
	var at := func(x: int, y: int) -> int: return job.bytes[(y * w + x) * 4 + 3]
	assert_eq(at.call(5, 5), 255, "sky above the ground")
	assert_lt(at.call(6, ChunkData.SIZE + 21), 30, "a dug pocket 20 tiles down is dark")


func test_daylight_fades_down_an_open_shaft() -> void:
	# Ground at row SIZE; a shaft 4 wide dug straight down from it, 3 chunks deep, with
	# back walls. Phase 115e: walls don't eat light (Terraria), so it fades like air:
	# lit at the top, dimmer 30 down, dark deep down. A walled pocket off to the side,
	# under the rock, is a covered cave and fades much faster.
	var stone := blocks.index_of(&"stone")
	var dirt_wall := TileTypes.new(&"walls").index_of(&"dirt_wall")
	var sky := PackedInt32Array()
	sky.resize(ChunkData.AREA)
	var no_walls := PackedInt32Array()
	no_walls.resize(ChunkData.AREA)
	var rock := PackedInt32Array()
	rock.resize(ChunkData.AREA)
	rock.fill(stone)
	var walled := PackedInt32Array()
	walled.resize(ChunkData.AREA)
	walled.fill(dirt_wall)
	for y in ChunkData.SIZE:
		for x in range(14, 18):
			rock[y * ChunkData.SIZE + x] = WorldData.AIR
	var top := rock.duplicate()
	for y in range(8, 14):
		for x in range(18, 30):
			top[y * ChunkData.SIZE + x] = WorldData.AIR  # a side pocket, covered
	var job := LightJob.new()
	job.rect = Rect2i(0, 0, ChunkData.SIZE, ChunkData.SIZE * 4)
	job.blocks = [sky, top, rock, rock]
	job.walls = [no_walls, walled, walled, walled]
	job.sky_floor.resize(ChunkData.SIZE)
	job.sky_floor.fill(ChunkData.SIZE)
	job.cave_air_decay = 0.86
	var table := blocks.collision_table()
	job.solid.resize(table.size())
	for i in table.size():
		job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
	for native in [false, true]:
		if native and not ClassDB.class_exists(&"LightStep"):
			continue
		job.use_native = native
		job.run()
		var w := ChunkData.SIZE
		var at := func(x: int, y: int) -> int: return job.bytes[(y * w + x) * 4 + 3]
		var shaft_10 := at.call(15, ChunkData.SIZE + 10) as int
		assert_gt(at.call(15, ChunkData.SIZE + 3), 150, "the top of the shaft is lit")
		assert_gt(at.call(15, ChunkData.SIZE + 30), 50, "30 tiles down it's dimmer but lit")
		assert_lt(at.call(15, ChunkData.SIZE + 30), shaft_10, "and darker than 10 down")
		assert_lt(at.call(15, ChunkData.SIZE * 3 + 20), 20, "deep down: dark")
		assert_lt(at.call(28, ChunkData.SIZE + 10), shaft_10 / 3, "the covered side pocket fades fast")


func test_torches_light_a_dark_cave_warm() -> void:
	# A sealed 32x32 room in rock (no sky), with a torch in the middle.
	var stone := blocks.index_of(&"stone")
	var room := PackedInt32Array()
	room.resize(ChunkData.AREA)
	room.fill(stone)
	for y in range(4, 28):
		for x in range(4, 28):
			room[y * ChunkData.SIZE + x] = WorldData.AIR
	var walls := PackedInt32Array()
	walls.resize(ChunkData.AREA)
	walls.fill(1)  # back walls everywhere: no sky light
	var objs := PackedInt32Array()
	objs.resize(ChunkData.AREA)
	var objects := TileTypes.new(&"objects")
	var torch := objects.index_of(&"torch")
	objs[16 * ChunkData.SIZE + 16] = torch
	var job := LightJob.new()
	job.rect = Rect2i(0, 0, ChunkData.SIZE, ChunkData.SIZE)
	job.blocks = [room]
	job.walls = [walls]
	job.objects = [objs]
	var table := blocks.collision_table()
	job.solid.resize(table.size())
	for i in table.size():
		job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
	var def := objects.def(torch) as ObjectDef
	job.emitters.resize(objects.size() * 4)
	job.emitters[torch * 4] = def.light_color.r
	job.emitters[torch * 4 + 1] = def.light_color.g
	job.emitters[torch * 4 + 2] = def.light_color.b
	job.emitters[torch * 4 + 3] = 11.0  # a short reach, so the rock beyond is dark
	job.run()
	var px := func(x: int, y: int) -> Color:
		var i := (y * ChunkData.SIZE + x) * 4
		return Color8(job.bytes[i], job.bytes[i + 1], job.bytes[i + 2])
	var near: Color = px.call(17, 16)
	var far: Color = px.call(5, 5)
	var ambient := 0.0
	assert_gt(near.r, 0.75, "bright next to the torch")
	assert_gt(near.r, near.b + 0.1, "warm (more red than blue)")
	assert_lt(far.r, near.r, "dimmer in the far corner")
	assert_almost_eq(px.call(16, 16 + 14).r, ambient, 0.02, "past its radius through rock: dark")


## Phase 99: the C++ LightStep gives the same map as the GDScript LightJob.
func test_native_light_matches_gdscript() -> void:
	if not ClassDB.class_exists(&"LightStep"):
		pass_test("no C++ step")
		return
	var stone := blocks.index_of(&"stone")
	var dirt_wall := TileTypes.new(&"walls").index_of(&"dirt_wall")
	var sky := PackedInt32Array()
	sky.resize(ChunkData.AREA)
	var rock := PackedInt32Array()
	rock.resize(ChunkData.AREA)
	rock.fill(stone)
	for y in range(4, 28):
		for x in range(4, 20):
			rock[y * ChunkData.SIZE + x] = WorldData.AIR
	for y in ChunkData.SIZE:
		rock[y * ChunkData.SIZE + 24] = WorldData.AIR  # a shaft
	var no_walls := PackedInt32Array()
	no_walls.resize(ChunkData.AREA)
	var walled := PackedInt32Array()
	walled.resize(ChunkData.AREA)
	walled.fill(dirt_wall)
	var objs := PackedInt32Array()
	objs.resize(ChunkData.AREA)
	var objects := TileTypes.new(&"objects")
	var torch := objects.index_of(&"torch")
	objs[16 * ChunkData.SIZE + 10] = torch
	var empty := PackedInt32Array()
	empty.resize(ChunkData.AREA)
	var make := func(native: bool) -> LightJob:
		var job := LightJob.new()
		job.use_native = native
		job.rect = Rect2i(0, 0, ChunkData.SIZE * 2, ChunkData.SIZE * 2)
		job.blocks = [sky, sky, rock, rock]
		job.walls = [no_walls, no_walls, walled, no_walls]
		job.objects = [empty, empty, objs, empty]
		job.sky_floor.resize(ChunkData.SIZE * 2)
		job.sky_floor.fill(ChunkData.SIZE)
		job.sky_scale.resize(ChunkData.SIZE * 2)
		job.sky_scale.fill(0.8)
		job.walled_sky = 0.4
		job.cave_air_decay = 0.86
		var table := blocks.collision_table()
		job.solid.resize(table.size())
		for i in table.size():
			job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
		var def := objects.def(torch) as ObjectDef
		job.emitters.resize(objects.size() * 4)
		job.emitters[torch * 4] = def.light_color.r
		job.emitters[torch * 4 + 1] = def.light_color.g
		job.emitters[torch * 4 + 2] = def.light_color.b
		job.emitters[torch * 4 + 3] = 11.0
		job.run()
		return job
	var a: LightJob = make.call(true)
	var b: LightJob = make.call(false)
	assert_eq(a.bytes.size(), b.bytes.size())
	assert_eq(a.solid_bytes, b.solid_bytes, "same blocks")
	var worst := 0
	for i in a.bytes.size():
		worst = maxi(worst, absi(a.bytes[i] - b.bytes[i]))
	assert_lte(worst, 1, "same light, give or take rounding")


func test_closed_doors_block_torch_light() -> void:
	# A room (x 4..15) with a stone wall at x 16 and a closed 1x8 door in it (rows 20..27),
	# open air (no walls) outside, a torch inside near the door.
	var stone := blocks.index_of(&"stone")
	var tiles := PackedInt32Array()
	tiles.resize(ChunkData.AREA)
	for y in ChunkData.SIZE:
		for x in ChunkData.SIZE:
			if y >= 28 or x < 2 or (x == 16 and y < 20) or y < 10:
				tiles[y * ChunkData.SIZE + x] = stone
	var walls := PackedInt32Array()
	walls.resize(ChunkData.AREA)
	walls.fill(1)  # dark everywhere: only the torch lights it
	var objs := PackedInt32Array()
	objs.resize(ChunkData.AREA)
	var objects := TileTypes.new(&"objects")
	var torch := objects.index_of(&"torch")
	var door := objects.index_of(&"door")
	var filler := objects.index_of(&"filler")
	objs[22 * ChunkData.SIZE + 14] = torch
	objs[27 * ChunkData.SIZE + 16] = door
	for y in range(20, 27):
		objs[y * ChunkData.SIZE + 16] = filler
	var run := func(with_door: bool) -> int:
		var job := LightJob.new()
		job.rect = Rect2i(0, 0, ChunkData.SIZE, ChunkData.SIZE)
		job.blocks = [tiles]
		job.walls = [walls]
		job.objects = [objs]
		var table := blocks.collision_table()
		job.solid.resize(table.size())
		for i in table.size():
			job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
		var def := objects.def(torch) as ObjectDef
		job.emitters.resize(objects.size() * 4)
		job.emitters[torch * 4] = def.light_color.r
		job.emitters[torch * 4 + 1] = def.light_color.g
		job.emitters[torch * 4 + 2] = def.light_color.b
		job.emitters[torch * 4 + 3] = 11.0
		job.object_solid.resize(objects.size())
		job.object_h.resize(objects.size())
		if with_door:
			job.object_solid[door] = 1
			job.object_h[door] = 8
		job.run()
		return job.bytes[(22 * ChunkData.SIZE + 18) * 4]  # 2 tiles outside the door (red)
	var open_light: int = run.call(false)
	var shut_light: int = run.call(true)
	assert_gt(open_light, shut_light + 40, "the open doorway lets light out")
	assert_lt(shut_light, open_light / 2, "a closed door keeps most of it in (like a block)")


## Surface line at row 10 for every column.
class FlatGen extends WorldGenerator:
	func surface_at(_x: int) -> int:
		return 10


func test_build_job_finds_floors_for_loose_pickups() -> void:
	var S := ChunkBuildJob.SIZE
	var grass := blocks.index_of(&"grass")
	var dirt := blocks.index_of(&"dirt")
	var stone := blocks.index_of(&"stone")
	var center := PackedInt32Array()
	center.resize(S * S)
	for x in S:
		center[10 * S + x] = dirt if x == 5 else grass  # ground line, one bare dirt tile
		for y in range(11, S):
			center[y * S + x] = stone
	for x in range(8, 13):
		center[20 * S + x] = WorldData.AIR  # a cave with a stone floor at row 21
	var job := ChunkBuildJob.new()
	job.coord = Vector2i.ZERO
	job.world_width = S * 4
	job.world_height = S * 4
	job.kinds = blocks.kinds
	job.generator = FlatGen.new(blocks, walls, S * 4, S * 4, 1)
	for i in 9:
		job.blocks.append(center if i == 4 else PackedInt32Array())
	job._decor()
	var kinds: Dictionary[Vector2i, int] = {}
	for i in range(0, job.floors.size(), 3):
		kinds[Vector2i(job.floors[i], job.floors[i + 1])] = job.floors[i + 2]
	assert_eq(kinds.get(Vector2i(5, 10), -1), ChunkBuildJob.FLOOR_GROUND, "bare surface dirt")
	for x in range(8, 13):
		assert_eq(kinds.get(Vector2i(x, 21), -1), ChunkBuildJob.FLOOR_CAVE, "cave floor")
	assert_false(kinds.has(Vector2i(0, 10)), "first grass top is decor, not a floor")
	assert_false(kinds.has(Vector2i(0, 11)), "covered tiles are not floors")
	assert_eq(job.decor.size() / 4, S - 1, "every grass column but the dirt one is decor")


## Phase 99c: moving lights spread tile by tile; blocks dim them fast but not to nothing
## right away, and the C++ step matches the GDScript one.
func test_moving_lights_spread_and_fade_into_blocks() -> void:
	var map := Vector2i(40, 20)
	var solid := PackedByteArray()
	solid.resize(map.x * map.y)
	for y in map.y:
		for x in range(24, 40):
			solid[y * map.x + x] = 255  # rock from x 24 on
	var inputs := {"window": Rect2i(0, 0, 40, 20), "map_size": map, "solid": solid,
		"lights": [[Vector2(20.5, 10.5), 8.0, Color.WHITE, 1.0, []], [Vector2(5, 5), 3.0, Color(0.2, 0.5, 1.0), 0.3, [Vector2i(4, 4), Vector2i(5, 4)]]],
		"source_solid_factor": 6.0, "source_curve": 0.6}
	var gd := LightJob.spread_dynamic(inputs)
	var at := func(b: PackedByteArray, x: int, y: int) -> int: return b[(y * 40 + x) * 3]
	assert_gt(at.call(gd, 20, 10), 240, "bright at the light")
	assert_gt(at.call(gd, 23, 10), at.call(gd, 26, 10), "dimmer once inside the rock")
	assert_gt(at.call(gd, 25, 10), 10, "the first block still glows a little (not stopped dead)")
	assert_lt(at.call(gd, 32, 10), 5, "deep in the rock: dark")
	var tint: int = gd[(4 * 40 + 4) * 3 + 2]
	assert_between(tint, 40, 160, "a faint glow tints its spot")
	assert_lt(int(gd[(4 * 40 + 4) * 3]), 40, "mostly its color, little white")
	if ClassDB.class_exists(&"LightStep"):
		var native: PackedByteArray = (ClassDB.instantiate(&"LightStep") as RefCounted).call("dynamic", inputs)
		var worst := 0
		for i in gd.size():
			worst = maxi(worst, absi(gd[i] - native[i]))
		assert_lte(worst, 1, "C++ matches GDScript")


## Phase 115: within LightMap.sky_depth_tiles of the surface, air with no back wall is open
## sky (a hole into a hillside, under an overhang); with a back wall it stays shaded.
func test_wall_less_air_near_the_surface_is_sky() -> void:
	var stone := blocks.index_of(&"stone")
	var dirt_wall := (TileTypes.new(&"walls")).index_of(&"dirt_wall")
	var sky := PackedInt32Array()
	sky.resize(ChunkData.AREA)
	var rock := PackedInt32Array()
	rock.resize(ChunkData.AREA)
	rock.fill(stone)
	var walls := PackedInt32Array()
	walls.resize(ChunkData.AREA)
	for y in range(4, 10):
		for x in range(4, 10):
			rock[y * ChunkData.SIZE + x] = 0  # an open pocket, no back wall
		for x in range(14, 20):
			rock[y * ChunkData.SIZE + x] = 0  # a pocket with a back wall
			walls[y * ChunkData.SIZE + x] = dirt_wall
	var no_walls := PackedInt32Array()
	no_walls.resize(ChunkData.AREA)
	var job := LightJob.new()
	job.rect = Rect2i(0, 0, ChunkData.SIZE, ChunkData.SIZE * 2)
	job.blocks = [sky, rock]
	job.walls = [no_walls, walls]
	job.sky_floor.resize(ChunkData.SIZE)
	var lm := LightMap.new()
	var lm_depth := lm.sky_depth_tiles
	job.sky_floor.fill(ChunkData.SIZE + lm_depth)
	lm.free()
	var table := blocks.collision_table()
	job.solid.resize(table.size())
	for i in table.size():
		job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
	job.run()
	var w := ChunkData.SIZE
	var at := func(x: int, y: int) -> int: return job.bytes[(y * w + x) * 4 + 3]
	assert_eq(at.call(6, ChunkData.SIZE + 7), 255, "the wall-less pocket 7 tiles down is sunlit")
	assert_lt(at.call(16, ChunkData.SIZE + 7), 255, "the walled one is shaded")
	# Phase 115c: the walled pocket is under the natural ground: no walled_sky glow there.
	job.walled_sky = 0.4
	job.ground_above = lm_depth
	job.run()
	assert_lt(at.call(16, ChunkData.SIZE + 8), 60, "a walled cave under the ground isn't lit by walled_sky")


## Phase 115e: an area that starts below the open sky still gets the sunlight coming
## down a shaft from above it (pad_top rows are lit too, then cropped off).
func test_sunlight_from_above_the_loaded_area() -> void:
	var stone := blocks.index_of(&"stone")
	var sky := PackedInt32Array()
	sky.resize(ChunkData.AREA)
	var rock := PackedInt32Array()
	rock.resize(ChunkData.AREA)
	rock.fill(stone)
	for y in ChunkData.SIZE:
		for x in range(14, 18):
			rock[y * ChunkData.SIZE + x] = WorldData.AIR
	var none := PackedInt32Array()
	none.resize(ChunkData.AREA)
	var table := blocks.collision_table()
	var make := func(top_chunk: int, pad: int) -> LightJob:
		var job := LightJob.new()
		var all: Array[PackedInt32Array] = [sky, rock, rock]
		for c in range(top_chunk, all.size()):
			job.blocks.append(all[c])
			job.walls.append(none)
		job.rect = Rect2i(0, top_chunk * ChunkData.SIZE, ChunkData.SIZE, ChunkData.SIZE * job.blocks.size())
		job.pad_top = pad
		job.sky_floor.resize(ChunkData.SIZE)
		job.sky_floor.fill(ChunkData.SIZE - job.rect.position.y)
		job.solid.resize(table.size())
		for i in table.size():
			job.solid[i] = 1 if table[i] == TileDef.Collision.SOLID else 0
		job.run()
		return job
	var whole: LightJob = make.call(0, 0)
	var padded: LightJob = make.call(0, ChunkData.SIZE)
	var bare: LightJob = make.call(1, 0)
	assert_eq(padded.rect, bare.rect, "cropped back to the shown area")
	var w := ChunkData.SIZE
	var i := (10 * w + 15) * 4 + 3  # 10 tiles down the shaft
	assert_eq(padded.bytes[i], whole.bytes[i + ChunkData.AREA * 4], "same light as lighting it all")
	assert_gt(padded.bytes[i], 100, "the shaft is lit from above")
	assert_lt(bare.bytes[i], padded.bytes[i], "without the pad it would be dark")
