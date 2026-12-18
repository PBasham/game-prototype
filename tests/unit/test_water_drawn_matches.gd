extends GutTest
## Phase 106b: what's drawn (the C++ step's picture data) matches the water that's there,
## after digging under and beside water (Patrick saw water undrawn in a room it flooded,
## and drawn where it had drained).

const WORLD_SCENE := preload("res://scenes/world/world.tscn")

var w: World


func before_each() -> void:
	Game.world_info = WorldInfo.water_test(4242)
	Game.character = null
	w = WORLD_SCENE.instantiate() as World
	add_child(w)
	await wait_physics_frames(3)


func after_each() -> void:
	w.queue_free()
	await wait_physics_frames(2)
	Game.world_info = null


func _lake() -> Rect2i:
	for s: Array in (w.generator as WaterTestGenerator).shapes:
		if s[1] == &"fresh":
			return s[0]
	return Rect2i()


## Tiles in `area` whose drawn water disagrees with the water there.
func _mismatches(area: Rect2i) -> Array[String]:
	var v := w.voxels
	var out: Array[String] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var t := Vector2i(x, y)
			# What's on screen: the water view's uploaded picture (not the C++ data).
			var r := Vector2i(x / WaterView.REGION, y / WaterView.REGION)
			var entry: Array = v.water_view._regions.get(r, [])
			var kind := 0
			if not entry.is_empty():
				var img := entry[0] as Image
				kind = img.get_pixel(x - r.x * WaterView.REGION, y - r.y * WaterView.REGION).r8 & 3
			var wet := v.water.has(t)
			if wet and kind != 1 and kind != 2:
				out.append("%s has %d water, drawn kind %d" % [t, v.water_units(t), kind])
			elif not wet and (kind == 1 or kind == 2):
				out.append("%s dry, drawn as water (kind %d)" % [t, kind])
	return out


func _settle(frames: int) -> void:
	await wait_physics_frames(frames)


func test_a_room_dug_under_a_lake_is_drawn_full() -> void:
	if w.voxels._water_native == null:
		pending("native library missing")
		return
	var lake := _lake()
	w.teleport_player(w.tile_to_world(Vector2i(lake.get_center().x, lake.end.y + 4)))
	await _settle(20)
	# A room under the lake's floor, then a hole up into the lake.
	var room := Rect2i(lake.position.x + 4, lake.end.y + 2, 16, 8)
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			w.request_set_block(Vector2i(x, y), 0)
	await _settle(5)
	var hole_x := room.get_center().x
	for y in range(lake.end.y, room.position.y):
		w.request_set_block(Vector2i(hole_x, y), 0)
	await _settle(400)
	var area := Rect2i(lake.position.x - 2, lake.position.y - 2, lake.size.x + 4, room.end.y - lake.position.y + 4)
	var bad := _mismatches(area)
	assert_eq(bad.size(), 0, "drawn water matches the water: " + ", ".join(bad.slice(0, 8)))


func test_mining_beside_a_lake_is_drawn() -> void:
	if w.voxels._water_native == null:
		pending("native library missing")
		return
	var lake := _lake()
	w.teleport_player(w.tile_to_world(Vector2i(lake.position.x - 6, lake.end.y - 2)))
	await _settle(20)
	for y in range(lake.end.y - 6, lake.end.y):
		for x in range(lake.position.x - 10, lake.position.x):
			w.request_set_block(Vector2i(x, y), 0)
	await _settle(400)
	var area := Rect2i(lake.position.x - 14, lake.position.y - 2, lake.size.x + 16, lake.size.y + 4)
	var bad := _mismatches(area)
	assert_eq(bad.size(), 0, "drawn water matches the water: " + ", ".join(bad.slice(0, 8)))
