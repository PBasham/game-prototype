class_name LightJob
extends RefCounted
## Computes the light map for a chunk-aligned tile rectangle as plain data, so it can
## run on a worker thread. LightMap captures the chunks' tile arrays on the main thread
## (copy-on-write, so later edits don't touch this copy) and uploads the result.
##
## Like Terraria's: light is multiplied by `air_decay` for every tile it crosses through
## air and walls and by `solid_decay` through blocks, so it fades smoothly and dies a few
## blocks into the ground. Open sky (no block, no wall, above the natural ground: see
## `sky_floor`) is fully lit. Coming out of a
## block into an enclosed space (a tile with a background wall: a room, a cave) keeps
## only `indoors_factor` of it, so the sun lights the top of the ground but doesn't
## shine through a house's walls or roof. Objects that block movement (closed doors)
## block light like blocks. Nothing lit = black (plus `ambient`).
## Light sources (torches: tile objects with a light_radius) add colored light that
## fades the same way, scaled so it's down to about a tenth at its radius through air;
## blocks eat it `source_solid_factor` times faster.
##
## Phase 99: the result is RGBA8: RGB the torches' colored light, A the sky light (before
## the sky's color, which the light shader applies, so day and night need no recompute).
## Moving lights aren't here: the light shader draws them every frame (LightMap). `solid`
## (one byte a tile) tells the shader where blocks dim them. The C++ LightStep
## (native/src/light_step.cpp) does the same work much faster; this is the reference.

const SIZE := ChunkData.SIZE

# --- inputs ---
## Tile rectangle, chunk-aligned, unwrapped.
var rect: Rect2i
## Chunks covering `rect`, row-major. An empty array = not generated yet (dark).
var blocks: Array[PackedInt32Array] = []
var walls: Array[PackedInt32Array] = []
var objects: Array[PackedInt32Array] = []
## Per object id: r, g, b, radius (radius 0 = gives no light).
var emitters := PackedFloat32Array()
## Fraction of a source's reach used up per tile through solid blocks, relative to air.
var source_solid_factor := 6.0
var walled_sky := 0.0
var source_curve := 1.0
## 1 where a block id is solid (index = block id).
var solid := PackedByteArray()
## Wall ids that don't count as walls for sunlight (Glass Wall).
var clear_walls := PackedByteArray()
var air_decay := 0.965
## Sunlight through air more than cave_air_below tiles under sky_floor.
var cave_air_decay := 0.965
var cave_air_below := 4
## Phase 115c: how many rows above sky_floor the natural ground is (LightMap.sky_depth_tiles).
## Walled air gets walled_sky only above the ground; caves count from it.
var ground_above := 0
var solid_decay := 0.8
var indoors_factor := 0.0
## Per column (relative to rect): rows above this (relative to rect) can be open sky;
## air at or below it (dug out underground) isn't, it only gets light that spreads in.
var sky_floor := PackedInt32Array()
## Per column: how bright open sky is there (1 = full daylight; the Dark Forest's
## canopy lets less through). Empty = 1 everywhere.
var sky_scale := PackedFloat32Array()
## Per object id that blocks light (closed doors): its footprint width and height in
## tiles (0 = doesn't block). The id is only stored on the object's anchor (bottom-left)
## tile; the rest of the footprint is "filler", so the whole footprint is marked here.
var object_solid := PackedByteArray()
var object_h := PackedByteArray()

## Phase 115e: rows added above the area that's shown, so sunlight coming down from
## open sky above it is counted (cropped off the outputs after the run).
var pad_top := 0

# --- outputs ---
## rect.size.x * rect.size.y * 4 bytes, FORMAT_RGBA8 (RGB torches, A sky).
var bytes := PackedByteArray()
## One byte a tile: 255 where a block (or closed door) stops light.
var solid_bytes := PackedByteArray()
## Use the C++ LightStep when it's there (tests turn it off to compare).
var use_native := true
var usec := 0
var task := -1


