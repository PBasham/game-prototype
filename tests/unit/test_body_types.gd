extends GutTest
## Phase character-type-2: body types (masculine, feminine), per-hairstyle offsets, and
## armor fitted to each body.

const TEST_NAME := "gut test body type"

var palette: CharacterPalette


func before_all() -> void:
	palette = load("res://assets/sprites/scholar_palette.tres") as CharacterPalette


func after_each() -> void:
	if CharacterData.exists(TEST_NAME):
		CharacterData.delete(TEST_NAME)


func _doll() -> PaperDoll:
	var d := PaperDoll.new()
	add_child_autofree(d)
	d.setup(DollRig.load_from(BodyTypes.sheet(BodyTypes.DEFAULT)), palette)
	return d


func test_every_body_has_a_sheet_with_the_same_parts() -> void:
	var base := DollRig.load_from(BodyTypes.sheet(BodyTypes.DEFAULT))
	for b in BodyTypes.ids():
		var r := DollRig.load_from(BodyTypes.sheet(b))
		assert_eq(r.part_names, base.part_names, "%s has the same layers" % b)
		assert_true(r.has_tag(&"legs", &"Jog"), "%s has Jog" % b)
		for v in ["@x2n", "@x2s", "@x4s", "@x4ns"]:
			assert_true(FileAccess.file_exists(BodyTypes.sheet(b) + v + ".json"), "%s%s exists" % [b, v])


func test_body_saves_and_unknown_bodies_are_masculine() -> void:
	var c := CharacterData.create(TEST_NAME)
	assert_eq(c.body, BodyTypes.DEFAULT, "new characters start on the default body")
	c.body = &"feminine"
	assert_eq(c.save(), OK)
	var back := CharacterData.load_file(SaveManager.character_path(TEST_NAME))
	assert_eq(back.body, &"feminine")
	assert_eq(back.make_look().body, &"feminine")
	assert_eq(BodyTypes.valid(&""), BodyTypes.DEFAULT, "saves from before body types load as masculine")
	assert_eq(BodyTypes.valid(&"nope"), BodyTypes.DEFAULT)


func test_doll_switches_sheets_with_the_look() -> void:
	var d := _doll()
	assert_eq(d.body, BodyTypes.DEFAULT)
	var look := CharacterLook.new()
	look.body = &"feminine"
	d.look = look
	assert_eq(d.body, &"feminine")
	assert_eq(d.rig.sheet_path, BodyTypes.sheet(&"feminine"))
	assert_eq(d.look, look, "the look survives the switch")
	var back := CharacterLook.new()
	d.look = back
	assert_eq(d.rig.sheet_path, BodyTypes.sheet(BodyTypes.DEFAULT))


func test_armor_is_fitted_per_body() -> void:
	var chest := ItemData.find(&"copper_chestplate")
	assert_not_null(chest)
	var tex: Texture2D = chest.wear["Torso"]
	assert_eq(PaperDoll.fitted_overlay(tex, BodyTypes.DEFAULT), tex, "masculine wears the plain overlay")
	var fitted := PaperDoll.fitted_overlay(tex, &"feminine")
	assert_ne(fitted, tex)
	assert_true(fitted.resource_path.ends_with("_f.png"))
	var d := _doll()
	var look := CharacterLook.new()
	look.body = &"feminine"
	d.look = look
	d.wear([chest] as Array[ItemData])
	d.look = CharacterLook.new()  # back to masculine: still dressed
	assert_eq(d.body, BodyTypes.DEFAULT)
	assert_false(d._overlay_tex.is_empty(), "armor stays on across a body switch")


func test_every_hairstyle_loads_with_its_offset() -> void:
	var styles := CharacterData.hairstyles()
	for s in [&"short", &"buzz", &"side_part", &"spiky", &"shaggy", &"curly", &"bob", &"long",
			&"ponytail", &"bun", &"braid"]:
		assert_has(styles, s)
		assert_not_null(CharacterData.hair_texture(s), "%s loads" % s)
	assert_eq(CharacterData.hair_offset(&"short"), CharacterData.DEFAULT_HAIR_OFFSET)
	assert_eq(CharacterData.hair_offset(&"long"), Vector2(-6, -2), "long hair starts behind the head")
	var c := CharacterData.create(TEST_NAME)
	c.hairstyle = &"ponytail"
	assert_eq(c.make_look().hair_offset, Vector2(-6, -2))
