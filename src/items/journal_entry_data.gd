class_name JournalEntryData
extends GameData
## Phase 113: one line of the character's journal, their own thought, written once per
## character when its trigger happens (src/world/journal.gd lists the triggers). Patrick
## edits the words in data/journal/.

## What makes it appear: woke, dusk, hungry, thirsty, found_water, night, morning, or
## area (Phase 114: only a prologue JOURNAL area writes it).
@export var trigger: StringName
## The thought, short enough for one line of the journal page.
@export_multiline var text: String
## When several share a trigger, lower goes first.
@export var order := 0
## Only written while hunger or thirst drains (it talks about food and water).
@export var needs_survival := false


func validate() -> PackedStringArray:
	var problems := super()
	if trigger == &"":
		problems.append("%s has no trigger" % id)
	if text.strip_edges() == "":
		problems.append("%s has no text" % id)
	return problems
