class_name WaterTestGenerator
extends WorldGenerator
## Phase 104: dev-only "Water Test World" (main menu, dev section; console `watertest
## [seed]`; `-- --world=water_test`). A tiny flat world of test rigs side by side, each
## sealed by glass plugs: mine a plug (or console `plugs`) to start it. The seed varies
## every rig's size a little, so each load tests slightly different shapes; the same
## seed rebuilds the same world. Never used for real worlds.
##
## Rigs, left to right: lake over a tunnel, lake over caves, waterfall, terraces, wide
## pool, salt meets fresh, ocean edge (endless sea, beaches, flooded caves), flood tank.
## Units are tiles; y grows down; `ground` is the surface row.

const SPAWN_X := 30

var ground := 200
## [Rect2i, op] in order; later ones win. Ops: &"air", &"plug", &"stone", &"sand",
## &"hard_sand", &"fresh" (air with fresh water), &"salt" (air with endless sea water).
var shapes: Array[Array] = []
## [Vector2i tile, String] for the labels over each rig.
var labels: Array[Array] = []
var _rng := RandomNumberGenerator.new()
## Phase 105: every plug is actuated glass wired to a Lever on the ground beside its rig.
## Wire bits by tile (Wiring.WIRE | Wiring.ACTUATOR) and the levers' tiles. World sets
## lever_id (the Lever object's index) before any chunk is made.
var wiring: Dictionary[Vector2i, int] = {}
var levers: Array[Vector2i] = []
var lever_id := -1
var filler_id := -1


func _init(tiles: TileTypes, walls: TileTypes, world_width: int, world_height: int, world_seed: int) -> void:
	super(tiles, walls, world_width, world_height, world_seed)
	_b[&"glass"] = tiles.index_of(&"glass")
	_rng.seed = world_seed
	ground = mini(200, int(height * 0.4))
	var x := 60
	x = _lake_tunnel(x) + 20
	x = _lake_caves(x) + 20
	x = _waterfall(x) + 20
	x = _terraces(x) + 20
	x = _wide_pool(x) + 20
	x = _salt_fresh(x) + 20
	x = _ocean_edge(x) + 20
	x = _flood_tank(x) + 20
	x = _u_tube(x)
	for r in plug_rects():
		_wire_plug(r)


## Every plug's tiles (console `plugs` mines them all).
func plug_rects() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for s: Array in shapes:
		if s[1] == &"plug":
			out.append(s[0] as Rect2i)
	return out


func spawn_tile() -> Vector2i:
	return Vector2i(SPAWN_X, ground)


func surface_at(_x: int) -> int:
	return ground


## Sunlight goes down to the first solid tile, so the open rigs are lit like the surface.
func light_floor_at(x: int) -> int:
	x = posmod(x, width)
	for y in range(ground, mini(ground + 120, height)):
		if block_at(x, y) != WorldData.AIR:
			return y
	return ground


func generate_chunk(chunk: ChunkData) -> void:
	var ox := chunk.coord.x * ChunkData.SIZE
	var oy := chunk.coord.y * ChunkData.SIZE
	var area := Rect2i(ox, oy, ChunkData.SIZE, ChunkData.SIZE)
	var near: Array[Array] = []
	for s: Array in shapes:
		if (s[0] as Rect2i).intersects(area):
			near.append(s)
	for ly in ChunkData.SIZE:
		for lx in ChunkData.SIZE:
			var x := ox + lx
			var y := oy + ly
			var i := ChunkData.local_index(lx, ly)
			var op := _op_at(x, y, near)
			chunk.blocks[i] = _block_for(op, x, y)
			# No back walls in the rigs, so daylight reaches into them.
			chunk.walls[i] = WorldData.AIR if op in [&"air", &"fresh", &"salt"] else _wall(y)
			var bits: int = wiring.get(Vector2i(x, y), 0)
			if bits != 0:
				if chunk.wiring.is_empty():
					chunk.wiring.resize(ChunkData.AREA)
				chunk.wiring[i] = bits
			if lever_id > 0 and Vector2i(x, y) in levers:
				chunk.objects[i] = lever_id
			elif filler_id > 0 and Vector2i(x, y + 1) in levers:
				chunk.objects[i] = filler_id  # the Lever is 2 tall
			if op == &"fresh" or op == &"salt":
				if chunk.water.is_empty():
					chunk.water.resize(ChunkData.AREA)
				chunk.water[i] = 1 if op == &"fresh" else 2


