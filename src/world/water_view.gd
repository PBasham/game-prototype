class_name WaterView
extends Node2D
## Phase 97e: draws the water every frame on the GPU (water.gdshader), like Terraria: each
## tile's water is a few bytes in a small data texture per region of 16x16 tiles, so a
## change is two pixels, not a redrawn picture, and the ocean costs no more than a pond.
## VoxelLayer encodes tiles (VoxelLayer._encode_water) and calls set_tile; sand stays in
## VoxelLayer's own pictures.

const REGION := 16

var layer: VoxelLayer
## Phase 106: the C++ WaterStep keeps the data (and draws the water step's changes into
## it); this view only uploads the regions it changed. Null: kept here (no native code).
var native: RefCounted
## Region -> [Image 32x16, ImageTexture or null].
var _regions: Dictionary[Vector2i, Array] = {}
var _dirty: Dictionary[Vector2i, bool] = {}


func _init() -> void:
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = load("res://src/world/water.gdshader")
	show_behind_parent = true  # sand cells are drawn over the water in their tile


## Colors and see-through, from the water materials (VoxelLayer calls this on setup).
func set_look(fresh: Color, salt: Color, alpha: float) -> void:
	var m := material as ShaderMaterial
	m.set_shader_parameter("fresh_color", fresh)
	m.set_shader_parameter("salt_color", salt)
	m.set_shader_parameter("alpha", alpha)


## A tile's two data pixels (d1, d2 as in water.gdshader). Color(0, 0, 0, 0) for both clears it.
func set_tile(t: Vector2i, d1: Color, d2: Color) -> void:
	if native:
		native.call("paint_set", t, d1, d2)
		return
	var r := Vector2i(t.x / REGION, t.y / REGION)
	var entry: Array = _regions.get(r, [])
	if entry.is_empty():
		if d1.r8 == 0:
			return  # no water, no region: nothing to clear
		entry = [Image.create_empty(REGION * 2, REGION, false, Image.FORMAT_RGBA8), null]
		_regions[r] = entry
	var img := entry[0] as Image
	var lx := t.x - r.x * REGION
	var ly := t.y - r.y * REGION
	img.set_pixel(lx, ly, d1)
	img.set_pixel(lx + REGION, ly, d2)
	_dirty[r] = true


## Forgets the regions of a chunk (its water was dropped far from the player).
func drop_area(tiles_rect: Rect2i) -> void:
	if native:
		native.call("paint_drop", tiles_rect)
	for ry in range(tiles_rect.position.y / REGION, (tiles_rect.end.y - 1) / REGION + 1):
		for rx in range(tiles_rect.position.x / REGION, (tiles_rect.end.x - 1) / REGION + 1):
			_regions.erase(Vector2i(rx, ry))
			_dirty.erase(Vector2i(rx, ry))


func clear() -> void:
	if native:
		native.call("paint_clear")
	_regions.clear()
	_dirty.clear()


## Sends the changed regions to the GPU (a 2 KB texture each).
func flush() -> void:
	if native:
		var dirty: Dictionary = native.call("paint_take_dirty")
		for r: Vector2i in dirty:
			var img := Image.create_from_data(REGION * 2, REGION, false, Image.FORMAT_RGBA8, dirty[r])
			var entry: Array = _regions.get(r, [])
			if entry.is_empty() or entry[1] == null:
				_regions[r] = [img, ImageTexture.create_from_image(img)]
			else:
				entry[0] = img
				(entry[1] as ImageTexture).update(img)
		if not dirty.is_empty():
			queue_redraw()
		return
	for r: Vector2i in _dirty:
		var entry: Array = _regions.get(r, [])
		if entry.is_empty():
			continue
		if entry[1] == null:
			entry[1] = ImageTexture.create_from_image(entry[0] as Image)
		else:
			(entry[1] as ImageTexture).update(entry[0] as Image)
	_dirty.clear()
	queue_redraw()


func region_count() -> int:
	return _regions.size()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if layer == null or layer.world == null:
		return
	var view := layer.view_tiles()
	var cull := view.size.x > 0
	var vr := Rect2(view.position * World.TILE, view.size * World.TILE).grow(REGION * World.TILE)
	var src := Rect2(0, 0, REGION, REGION)
	for r: Vector2i in _regions:
		var entry: Array = _regions[r]
		if entry[1] == null:
			continue
		var x := layer.world.near_player_x(r.x * REGION * World.TILE)
		var rect := Rect2(x, r.y * REGION * World.TILE, REGION * World.TILE, REGION * World.TILE)
		if cull and not vr.intersects(rect):
			continue
		draw_texture_rect_region(entry[1] as Texture2D, rect, src)
