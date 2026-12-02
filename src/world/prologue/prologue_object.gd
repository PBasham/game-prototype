@tool
class_name PrologueObject
extends Node2D
## Phase 114: a piece placed in the prologue scene (scenes/prologue/prologue.tscn), in its
## "Objects" node. Drag it in the editor: its position snaps to the tile grid, and it
## stands with its bottom-left tile at the node (the anchor, like all furniture).
## `object` is an id from data/objects (workbench, spell_weaving_table, crate...), or
## "tree" for a pine tree growing from the ground at this column.

@export var object: StringName = &"crate":
	set(v):
		object = v
		_def = null
		queue_redraw()
## Furniture that can face either way faces left.
@export var facing_left := false:
	set(v):
		facing_left = v
		queue_redraw()

var _def: ObjectDef


## The tile it stands on in the scene (its bottom-left tile).
func tile() -> Vector2i:
	return Vector2i(floori(position.x / 8.0), floori(position.y / 8.0))


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var on_grid := (position / 8.0).floor() * 8.0
		if on_grid != position:
			position = on_grid


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	if object == &"tree":
		draw_rect(Rect2(0, -48, 8, 56), Color(0.35, 0.22, 0.1, 0.8))
		draw_circle(Vector2(4, -52), 14.0, Color(0.2, 0.5, 0.2, 0.8))
		return
	if _def == null:
		var path := "res://data/objects/%s.tres" % object
		_def = load(path) as ObjectDef if ResourceLoader.exists(path) else null
	if _def == null or _def.frames == null:
		draw_rect(Rect2(0, 0, 8, 8), Color(1, 0, 0, 0.6))
		return
	var w := maxi(_def.width_tiles, 1) if _def.style == ObjectDef.Style.FURNITURE else 1
	var h := maxi(_def.height_tiles, 1)
	var d := maxi(_def.detail, 1)
	var m := _def.overdraw_px
	var src := Rect2(_def.frame * (w * 8 + 2 * m) * d, 0, (w * 8 + 2 * m) * d, (h * 8 + 2 * m) * d)
	var dst := Rect2(0, -(h - 1) * 8, w * 8, h * 8).grow(m)
	if facing_left:
		draw_set_transform(Vector2(w * 8, 0), 0.0, Vector2(-1, 1))
	draw_texture_rect_region(_def.frames, dst, src)