func run() -> void:
	var t := Time.get_ticks_usec()
	if use_native and ClassDB.class_exists(&"LightStep"):
		var step: RefCounted = ClassDB.instantiate(&"LightStep")
		var out: Dictionary = step.call("run", _inputs())
		bytes = out["bytes"]
		solid_bytes = out["solid"]
		_crop()
		usec = Time.get_ticks_usec() - t
		return
	var w := rect.size.x
	var h := rect.size.y
	var cols := w / SIZE
	var light := PackedFloat32Array()
	light.resize(w * h)

	# Seed: sky tiles are lit. Flags per tile: solid (blocks and closed doors), walled.
	var solid_at := PackedByteArray()
	var walled := PackedByteArray()
	var blocked_by_object := PackedByteArray()
	blocked_by_object.resize(w * h)
	solid_at.resize(w * h)
	solid_at.fill(1)  # not generated yet: dark
	walled.resize(w * h)
	for k in blocks.size():
		var cb := blocks[k]
		if cb.is_empty():
			continue
		var cw := walls[k]
		var co := objects[k] if k < objects.size() else PackedInt32Array()
		var base := (k / cols) * SIZE * w + (k % cols) * SIZE
		for ly in SIZE:
			var row := base + ly * w
			var src := ly * SIZE
			for lx in SIZE:
				var b := cb[src + lx]
				var o := co[src + lx] if not co.is_empty() else 0
				var is_solid := b < 0 or (b > 0 and solid[b] == 1)
				solid_at[row + lx] = 1 if is_solid else 0
				if o > 0 and o < object_solid.size() and object_solid[o] > 0:
					# A blocking object: mark its whole footprint (it grows up and right).
					for dy in object_h[o]:
						for dx in object_solid[o]:
							var tx := (k % cols) * SIZE + lx + dx
							var ty := (k / cols) * SIZE + ly - dy
							if tx < w and ty >= 0:
								blocked_by_object[ty * w + tx] = 1
				var wid := cw[src + lx]
				if wid != 0 and (wid >= clear_walls.size() or clear_walls[wid] == 0):
					walled[row + lx] = 1
					if not is_solid and walled_sky > 0.0:
						var wx := (k % cols) * SIZE + lx
						var wy := (k / cols) * SIZE + ly
						if sky_floor.is_empty() or wy < sky_floor[wx] - ground_above:
							light[row + lx] = walled_sky * (1.0 if sky_scale.is_empty() else sky_scale[wx])
				elif not is_solid:
					var tx := (k % cols) * SIZE + lx
					var ty := (k / cols) * SIZE + ly
					if sky_floor.is_empty() or ty < sky_floor[tx]:
						light[row + lx] = 1.0 if sky_scale.is_empty() else sky_scale[tx]
	for i in w * h:
		if blocked_by_object[i] == 1:
			solid_at[i] = 1
			if walled[i] == 0:
				light[i] = 0.0  # a closed door isn't open sky

	# Sweep passes (left/up, then right/down), twice: close to a full flood fill. Each
	# step multiplies by the decay of the tile it moves into.
	var mult := PackedFloat32Array()
	mult.resize(w * h)
	# Phase 115e: like Terraria, walls don't eat light. Air fades at cave_air_decay only
	# when it's covered (a block somewhere above it in its column) and deep enough: an
	# open ravine or shaft fades like any air.
	var covered := PackedByteArray()
	covered.resize(w)
	for y in h:
		for x in w:
			var i := y * w + x
			if solid_at[i] == 1:
				covered[x] = 1
				mult[i] = solid_decay
			elif covered[x] == 1 and not sky_floor.is_empty() and y >= sky_floor[x] - ground_above + cave_air_below:
				mult[i] = cave_air_decay  # a cave: daylight dies out soon
			else:
				mult[i] = air_decay
	for _round in 2:
		for y in h:
			var row := y * w
			for x in w:
				var i := row + x
				var v := light[i]
				if x > 0:
					v = maxf(v, light[i - 1] * _step(mult, solid_at, walled, i, i - 1))
				if y > 0:
					v = maxf(v, light[i - w] * _step(mult, solid_at, walled, i, i - w))
				light[i] = v
		for y in range(h - 1, -1, -1):
			var row := y * w
			for x in range(w - 1, -1, -1):
				var i := row + x
				var v := light[i]
				if x < w - 1:
					v = maxf(v, light[i + 1] * _step(mult, solid_at, walled, i, i + 1))
				if y < h - 1:
					v = maxf(v, light[i + w] * _step(mult, solid_at, walled, i, i + w))
				light[i] = v

	var colored := _sources(w, h, cols, solid_at)

	bytes.resize(w * h * 4)
	solid_bytes.resize(w * h)
	for i in w * h:
		for ch in 3:
			var l := 0.0
			if not colored.is_empty():
				l = (colored[ch] as PackedFloat32Array)[i]
			bytes[i * 4 + ch] = int(clampf(l, 0.0, 1.0) * 255.0 + 0.5)
		bytes[i * 4 + 3] = int(clampf(light[i], 0.0, 1.0) * 255.0 + 0.5)
		solid_bytes[i] = 255 if solid_at[i] == 1 else 0
	_crop()
	usec = Time.get_ticks_usec() - t


## Drops the pad_top rows: the outputs cover rect without them.
func _crop() -> void:
	if pad_top <= 0:
		return
	var w := rect.size.x
	bytes = bytes.slice(pad_top * w * 4)
	solid_bytes = solid_bytes.slice(pad_top * w)
	rect = Rect2i(rect.position.x, rect.position.y + pad_top, w, rect.size.y - pad_top)
	pad_top = 0


