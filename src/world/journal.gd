class_name Journal
extends Node
## Phase 113: the journal, the character's own thoughts as gentle nudges. Watches for
## each trigger and writes the data/journal entries for it (each once per character);
## the HUD shows a new line as a note at the top of the screen (Settings
## "gameplay"/"journal_notes"), and the Catalog's Journal tab (O) keeps them all.
## Triggers: woke (a new character's first moments), found_water (fresh water close by),
## hungry / thirsty (under half), dusk (evening coming), night, morning (after a night).

## A new line was written (text): the HUD shows it.
signal written(text: String)

## Seconds between checks.
@export var check_seconds := 0.5
## Fresh water this close (tiles) counts as found.
@export var water_tiles := 8
## Hunger or thirst under this share writes hungry / thirsty.
@export_range(0.0, 1.0) var needs_below := 0.5
## Hours before sunset that count as dusk.
@export var dusk_hours := 1.5

var world: World
var _wait := 1.0
var _woke := false


## The character just woke up for the first time (World: a new character's first world).
func wake() -> void:
	_woke = true
	_wait = 1.5  # a moment to look around first


func _process(delta: float) -> void:
	if world == null or world.player == null or world.character == null or world.player.dead:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = check_seconds
	if _woke:
		_woke = false
		fire(&"woke")
	var p := world.player
	if p.hunger_on and p.hunger < p.max_hunger * needs_below:
		fire(&"hungry")
	if p.thirst_on and p.thirst < p.max_thirst * needs_below:
		fire(&"thirsty")
	if _water_near():
		fire(&"found_water")
	var clock := world.clock
	if clock:
		if clock.is_night():
			fire(&"night")
		else:
			if clock.hour() >= clock.sunset_hour - dusk_hours:
				fire(&"dusk")
			if world.character.journal_seen.has(&"night") and clock.hour() < clock.sunrise_hour + 3.0:
				fire(&"morning")


## Writes every entry for `trigger` not written yet. Returns how many were written.
func fire(trigger: StringName) -> int:
	var c := world.character
	var survival := world.player != null and (world.player.hunger_on or world.player.thirst_on)
	var entries: Array[JournalEntryData] = []
	for d: GameData in Registry.get_all(&"journal"):
		var e := d as JournalEntryData
		if e and e.trigger == trigger and not c.journal_seen.has(e.id) and (survival or not e.needs_survival):
			entries.append(e)
	entries.sort_custom(func(a: JournalEntryData, b: JournalEntryData) -> bool: return a.order < b.order)
	var stamp := world.clock.label() if world.clock else ""
	for e in entries:
		if c.write_journal(e.id, e.text, stamp):
			written.emit(e.text)
	return entries.size()


## Writes one entry by id (Phase 114: the prologue's JOURNAL areas). False if unknown or
## already written.
func write_entry(id: StringName) -> bool:
	var e := Registry.get_def(&"journal", id) as JournalEntryData
	if e == null:
		push_warning("Journal: no entry %s" % id)
		return false
	if not world.character.write_journal(e.id, e.text, world.clock.label() if world.clock else ""):
		return false
	written.emit(e.text)
	return true


func _water_near() -> bool:
	if world.character.journal_seen.has(&"found_water") or world.voxels == null:
		return false
	var at := world.world_to_tile(world.player.global_position)
	for y in range(-water_tiles, water_tiles + 1):
		for x in range(-water_tiles, water_tiles + 1):
			var packed: int = world.voxels.water.get(world.wrap_tile(at + Vector2i(x, y)), 0)
			if VoxelLayer._fresh(packed) >= VoxelLayer.UNIT * 4:
				return true
	return false