func block_at(x: int, y: int) -> int:
	x = posmod(x, width)
	return _block_for(_op_at(x, y, shapes), x, y)


func _op_at(x: int, y: int, list: Array[Array]) -> StringName:
	var op: StringName = &""
	var p := Vector2i(x, y)
	for s: Array in list:
		if (s[0] as Rect2i).has_point(p):
			op = s[1]
	return op


func _block_for(op: StringName, x: int, y: int) -> int:
	match op:
		&"air", &"fresh", &"salt":
			return WorldData.AIR
		&"plug":
			return _b[&"glass"] if _b[&"glass"] > 0 else _b[&"stone"]
		&"stone":
			return _b[&"stone"]
		&"sand":
			return _b[&"sand"]
		&"hard_sand":
			return _b[&"hard_sand"]
	if y < ground:
		return WorldData.AIR
	if y == ground:
		return _b[&"grass"]
	if y < ground + 6:
		return _b[&"dirt"]
	if GenUtil.hash01(x / 3, y / 3, seed + 11) < 0.02:
		return _b[&"copper_ore"]
	return _b[&"stone"]


func _wall(y: int) -> int:
	if y < ground + 3:
		return WorldData.AIR
	return _w[&"dirt_wall"] if y < ground + 6 else _w[&"stone_wall"]


func _add(r: Rect2i, op: StringName) -> void:
	shapes.append([r, op])


## A Lever on the ground beside the plug (the nearest uncarved spot to its right, else
## left) and wire from it down and across to the plug, whose tiles all get actuators.
func _wire_plug(r: Rect2i) -> void:
	var lx := -1
	for dx in range(1, 200):
		for x: int in [r.end.x + dx, r.position.x - 1 - dx]:
			if lx < 0 and _op_at(x, ground, shapes) == &"" and _op_at(x, ground - 1, shapes) == &"" \
					and _op_at(x, ground - 2, shapes) == &"" and not Vector2i(x, ground - 1) in levers:
				lx = x
		if lx >= 0:
			break
	if lx < 0:
		return
	var lever := Vector2i(lx, ground - 1)
	levers.append(lever)
	var target := Vector2i(r.position.x if lx < r.position.x else r.end.x - 1, r.position.y)
	for y in range(lever.y, target.y + 1):
		wiring[Vector2i(lx, y)] = Wiring.WIRE
	var step := 1 if target.x >= lx else -1
	for x in range(lx, target.x + step, step):
		wiring[Vector2i(x, target.y)] = Wiring.WIRE
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			wiring[Vector2i(x, y)] = Wiring.WIRE | Wiring.ACTUATOR


func _label(x: int, text: String) -> void:
	labels.append([Vector2i(x, ground - 14), text])


# --- rigs (each returns the column after it) ------------------------------------------

## A lake whose wall to a long tunnel is a plug: water floods sideways.
func _lake_tunnel(x: int) -> int:
	var lw := _rng.randi_range(26, 40)
	var ld := _rng.randi_range(10, 16)
	var tl := _rng.randi_range(40, 60)
	var th := _rng.randi_range(3, 5)
	var g := ground
	_add(Rect2i(x, g, lw, ld), &"air")
	_add(Rect2i(x, g + 1, lw, ld - 1), &"fresh")
	var ty := g + ld - th
	_add(Rect2i(x + lw, ty, 2, th), &"plug")
	# The tunnel: level, then a step down partway along.
	var half := tl / 2
	_add(Rect2i(x + lw + 2, ty, half, th), &"air")
	var drop := _rng.randi_range(2, 4)
	_add(Rect2i(x + lw + 2 + half, ty, tl - half, th + drop), &"air")
	_label(x + lw / 2, "1  Lake over a tunnel")
	return x + lw + 2 + tl