## Everything the C++ LightStep needs, as a Dictionary.
func _inputs() -> Dictionary:
	return {
		"rect": rect, "blocks": blocks, "walls": walls, "objects": objects, "emitters": emitters,
		"source_solid_factor": source_solid_factor, "walled_sky": walled_sky, "source_curve": source_curve,
		"solid": solid, "clear_walls": clear_walls, "air_decay": air_decay, "cave_air_decay": cave_air_decay,
		"cave_air_below": cave_air_below, "ground_above": ground_above, "solid_decay": solid_decay, "indoors_factor": indoors_factor,
		"sky_floor": sky_floor, "sky_scale": sky_scale, "object_solid": object_solid, "object_h": object_h,
	}


## How much sunlight survives moving from tile `from` into tile `to`.
func _step(mult: PackedFloat32Array, solid_at: PackedByteArray, walled: PackedByteArray, to: int, from: int) -> float:
	if walled[to] == 1 and solid_at[to] == 0 and solid_at[from] == 1:
		return indoors_factor * mult[to]
	return mult[to]


## Light from sources, one array per color channel (empty if there are none). Each
## source starts at full brightness and is multiplied per tile by a decay that leaves
## about a tenth at its radius through air (that decay to the power source_solid_factor
## through solid blocks), then tinted by the source's color. Sources are grouped by
## radius and color (one sweep each), so mixed colors blend instead of splitting.
func _sources(w: int, h: int, cols: int, solid_at: PackedByteArray) -> Array:
	var groups: Dictionary[Vector4, Array] = {}  # (r, g, b, radius) -> tiles
	for k in objects.size():
		var co := objects[k]
		if co.is_empty():
			continue
		var base := Vector2i((k % cols) * SIZE, (k / cols) * SIZE)
		for li in co.size():
			var id := co[li]
			if id > 0 and id * 4 + 3 < emitters.size() and emitters[id * 4 + 3] > 0.0:
				var key := Vector4(emitters[id * 4], emitters[id * 4 + 1], emitters[id * 4 + 2], emitters[id * 4 + 3])
				if not groups.has(key):
					groups[key] = []
				groups[key].append([base + Vector2i(li % SIZE, li / SIZE), 1.0])
	if groups.is_empty():
		return []
	# (Packed arrays are values: fill local ones, then hand them out.)
	var r := PackedFloat32Array()
	var g := PackedFloat32Array()
	var b2 := PackedFloat32Array()
	r.resize(w * h)
	g.resize(w * h)
	b2.resize(w * h)
	var mult := PackedFloat32Array()
	mult.resize(w * h)
	for key: Vector4 in groups:
		var air := pow(0.1, 1.0 / maxf(key.w, 1.0))
		var solid_m := pow(air, source_solid_factor)
		for i in w * h:
			mult[i] = solid_m if solid_at[i] == 1 else air
		var v := PackedFloat32Array()
		v.resize(w * h)
		for e: Array in groups[key]:
			var t: Vector2i = e[0]
			v[t.y * w + t.x] = maxf(v[t.y * w + t.x], float(e[1]))
		_sweep(v, mult, w, h)
		for i in w * h:
			var bright := v[i]
			if bright <= 0.01:
				continue
			bright = pow(bright, source_curve)
			r[i] += bright * key.x
			g[i] += bright * key.y
			b2[i] += bright * key.z
	return [r, g, b2]


## Two-pass multiplicative sweep (like the sky light), twice.
func _sweep(v: PackedFloat32Array, mult: PackedFloat32Array, w: int, h: int) -> void:
	for _round in 2:
		for y in h:
			var row := y * w
			for x in w:
				var i := row + x
				var m := mult[i]
				var best := v[i]
				if x > 0:
					best = maxf(best, v[i - 1] * m)
				if y > 0:
					best = maxf(best, v[i - w] * m)
				v[i] = best
		for y in range(h - 1, -1, -1):
			var row := y * w
			for x in range(w - 1, -1, -1):
				var i := row + x
				var m := mult[i]
				var best := v[i]
				if x < w - 1:
					best = maxf(best, v[i + 1] * m)
				if y < h - 1:
					best = maxf(best, v[i + w] * m)
				v[i] = best


