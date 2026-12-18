extends GutTest
## Phase 97b: a saved (changed) chunk keeps the generator's water marks, so its ponds and
## sea come back after a reload when its water was never loaded, and the sea stays endless.


func test_a_saved_chunk_with_marks_goes_to_the_water_layer() -> void:
	var data := WorldData.new(256, 256)
	var c := ChunkData.new(Vector2i(1, 2))
	c.water.resize(ChunkData.AREA)
	c.water[5] = 1
	c.modified = true
	data.saved[c.coord] = c
	var got := data.get_chunk(c.coord)
	assert_eq(got, c)
	assert_has(data.fresh_water, c, "queued for the water layer")


func test_a_saved_chunk_without_water_isnt_queued() -> void:
	var data := WorldData.new(256, 256)
	var c := ChunkData.new(Vector2i(1, 2))
	c.modified = true
	data.saved[c.coord] = c
	data.get_chunk(c.coord)
	assert_eq(data.fresh_water.size(), 0)