## A lake with a plug in its floor over a cave system: water floods down.
func _lake_caves(x: int) -> int:
	var lw := _rng.randi_range(28, 36)
	var ld := _rng.randi_range(8, 12)
	var g := ground
	_add(Rect2i(x, g, lw, ld), &"air")
	_add(Rect2i(x, g + 1, lw, ld - 1), &"fresh")
	var cx := x + lw / 2
	_add(Rect2i(cx - 3, g + ld, 6, 2), &"plug")
	var y := g + ld + 2
	var px := cx - 3
	for i in 3:
		var shaft := _rng.randi_range(3, 7)
		_add(Rect2i(px, y, 3, shaft), &"air")
		y += shaft
		var cw := _rng.randi_range(12, 20)
		var ch := _rng.randi_range(5, 9)
		var left := px - _rng.randi_range(2, cw - 4)
		left = clampi(left, x - 6, x + lw + 6 - cw)
		_add(Rect2i(left, y, cw, ch), &"air")
		# The next shaft drops from the chamber's far side.
		px = left + (cw - 4 if i % 2 == 0 else 1)
		y += ch
	_label(cx, "2  Lake over caves")
	return x + lw + 6


## A deep reservoir with a plug window near its bottom into a deep pit: a waterfall.
func _waterfall(x: int) -> int:
	var rw := _rng.randi_range(18, 26)
	var rd := _rng.randi_range(16, 22)
	var pw := _rng.randi_range(12, 16)
	var g := ground
	_add(Rect2i(x, g, rw, rd), &"air")
	_add(Rect2i(x, g + 1, rw, rd - 1), &"fresh")
	_add(Rect2i(x + rw, g + rd - 5, 2, 3), &"plug")
	_add(Rect2i(x + rw + 2, g, pw, rd + _rng.randi_range(35, 45)), &"air")
	_label(x + rw, "3  Waterfall")
	return x + rw + 2 + pw


## A reservoir at the top of stepped basins: each fills and spills into the next.
func _terraces(x: int) -> int:
	var n := _rng.randi_range(5, 7)
	var sw := _rng.randi_range(7, 10)
	var sd := _rng.randi_range(4, 6)
	var g := ground
	for i in n:
		var floor_y := g + 6 + i * sd
		_add(Rect2i(x + i * sw, g, sw, floor_y - g), &"air")
		if i == 0:
			_add(Rect2i(x, g + 1, sw, floor_y - g - 1), &"fresh")
	# Lips: the reservoir's is a full-height plug, the rest are low walls to spill over.
	for i in n - 1:
		var floor_y := g + 6 + i * sd
		var lip := Rect2i(x + (i + 1) * sw - 1, g + 1, 1, floor_y - g - 1) if i == 0 \
			else Rect2i(x + (i + 1) * sw - 1, floor_y - 2, 1, 2)
		_add(lip, &"plug" if i == 0 else &"stone")
	_label(x + n * sw / 2, "4  Terraces")
	return x + n * sw


## A wide, full pool: jump and wade in it for ripples.
func _wide_pool(x: int) -> int:
	var pw := _rng.randi_range(60, 80)
	var pd := _rng.randi_range(8, 12)
	var g := ground
	_add(Rect2i(x, g, pw, pd), &"air")
	_add(Rect2i(x, g + 1, pw, pd - 1), &"fresh")
	_label(x + pw / 2, "5  Wide pool")
	return x + pw


## Endless sea water beside a fresh basin, a plug wall between: salt meets fresh.
func _salt_fresh(x: int) -> int:
	var bw := _rng.randi_range(18, 24)
	var bd := _rng.randi_range(12, 16)
	var g := ground
	_add(Rect2i(x, g, bw * 2 + 2, bd), &"air")
	_add(Rect2i(x, g + 1, bw, bd - 1), &"salt")
	_add(Rect2i(x + bw, g, 2, bd), &"plug")
	_add(Rect2i(x + bw + 2, g + bd - bd / 2, bw, bd / 2), &"fresh")  # the bottom half, to the floor
	_label(x + bw, "6  Salt meets fresh")
	return x + bw * 2 + 2


