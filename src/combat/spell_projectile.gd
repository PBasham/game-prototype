class_name SpellProjectile
extends Node2D
## A spell bolt (Spark): flies straight, hurts the first damageable thing it touches,
## fizzles on solid blocks or at the end of its range. Spawn with
## World.request_spawn_projectile (host-authoritative).
##
## Damageable things are nodes in the "damageable" group with `hit_rect() -> Rect2`
## (world space) and `take_damage(amount: float, from: Node)`. Nothing has health yet
## except the dev training dummy (console: `dummy`).

const TILE := float(World.TILE)

var world: World
var spell: SpellData
var direction := Vector2.RIGHT
var power := 1.0
## Drawn and hits this much bigger (a charged Arcane Bolt).
var size := 1.0
var source: Node
var _travelled := 0.0
var _trail: PackedVector2Array = []
var _dying := 0.0


func _ready() -> void:
	z_index = 15
	if spell and spell.projectile_style == 2:
		# Phase 96: the abyssal bolt glows (drawn over the dark, like a familiar).
		z_index = 55
		add_child(GlowHalo.make(spell.projectile_color, 18.0))


func _physics_process(delta: float) -> void:
	if _dying > 0.0:
		_dying -= delta
		queue_redraw()
		if _dying <= 0.0:
			queue_free()
		return
	var step := spell.projectile_speed * TILE * delta
	# Sub-steps so a fast bolt can't skip through a 1-tile wall or a thin target.
	var n := maxi(1, ceili(step / 3.0))
	for i in n:
		global_position += direction * (step / n)
		_travelled += step / n
		if world.blocks_hits(world.world_to_tile(global_position)):  # blocks and closed doors
			_fizzle()
			return
		for node in get_tree().get_nodes_in_group(&"damageable"):
			if node != source and (node.call(&"hit_rect") as Rect2).grow(maxf(size - 1.0, 0.0) * 2.5).has_point(global_position):
				node.call(&"take_damage", spell.damage * power * Schools.payoff(node, spell), source)
				_fizzle()
				return
	if _travelled >= spell.projectile_range * TILE:
		_fizzle()
		return
	_trail.append(global_position)
	if _trail.size() > 6:
		_trail.remove_at(0)
	queue_redraw()


func _fizzle() -> void:
	_dying = 0.15


func _draw() -> void:
	var c := spell.projectile_color
	if _dying > 0.0:
		var k := _dying / 0.15
		draw_circle(Vector2.ZERO, 3.0 * size * (1.5 - k), Color(c, 0.6 * k))
		return
	match spell.projectile_style:
		1:
			_draw_arrow(c)
			return
		2:
			_draw_liquid(c)
			return
	for i in _trail.size():
		var a := float(i + 1) / _trail.size()
		draw_circle(to_local(_trail[i]), (0.6 + a) * size, Color(c, 0.35 * a))
	draw_circle(Vector2.ZERO, 2.5 * size, Color(c, 0.35))
	draw_circle(Vector2.ZERO, 1.2 * size, Color(1, 1, 1, 0.95))


## Arrow Shot (Phase 96): a straight shaft with a head and fletching, pointing along its
## flight, and a faint streak behind.
func _draw_arrow(c: Color) -> void:
	var d := direction
	var n := d.orthogonal()
	if _trail.size() > 1:
		draw_line(to_local(_trail[0]), Vector2.ZERO, Color(c, 0.25), 1.0)
	draw_line(-d * 7.0, d * 2.0, c.darkened(0.2), 1.0)
	draw_colored_polygon(PackedVector2Array([d * 5.0, d * 1.5 + n * 2.0, d * 1.5 - n * 2.0]), c.lightened(0.3))
	draw_line(-d * 7.0, -d * 9.0 + n * 2.0, Color(c, 0.8), 1.0)
	draw_line(-d * 7.0, -d * 9.0 - n * 2.0, Color(c, 0.8), 1.0)


## Abyssal Water Bolt (Phase 96): a wobbling blob of glowing water with drips behind.
func _draw_liquid(c: Color) -> void:
	var t := Time.get_ticks_msec() * 0.012
	for i in _trail.size():
		var a := float(i + 1) / _trail.size()
		var wob := direction.orthogonal() * sin(t + i * 1.3) * 1.5
		draw_circle(to_local(_trail[i]) + wob, (0.8 + a * 1.4) * size, Color(c, 0.45 * a))
	var pts := PackedVector2Array()
	for k in 12:
		var ang := TAU * k / 12.0
		var rr := (3.2 + sin(t * 1.7 + k * 1.9) * 0.6) * size
		var stretch := 1.0 + 0.4 * absf(cos(ang - direction.angle()))
		pts.append(Vector2.from_angle(ang) * rr * stretch)
	draw_colored_polygon(pts, Color(c, 0.85))
	draw_circle(-direction.orthogonal() * 1.0 + direction * 0.8, 1.1 * size, Color(0.9, 1.0, 0.97, 0.95))
