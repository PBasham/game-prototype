class_name Prologue
extends Node
## Phase 114: the prologue running in its world (WorldInfo.prologue(), the PrologueGenerator).
## Places the scene's furniture, keeps everything protected but the BREAKABLE areas, moves
## your respawn point at CHECKPOINT areas, writes JOURNAL areas' entries, and announces
## TRIGGER areas (`triggered`). Time stands still at `hour`, hunger and thirst don't
## drain, no enemies spawn on their own. World.prologue points here.

## A TRIGGER area was entered (its entry name). Phase 115's beats listen.
signal triggered(event: StringName)

## The time of day the prologue stays at.
@export var hour := 9.0

var world: World
var gen: PrologueGenerator
## World tile rects (from the map's areas, moved to the world).
var breakable: Array[Rect2i] = []
## [kind, world rect, entry, done]
var _areas: Array[Array] = []
## Where you come back after dying (feet), or Vector2.INF for the start.
var checkpoint := Vector2.INF
## Phase 114b, F6: where the player stood when the prologue was rebuilt (they come back
## there), or Vector2.INF.
static var reload_at := Vector2.INF


## A character to try the prologue with (main menu Dev button, console): a new
## character's kit, not the dev kit. Never saved.
static func test_character() -> CharacterData:
	var c := CharacterData.create(CharacterData.DEFAULT_NAME)
	c.temporary = true
	return c


## Phase 114b, dev (F6): restarts the prologue from the scene as saved now, with the
## player back where they stand. For editing scenes/prologue/prologue.tscn while playing.
func reload() -> void:
	reload_at = world.player.global_position
	Game.start_world.call_deferred(WorldInfo.prologue(), world.character)


func setup(w: World, g: PrologueGenerator) -> void:
	world = w
	gen = g
	for a: Array in g.map.areas:
		var r := Rect2i((a[1] as Rect2i).position + PrologueGenerator.ORIGIN, (a[1] as Rect2i).size)
		if a[0] == PrologueArea.Kind.BREAKABLE:
			breakable.append(r)
		else:
			_areas.append([a[0], r, a[2], false])


## After the world is up: furniture into place, the clock stopped, no wild enemies.
func start() -> void:
	for o: Array in gen.map.objects:
		if o[0] == &"tree":
			continue
		var id := world.objects.index_of(o[0])
		var at: Vector2i = (o[1] as Vector2i) + PrologueGenerator.ORIGIN
		if id <= 0:
			push_warning("Prologue: no object %s (at %s)" % [o[0], o[1]])
		elif not world.request_place_object(at, id, o[2]):
			push_warning("Prologue: %s doesn't fit at %s (scene tile %s)" % [o[0], at, o[1]])
	if world.clock:
		world.clock.set_hour(hour)
		world.clock.speed = 0.0
	if world.spawner:
		world.spawner.peaceful = true
	if reload_at.is_finite():
		world.renderer.load_all_now(reload_at)
		world.teleport_player(reload_at)
		reload_at = Vector2.INF
		EventBus.debug_message.emit("Prologue rebuilt from the saved scene")


## True where the player may not break, place or reshape anything (outside every
## BREAKABLE area).
func locked(tile: Vector2i) -> bool:
	tile = world.wrap_tile(tile)
	for r in breakable:
		if r.has_point(tile):
			return false
	return true


func _physics_process(_delta: float) -> void:
	if world == null or world.player == null or world.player.dead:
		return
	var feet := world.player.global_position
	var at := world.world_to_tile(feet - Vector2(0, 2))
	for a: Array in _areas:
		if not (a[1] as Rect2i).has_point(at):
			continue
		match a[0]:
			PrologueArea.Kind.CHECKPOINT:
				var r: Rect2i = a[1]
				# Standing on the floor under the box's bottom row, in its middle.
				var spot := world.tile_to_world(Vector2i(r.get_center().x, r.end.y)) + Vector2(World.TILE * 0.5, 0)
				if spot != checkpoint:
					checkpoint = spot
					EventBus.debug_message.emit("Checkpoint")
			PrologueArea.Kind.JOURNAL:
				if not a[3] and world.journal:
					a[3] = true
					world.journal.write_entry(a[2])
			PrologueArea.Kind.TRIGGER:
				if not a[3]:
					a[3] = true
					triggered.emit(a[2])
