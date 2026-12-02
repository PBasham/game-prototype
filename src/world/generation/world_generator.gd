class_name WorldGenerator
extends RefCounted
## Base for world generators. A generator is a pure function of (seed, x, y): any chunk
## can be generated on its own, in any order, on any thread, and the same seed always
## gives the same world. Nothing here may write shared state after _init.
##
## World creates one with WorldGenerator.create(kind, ...). Kinds:
##   &"forest"  the real world (ForestGenerator, tuned by data/worldgen/forest.tres)
##   &"course"  dev-only movement test course (CourseGenerator)
##   &"water_test"  dev-only water test rigs (WaterTestGenerator, Phase 104)
##   &"prologue"  the hand-built prologue (PrologueGenerator, Phase 114; World makes it)

const KINDS: Array[StringName] = [&"forest", &"course", &"water_test", &"prologue"]

var width: int
var height: int
var seed: int

## Block and wall indices by id, filled by _ids().
var _b: Dictionary[StringName, int] = {}
var _w: Dictionary[StringName, int] = {}


static func create(kind: StringName, tiles: TileTypes, walls: TileTypes, world_width: int,
		world_height: int, world_seed: int) -> WorldGenerator:
	match kind:
		&"course":
			return CourseGenerator.new(tiles, walls, world_width, world_height, world_seed)
		&"water_test":
			return WaterTestGenerator.new(tiles, walls, world_width, world_height, world_seed)
		_:
			return ForestGenerator.new(tiles, walls, world_width, world_height, world_seed)


func _init(tiles: TileTypes, walls: TileTypes, world_width: int, world_height: int, world_seed: int) -> void:
	width = world_width
	height = world_height
	seed = world_seed
	for id: StringName in [&"dirt", &"grass", &"stone", &"copper_ore", &"iron_ore", &"clay", &"wood_planks", &"wood_platform", &"rope",
			&"dark_forest_dirt", &"dark_forest_grass", &"dark_forest_stone", &"sand", &"hard_sand", &"abyssal_stone"]:
		_b[id] = tiles.index_of(id)
	for id: StringName in [&"dirt_wall", &"stone_wall", &"wood_wall", &"dark_forest_dirt_wall", &"dark_forest_stone_wall",
			&"sand_wall", &"hard_sand_wall"]:
		_w[id] = walls.index_of(id)


## Where a new player appears: the surface tile they stand on.
func spawn_tile() -> Vector2i:
	return Vector2i.ZERO


## Row of the top solid tile at column x, ignoring caves (x is wrapped, 0..width-1).
func surface_at(_x: int) -> int:
	return 0


## Fills a fresh chunk. Runs on worker threads.
func generate_chunk(_chunk: ChunkData) -> void:
	pass


## Tree art variant for column x, or -1. Read by chunk builds (worker threads).
func tree_at(_x: int) -> int:
	return -1


## 0 away from the ocean, more than 0 on its beaches and water (x wrapped).
func ocean_at(_x: int) -> float:
	return 0.0


## 0 outside the Dark Forest, 1 deep inside it, in between at its edges (x wrapped).
func dark_forest_at(_x: int) -> float:
	return 0.0


## The biome at column x (spawn tables, music later).
func biome_at(x: int) -> StringName:
	if ocean_at(posmod(x, maxi(width, 1))) > 0.0:
		return &"ocean"
	return &"dark_forest" if dark_forest_at(posmod(x, maxi(width, 1))) >= 0.5 else &"forest"


## True where the world starts out full of water (an ocean, a pond): the voxel layer
## fills these tiles with water when their chunk is first made.
func water_at(_x: int, _y: int) -> bool:
	return false


## Phase 117: depth layers, like Terraria's, measured from the "level surface" (sea
## level): Sky, Surface, Underground, Caverns.
const LAYER_SKY := &"sky"
const LAYER_SURFACE := &"surface"
const LAYER_UNDERGROUND := &"underground"
const LAYER_CAVERNS := &"caverns"
const LAYER_NAMES := {LAYER_SKY: "Sky", LAYER_SURFACE: "Surface", LAYER_UNDERGROUND: "Underground", LAYER_CAVERNS: "Caverns"}


## The row each layer starts at: [Surface, Underground, Caverns] (Sky is everything above
## the first). Empty: this world has no layers (all Surface).
func layer_rows() -> PackedInt32Array:
	return PackedInt32Array()


## The level surface (sea level) row, or -1 without layers.
func level_row() -> int:
	return -1


## The depth layer at row y.
func depth_layer(y: int) -> StringName:
	var rows := layer_rows()
	if rows.is_empty():
		return LAYER_SURFACE
	if y < rows[0]:
		return LAYER_SKY
	if y < rows[1]:
		return LAYER_SURFACE
	if y < rows[2]:
		return LAYER_UNDERGROUND
	return LAYER_CAVERNS


## "Caverns, 74 below" (tiles from the level surface), for the F3 overlay and the Depth
## Meter later.
func depth_text(y: int) -> String:
	var name: String = LAYER_NAMES[depth_layer(y)]
	var lv := level_row()
	if lv < 0:
		return name
	var d := y - lv
	return "%s, %s" % [name, "sea level" if d == 0 else ("%d below" % d if d > 0 else "%d above" % -d)]


## Where sunlight stops in column x (the light map's sky floor). The surface by default.
func light_floor_at(x: int) -> int:
	return surface_at(x)


## True where the Deep's flooded caves are (under the ocean). None by default.
func deep_open(_x: int, _y: int) -> bool:
	return false


## True inside the sea (within its Abyssal Stone shell, at or below sea level): open
## space here refills with water (VoxelLayer's ocean refill). None by default.
func sea_at(_x: int, _y: int) -> bool:
	return false


## The plant on the ground of column x (SeaFlora): Vector3i(kind, size, ground row).
## Kinds: 0 none, 1 seagrass (size = art variant), 2 kelp (size = tiles tall), 3 dune
## grass (size = art variant).
func sea_plant_at(_x: int) -> Vector3i:
	return Vector3i.ZERO


## Flower art variant for column x, or -1.
func flower_at(_x: int) -> int:
	return -1


## Signed distance from `from` to x, the short way around the wrapped world.
func wrap_delta(x: int, from: int) -> int:
	return posmod(x - from + width / 2, width) - width / 2