## A small ocean deeper than a chunk (to catch seams): sand beaches, endless sea water,
## flooded caves under it, and a plugged dry cave beside it.
func _ocean_edge(x: int) -> int:
	var sw := _rng.randi_range(100, 120)
	var depth := _rng.randi_range(40, 48)
	var beach := 28
	var g := ground
	# Beaches slope down to the sea floor (1 tile down every 1.5 across).
	for i in beach:
		var d := mini(i * 2 / 3, depth)
		_add(Rect2i(x + i, g, 1, d + 1), &"air")
		if d > 0:
			_add(Rect2i(x + i, g + 1, 1, d), &"salt")
		_add(Rect2i(x + i, g + d + 1, 1, 3), &"sand")
		var j := x + beach + sw + beach - 1 - i
		_add(Rect2i(j, g, 1, d + 1), &"air")
		if d > 0:
			_add(Rect2i(j, g + 1, 1, d), &"salt")
		_add(Rect2i(j, g + d + 1, 1, 3), &"sand")
	var sx := x + beach
	_add(Rect2i(sx, g, sw, depth + 1), &"air")
	_add(Rect2i(sx, g + 1, sw, depth), &"salt")
	_add(Rect2i(sx, g + depth + 1, sw, 3), &"sand")
	_add(Rect2i(sx, g + depth + 4, sw, 3), &"hard_sand")
	# Flooded caves: a diagonal tunnel down from the sea floor, then a chamber.
	var cx := sx + sw / 3
	var cy := g + depth + 1
	for i in 18:
		_add(Rect2i(cx + i, cy + i, 3, 3), &"salt")
	_add(Rect2i(cx + 18, cy + 18, 16, 6), &"salt")
	# A dry cave beside the sea floor, sealed by a plug.
	var dx := sx + sw * 2 / 3
	_add(Rect2i(dx, g + depth + 1, 3, 4), &"plug")
	_add(Rect2i(dx, g + depth + 5, 3, 8), &"air")
	_add(Rect2i(dx - 10, g + depth + 13, 24, 6), &"air")
	_label(sx + sw / 2, "7  Ocean edge")
	return x + beach * 2 + sw


## A big full tank over an empty cavern, its floor all plug: a flood, for performance.
## Phase 110: two shafts joined at the bottom, the left full, a plug in the joining pipe.
## Water doesn't climb the right shaft (pixel water: unless `cellwater climb on`).
func _u_tube(x: int) -> int:
	var lw := 4
	var depth := _rng.randi_range(26, 32)
	var gap := _rng.randi_range(14, 20)
	var g := ground
	_add(Rect2i(x, g, lw, depth), &"air")
	_add(Rect2i(x, g + 6, lw, depth - 6), &"fresh")
	_add(Rect2i(x + lw + gap, g, lw, depth), &"air")
	_add(Rect2i(x, g + depth, lw * 2 + gap, 3), &"air")
	_add(Rect2i(x, g + depth, lw, 3), &"fresh")
	_add(Rect2i(x + lw, g + depth, 2, 3), &"plug")
	_label(x + lw + gap / 2, "9  U-tube")
	return x + lw * 2 + gap


func _flood_tank(x: int) -> int:
	var tw := _rng.randi_range(50, 64)
	var td := _rng.randi_range(24, 30)
	var g := ground
	_add(Rect2i(x + 10, g, tw, td), &"air")
	_add(Rect2i(x + 10, g + 1, tw, td - 1), &"fresh")
	_add(Rect2i(x + 10, g + td, tw, 2), &"plug")
	_add(Rect2i(x, g + td + 2, tw + 20, 40), &"air")
	_label(x + 10 + tw / 2, "8  Flood tank")
	return x + tw + 20
