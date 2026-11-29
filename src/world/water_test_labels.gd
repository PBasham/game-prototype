class_name WaterTestLabels
extends Node2D
## Phase 104: names over the Water Test World's rigs (dev only), from
## WaterTestGenerator.labels.

var world: World
var labels: Array[Array] = []


func _ready() -> void:
	z_index = 60


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	var font := ThemeDB.fallback_font
	for l: Array in labels:
		var t: Vector2i = l[0]
		var text: String = l[1]
		var at := Vector2(world.near_player_x(t.x * World.TILE), t.y * World.TILE)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string_outline(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color(0, 0, 0, 0.8))
		draw_string(font, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.9, 0.5))
