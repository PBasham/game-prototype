class_name WorldInfo
extends RefCounted
## What a world is (name, generator kind, seed, size) and where it's saved. The menu
## builds one, Game.start_world() hands it to the World scene, WorldSave stores it at the
## top of the world file.

var name := "World"
## Generator kind (WorldGenerator.KINDS): &"forest" for real worlds, &"course" for the
## dev test course.
var kind: StringName = &"forest"
var seed := 0
var size: WorldData.Size = WorldData.Size.SMALL
## Not saved when true (the test course, DevCli runs).
var temporary := false
var created_unix := 0
var last_played_unix := 0
## Save file (user://worlds/<name>.gpworld); empty for temporary worlds.
var path := ""

## World options (chosen on the New World page).
## What happens to your items when you die.
## What dying costs (world option): BAG = your inventory goes in a magic bag; KEEP =
## nothing; BACKPACK = only the items outside the hotbar; ALL = the inventory and the
## armor and accessories you wear (not the book or conduit); PERMADEATH = like ALL, and
## the character becomes a ghost that can't be played again (it isn't deleted).
enum DeathDrop { BAG, KEEP, BACKPACK, ALL, PERMADEATH }
## Hunger drains (off: the hunger bar stays full).
var hunger := true
## Thirst drains (off: the thirst bar stays full).
var thirst := true
var death_drop := DeathDrop.BAG


static func create(world_name: String, world_size: WorldData.Size, world_seed: int) -> WorldInfo:
	var info := WorldInfo.new()
	info.name = world_name
	info.size = world_size
	info.seed = world_seed
	info.created_unix = int(Time.get_unix_time_from_system())
	return info


## The dev-only movement test course. Fixed seed, never saved.
static func test_course() -> WorldInfo:
	var info := WorldInfo.create("Test Course", WorldData.Size.SMALL, 1337)
	info.kind = &"course"
	info.temporary = true
	return info


## Phase 104: the dev-only water test world (rigs sealed by plugs). Never saved; the
## seed varies the rigs a little (random when -1).
static func water_test(world_seed: int = -1) -> WorldInfo:
	var info := WorldInfo.create("Water Test", WorldData.Size.TINY, world_seed if world_seed >= 0 else randi() & 0x7fffffff)
	info.kind = &"water_test"
	info.temporary = true
	return info


## Phase 114: the prologue (scenes/prologue/prologue.tscn), a new character's first
## scene. Never saved; no hunger or thirst there.
static func prologue() -> WorldInfo:
	var info := WorldInfo.create("Prologue", WorldData.Size.TINY, 1)
	info.kind = &"prologue"
	info.temporary = true
	info.hunger = false
	info.thirst = false
	return info


## A seed from text: numbers are used as is, anything else is hashed, empty is random.
static func seed_from_text(text: String) -> int:
	text = text.strip_edges()
	if text.is_empty():
		return randi() & 0x7fffffff
	if text.is_valid_int():
		return absi(text.to_int()) & 0x7fffffff
	return text.hash() & 0x7fffffff


func dimensions() -> Vector2i:
	return WorldData.SIZES[size]


func size_name() -> String:
	return String(WorldData.Size.keys()[size]).capitalize()


func to_dict() -> Dictionary:
	return {
		"name": name, "kind": String(kind), "seed": seed,
		"size": String(WorldData.Size.keys()[size]),
		"created": created_unix, "last_played": last_played_unix,
		"hunger": hunger, "thirst": thirst, "death_drop": String(DeathDrop.keys()[death_drop]),
	}


static func from_dict(d: Dictionary) -> WorldInfo:
	var info := WorldInfo.new()
	info.name = str(d.get("name", "World"))
	info.kind = StringName(str(d.get("kind", "forest")))
	info.seed = int(d.get("seed", 0))
	info.size = WorldData.Size.get(str(d.get("size", "SMALL")), WorldData.Size.SMALL)
	info.created_unix = int(d.get("created", 0))
	info.last_played_unix = int(d.get("last_played", 0))
	info.hunger = bool(d.get("hunger", true))
	info.thirst = bool(d.get("thirst", true))
	info.death_drop = DeathDrop.get(str(d.get("death_drop", "BAG")), DeathDrop.BAG)
	return info