## Moving lights, spread over a window of the map (the GDScript reference for
## LightStep.dynamic, Phase 99c; see it for the inputs). Returns RGB8 bytes.
static func spread_dynamic(inputs: Dictionary) -> PackedByteArray:
	var win: Rect2i = inputs["window"]
	var map: Vector2i = inputs["map_size"]
	var solid: PackedByteArray = inputs["solid"]
	var factor: float = inputs["source_solid_factor"]
	var curve: float = inputs["source_curve"]
	var w := win.size.x
	var h := win.size.y
	var out := PackedByteArray()
	if w <= 0 or h <= 0:
		return out
	var acc := PackedFloat32Array()
	acc.resize(w * h * 3)
	var have_solid := solid.size() == map.x * map.y
	for l: Array in inputs["lights"]:
		if l.size() < 4:
			continue
		var pos: Vector2 = l[0]
		var radius := maxf(float(l[1]), 1.0)
		var c: Color = l[2]
		var strength := float(l[3])
		var seeds: Array = l[4] if l.size() > 4 else []
		if strength <= 0.0:
			continue
		var air := pow(0.1, 1.0 / radius)
		var solid_m := pow(air, factor)
		var reach := int(ceil(radius * maxf(log(strength / 0.01) / log(10.0), 0.0))) + 1
		var cx := floori(pos.x) - win.position.x
		var cy := floori(pos.y) - win.position.y
		var x0 := cx - reach
		var x1 := cx + reach
		var y0 := cy - reach
		var y1 := cy + reach
		for st: Vector2i in seeds:
			x0 = mini(x0, st.x - win.position.x - reach)
			x1 = maxi(x1, st.x - win.position.x + reach)
			y0 = mini(y0, st.y - win.position.y - reach)
			y1 = maxi(y1, st.y - win.position.y + reach)
		x0 = maxi(x0, 0)
		y0 = maxi(y0, 0)
		x1 = mini(x1, w - 1)
		y1 = mini(y1, h - 1)
		if x0 > x1 or y0 > y1:
			continue
		var bw := x1 - x0 + 1
		var bh := y1 - y0 + 1
		var v := PackedFloat32Array()
		v.resize(bw * bh)
		var mult := PackedFloat32Array()
		mult.resize(bw * bh)
		for y in bh:
			for x in bw:
				var mx := win.position.x + x0 + x
				var my := win.position.y + y0 + y
				var is_solid := mx < 0 or my < 0 or mx >= map.x or my >= map.y or not have_solid or solid[my * map.x + mx] != 0
				mult[y * bw + x] = solid_m if is_solid else air
		if not seeds.is_empty():
			for st: Vector2i in seeds:
				var bx := st.x - win.position.x - x0
				var by := st.y - win.position.y - y0
				if bx >= 0 and by >= 0 and bx < bw and by < bh:
					v[by * bw + bx] = maxf(v[by * bw + bx], strength)
		else:
			var ax := pos.x - 0.5 - win.position.x
			var ay := pos.y - 0.5 - win.position.y
			var tx := floori(ax)
			var ty := floori(ay)
			var fx := ax - tx
			var fy := ay - ty
			for dy in 2:
				for dx in 2:
					var wx := fx if dx == 1 else 1.0 - fx
					var wy := fy if dy == 1 else 1.0 - fy
					var weight := pow(wx * wy, 0.35) if wx * wy > 0.0 else 0.0
					if weight > 0.01:
						var bx := tx + dx - x0
						var by := ty + dy - y0
						if bx >= 0 and by >= 0 and bx < bw and by < bh:
							v[by * bw + bx] = maxf(v[by * bw + bx], weight * strength)
		_sweep_static(v, mult, bw, bh)
		for y in bh:
			for x in bw:
				var bright := v[y * bw + x]
				if bright <= 0.01:
					continue
				bright = pow(minf(bright, 1.0), curve) * maxf(bright, 1.0)
				var i := ((y0 + y) * w + x0 + x) * 3
				acc[i] += bright * c.r
				acc[i + 1] += bright * c.g
				acc[i + 2] += bright * c.b
	out.resize(w * h * 3)
	for i in w * h * 3:
		out[i] = int(clampf(acc[i], 0.0, 1.0) * 255.0 + 0.5)
	return out


static func _sweep_static(v: PackedFloat32Array, mult: PackedFloat32Array, w: int, h: int) -> void:
	for _round in 2:
		for y in h:
			var row := y * w
			for x in w:
				var i := row + x
				var m := mult[i]
				var best := v[i]
				if x > 0:
					best = maxf(best, v[i - 1] * m)
				if y > 0:
					best = maxf(best, v[i - w] * m)
				v[i] = best
		for y in range(h - 1, -1, -1):
			var row := y * w
			for x in range(w - 1, -1, -1):
				var i := row + x
				var m := mult[i]
				var best := v[i]
				if x < w - 1:
					best = maxf(best, v[i + 1] * m)
				if y < h - 1:
					best = maxf(best, v[i + w] * m)
				v[i] = best
