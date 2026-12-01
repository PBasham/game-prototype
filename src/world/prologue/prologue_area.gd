@tool
class_name PrologueArea
extends Node2D
## Phase 114: a box in the prologue scene, in its "Areas" node: what happens in a part of
## the map. Drag it to place it (snaps to tiles); `size` is in tiles.
##   BREAKABLE: blocks, walls and trees here can be broken (everything else is protected).
##   CHECKPOINT: walking in moves your respawn point here.
##   JOURNAL: walking in writes the journal entry `entry` (data/journal) once.
##   TRIGGER: walking in fires `entry` as a named event (Phase 115 beats listen for it).

enum Kind { BREAKABLE, CHECKPOINT, JOURNAL, TRIGGER }

const COLORS: Array[Color] = [Color(1.0, 0.55, 0.1, 0.3), Color(0.2, 0.9, 0.3, 0.3),
	Color(0.4, 0.6, 1.0, 0.3), Color(0.9, 0.3, 0.9, 0.3)]

@export var kind := Kind.BREAKABLE:
	set(v):
		kind = v
		queue_redraw()
@export var size := Vector2i(4, 4):
	set(v):
		size = Vector2i(maxi(v.x, 1), maxi(v.y, 1))
		queue_redraw()
## JOURNAL: a journal entry id; TRIGGER: an event name.
@export var entry: StringName = &""


## The tiles it covers in the scene.
func rect() -> Rect2i:
	return Rect2i(Vector2i(floori(position.x / 8.0), floori(position.y / 8.0)), size)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var snapped := (position / 8.0).floor() * 8.0
		if snapped != position:
			position = snapped


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := Rect2(Vector2.ZERO, Vector2(size) * 8.0)
	draw_rect(r, COLORS[kind])
	draw_rect(r, Color(COLORS[kind], 0.9), false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(2, 9), "%s %s" % [Kind.keys()[kind].to_lower(), entry],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
