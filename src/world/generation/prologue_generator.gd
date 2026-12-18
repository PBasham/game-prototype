class_name PrologueGenerator
extends WorldGenerator
## Phase 114: the prologue's world, built from its hand-made scene (PrologueMap). The map
## sits at `ORIGIN`; above the map is sky, everywhere else (beside and below it) solid
## stone. Never used for real worlds.

const ORIGIN := Vector2i(100, 100)

var map: PrologueMap
## Block, wall and decor indices by world tile (worked out once, read on worker threads).
var _bi: Dictionary[Vector2i, int] = {}
var _wi: Dictionary[Vector2i, int] = {}
var _oi: Dictionary[Vector2i, int] = {}
var _trees: Dictionary[int, bool] = {}
var _top: Dictionary[int, int] = {}


func _init(tiles: TileTypes, walls: TileTypes, world_width: int, world_height: int, world_seed: int,
		objects: TileTypes = null, prologue_map: PrologueMap = null) -> void:
	super(tiles, walls, world_width, world_height, world_seed)
	map = prologue_map if prologue_map else PrologueMap.load_scene()
	for t: Vector2i in map.blocks:
		_bi[t + ORIGIN] = maxi(tiles.index_of(map.blocks[t]), 0)
	for t: Vector2i in map.walls:
		_wi[t + ORIGIN] = maxi(walls.index_of(map.walls[t]), 0)
	if objects:
		for t: Vector2i in map.decor:
			_oi[t + ORIGIN] = maxi(objects.index_of(map.decor[t]), 0)
	for o: Array in map.objects:
		if o[0] == &"tree":
			_trees[(o[1] as Vector2i).x + ORIGIN.x] = true
	# The top solid tile of each column (the surface: sunlight, trees, the backdrop).
	for t: Vector2i in _bi:
		if _bi[t] > 0 and (not _top.has(t.x) or t.y < _top[t.x]):
			_top[t.x] = t.y


func spawn_tile() -> Vector2i:
	var at := map.spawn + ORIGIN
	# Down to the first solid tile under the Spawn marker.
	for i in 200:
		if _block(at.x, at.y) > 0:
			return at
		at.y += 1
	return map.spawn + ORIGIN


func surface_at(x: int) -> int:
	return _top.get(posmod(x, width), ORIGIN.y + map.bounds.position.y)


## Phase 115b: sunlight's ground line is one row for the whole map (the map's GroundLine
## marker, else where you wake up), not each column's top block: air under an overhang or
## in a hole in a cliff is open sky when its back wall is gone.
func light_floor_at(_x: int) -> int:
	if map.ground_line >= 0:
		return map.ground_line + ORIGIN.y
	return spawn_tile().y


func tree_at(x: int) -> int:
	return 0 if _trees.has(posmod(x, width)) else -1


func world_bounds() -> Rect2i:
	return Rect2i(map.bounds.position + ORIGIN, map.bounds.size)


func _block(x: int, y: int) -> int:
	var t := Vector2i(x, y)
	if _bi.has(t):
		return _bi[t]
	var b := world_bounds()
	if y < b.position.y:
		return WorldData.AIR  # sky above the map
	if b.has_point(t):
		return WorldData.AIR  # inside the map, unpainted: air
	return _b[&"stone"]  # beside and below the map: solid rock


func generate_chunk(chunk: ChunkData) -> void:
	var ox := chunk.coord.x * ChunkData.SIZE
	var oy := chunk.coord.y * ChunkData.SIZE
	var b := world_bounds()
	for ly in ChunkData.SIZE:
		for lx in ChunkData.SIZE:
			var x := ox + lx
			var y := oy + ly
			var t := Vector2i(x, y)
			var i := ChunkData.local_index(lx, ly)
			chunk.blocks[i] = _block(x, y)
			if _wi.has(t):
				chunk.walls[i] = _wi[t]
			elif y >= b.position.y and not b.has_point(t):
				chunk.walls[i] = _w[&"stone_wall"]
			if _oi.has(t):
				chunk.objects[i] = _oi[t]
			var wet: int = map.water.get(t - ORIGIN, 0)
			if wet > 0:
				if chunk.water.is_empty():
					chunk.water.resize(ChunkData.AREA)
				chunk.water[i] = wet
