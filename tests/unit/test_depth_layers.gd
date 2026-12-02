extends GutTest
## Phase 117: depth layers from sea level (Terraria): Sky, Surface, Underground, Caverns.

var g: ForestGenerator


func before_all() -> void:
	g = ForestGenerator.new(TileTypes.new(&"tiles"), TileTypes.new(&"walls"), 2048, 1024, 42)


func test_layers_from_sea_level() -> void:
	var sea := g.level_row()
	var s := g.settings
	assert_eq(sea, g._sea)
	assert_eq(g.depth_layer(sea - s.sky_above_sea - 1), WorldGenerator.LAYER_SKY)
	assert_eq(g.depth_layer(sea), WorldGenerator.LAYER_SURFACE)
	assert_eq(g.depth_layer(sea + s.underground_below_sea - 1), WorldGenerator.LAYER_SURFACE)
	assert_eq(g.depth_layer(sea + s.underground_below_sea), WorldGenerator.LAYER_UNDERGROUND)
	assert_eq(g.depth_layer(sea + s.caverns_below_sea), WorldGenerator.LAYER_CAVERNS)
	assert_eq(g.depth_text(sea + 74), "Caverns, 74 below")
	assert_eq(g.depth_text(sea - 10), "Surface, 10 above")
	assert_eq(g.depth_text(sea), "Surface, sea level")


func test_spawn_is_on_the_surface_layer() -> void:
	assert_eq(g.depth_layer(g.spawn_tile().y), WorldGenerator.LAYER_SURFACE)


func test_worlds_without_layers() -> void:
	var base := WorldGenerator.new(TileTypes.new(&"tiles"), TileTypes.new(&"walls"), 256, 256, 1)
	assert_eq(base.depth_layer(200), WorldGenerator.LAYER_SURFACE)
	assert_eq(base.depth_text(200), "Surface")


func test_backdrops_exist() -> void:
	for f in ["underground.png", "caverns.png"]:
		assert_true(ResourceLoader.exists(Backdrop.DIR.path_join(f)), f)
