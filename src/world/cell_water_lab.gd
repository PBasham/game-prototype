class_name CellWaterLab
extends Node2D
## Phase 107 prototype (dev): Noita-style pixel water (CellWater, C++) in one rectangle
## of the world, to compare with the game's tile water. Console `cellwater [w] [h]` turns
## the tile water in a box around you into cells (2x2 world pixels, 16 a tile) and runs
## them there; `cellwater off` ends it (that water is gone). Blocks changing in the box
## (mining, a lever opening a plug) change the cells. Only a picture and a measurement:
## you don't swim in it, and it doesn't leave the box.

## Cells a fall moves per step, and how far water runs sideways a step (Noita's
## dispersion: more = flatter pools, faster floods).
@export var fall := 2
@export var disperse := 5
## How far (cells) resting water looks sideways for a drop. Water only spreads toward
## one, so it can go still and sleep; past this it keeps a step of a cell or two.
@export var look := 128
## Phase 110: the most resting water is pushed sideways a step (cells; 16 = 2 tiles, the
## tile water's reach), reached under `depth_full` cells (16 = 4 tiles) of water. Less
## water over it, less push: a deep tank jets, a shallow one dribbles.
@export var weight_reach := 16
@export var depth_full := 16
## Phase 110b: cells a falling pixel runs along a water surface when it lands (spreads a
## stream over the pool it falls into; 0 = it stops where it hits).
@export var land_spread := 3
@export var steps_per_second := 60.0
## Phase 107b pressure: a body of water moves up to this many of its top cells into its
## lowest open spots each pressure pass (0 = no pressure). Since Phase 110 it only levels:
## the spots it fills stand on something (spilling out is depth's push, as moving water).
@export var pressure_rate := 12
## Steps between pressure passes.
@export var pressure_every := 1
## Pressure may raise water (up a shaft, the far side of a U-tube) to the body's top.
## Off (default): water only spreads along floors and out through holes.
@export var climb := false
## Bodies bigger than this many cells get no pressure (cost guard).
@export var pressure_max_body := 200000

const CELLS := 4  # cells per tile side

var world: World
var origin := Vector2i.ZERO  # top-left tile
var size_tiles := Vector2i.ZERO
var sim: RefCounted
var _sprite: Sprite2D
var _img: Image
var _tex: ImageTexture
var _acc := 0.0
var _last_us := 0
var _moved := 0


## Starts the lab over `rect` (tiles): solids and the tile water there become cells.
func start(w: World, rect: Rect2i) -> void:
	world = w
	origin = rect.position
	size_tiles = rect.size
	sim = ClassDB.instantiate(&"CellWater")
	sim.call("setup", size_tiles * CELLS)
	sim.call("configure", fall, disperse, look)
	sim.call("set_weight_reach", weight_reach)
	sim.call("set_depth_full", depth_full)
	sim.call("set_land_spread", land_spread)
	sim.call("configure_pressure", pressure_rate, pressure_every, climb, pressure_max_body)
	var v := world.voxels
	for ty in size_tiles.y:
		for tx in size_tiles.x:
			var t := world.wrap_tile(origin + Vector2i(tx, ty))
			if world.is_solid(t):
				sim.call("fill_rect", tx * CELLS, ty * CELLS, CELLS, CELLS, 255)
				continue
			var u := v.water_units(t)
			if u <= 0:
				continue
			var packed: int = v.water[t]
			var salt := VoxelLayer._salt(packed) * 2 > u
			var cells := clampi(roundi(u / float(VoxelLayer.UNIT)), 0, CELLS * CELLS)
			var rows := ceili(cells / float(CELLS))
			sim.call("fill_rect", tx * CELLS, ty * CELLS + CELLS - rows, CELLS, rows, 2 if salt else 1)
			# The tile water here is now cells.
			v.water.erase(t)
			v._wactive.erase(t)
			v._water_touched(t, packed)
	world.block_changed.connect(_on_block_changed)
	_img = Image.create_empty(size_tiles.x * CELLS, size_tiles.y * CELLS, false, Image.FORMAT_R8)
	_tex = ImageTexture.create_from_image(_img)
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture = _tex
	_sprite.scale = Vector2(World.TILE / float(CELLS), World.TILE / float(CELLS))
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/world/cell_water.gdshader")
	mat.set_shader_parameter("fresh", v.water_view_color(false))
	mat.set_shader_parameter("salt", v.water_view_color(true))
	mat.set_shader_parameter("cells", Vector2(size_tiles * CELLS))
	_sprite.material = mat
	_sprite.z_index = VoxelLayer.Z
	add_child(_sprite)


func _on_block_changed(t: Vector2i, _old: int, _new: int) -> void:
	var l := Vector2i(posmod(t.x - origin.x, world.data.width), t.y - origin.y)
	if l.x < 0 or l.y < 0 or l.x >= size_tiles.x or l.y >= size_tiles.y:
		return
	if world.is_solid(t):
		sim.call("fill_rect", l.x * CELLS, l.y * CELLS, CELLS, CELLS, 255)
	else:
		for cy in CELLS:
			for cx in CELLS:
				if int(sim.call("get_cell", l.x * CELLS + cx, l.y * CELLS + cy)) == 255:
					sim.call("set_cell", l.x * CELLS + cx, l.y * CELLS + cy, 0)


func _physics_process(delta: float) -> void:
	if sim == null:
		return
	_acc = minf(_acc + delta * steps_per_second, 3.0)
	while _acc >= 1.0:
		_acc -= 1.0
		var t0 := Time.get_ticks_usec()
		_moved = int(sim.call("step"))
		_last_us = Time.get_ticks_usec() - t0
		PerfStats.add("cell water step", _last_us)
	DebugOverlay.watch("cell water", "%dx%d tiles, %d cells moved (%d by pressure, climb %s), %d dirty chunks, step %.2f ms" % [
		size_tiles.x, size_tiles.y, _moved, int(sim.call("pressure_moved")), "on" if climb else "off",
		int(sim.call("dirty_chunks")), _last_us / 1000.0])


## Console `cellwater climb on|off`, `cellwater pressure N`.
func set_pressure(rate: int, climbs: bool) -> void:
	pressure_rate = rate
	climb = climbs
	if sim:
		sim.call("configure_pressure", pressure_rate, pressure_every, climb, pressure_max_body)
		sim.call("wake_all")  # Phase 110b: settled water only feels the change if it's looked at


func _process(_delta: float) -> void:
	if sim == null:
		return
	_img.set_data(size_tiles.x * CELLS, size_tiles.y * CELLS, false, Image.FORMAT_R8, sim.call("bytes"))
	_tex.update(_img)
	_sprite.position = Vector2(world.near_player_x(origin.x * World.TILE), origin.y * World.TILE)
