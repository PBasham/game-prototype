class_name SpellProjectile
extends Node2D
## A spell bolt (Spark): flies straight, hurts the first damageable thing it touches
## (or every one in its path, `projectile_pierce`), fizzles on solid blocks, when its
## `projectile_lifetime` runs out (like Terraria's timeLeft) or where the world isn't
## loaded. Homing bolts curve toward enemies near them; some carry a moving light. Spawn with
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
## Ammo (Phase 101): the item it drops back as where it hits a block, at this chance.
var drop_item: StringName = &""
var drop_chance := 0.0
## Homing: how far ahead (tiles) it looks for walls to steer around.
@export var homing_look_tiles := 2.5
var _age := 0.0
## Enemies already hit (a piercing bolt hits each once).
var _hit: Dictionary[int, bool] = {}
var _trail: PackedVector2Array = []
var _dying := 0.0


func _ready() -> void:
	z_index = 15
	if spell and spell.projectile_style == 2:
		# Phase 96: the abyssal bolt glows (drawn over the dark, like a familiar).
		z_index = 55
		add_child(GlowHalo.make(spell.projectile_color, 18.0))
	if spell and spell.projectile_light_radius > 0.0:
		add_to_group(&"light_sources")


## Its moving light (World.dynamic_lights).
func light_entries() -> Array[Array]:
	if _dying > 0.0 or spell == null or spell.projectile_light_radius <= 0.0:
		return []
	return [[global_position / TILE, spell.projectile_light_radius, spell.projectile_color,
		spell.projectile_light_strength, []]]


func _physics_process(delta: float) -> void:
	if _dying > 0.0:
		_dying -= delta
		queue_redraw()
		if _dying <= 0.0:
			queue_free()
		return
	_age += delta
	if spell.projectile_homing_turn > 0.0:
		_home_in(delta)
	var step := spell.projectile_speed * TILE * delta
	# Sub-steps so a fast bolt can't skip through a 1-tile wall or a thin target.
	var n := maxi(1, ceili(step / 3.0))
	for i in n:
		global_position += direction * (step / n)
		var tile := world.world_to_tile(global_position)
		# Past the loaded world: gone (looking would generate chunks).
		if not world.data.has_chunk(Vector2i(floori(tile.x / float(WorldData.CHUNK)), floori(tile.y / float(WorldData.CHUNK)))):
			queue_free()
			return
		if world.blocks_hits(tile):  # blocks and closed doors
			if drop_item != &"" and randf() < drop_chance:
				world.request_spawn_drop(drop_item, 1, global_position - direction * TILE)
			_fizzle()
			return
		for node in get_tree().get_nodes_in_group(&"damageable"):
			if node == source or _hit.has(node.get_instance_id()):
				continue
			if (node.call(&"hit_rect") as Rect2).grow(maxf(size - 1.0, 0.0) * 2.5).has_point(global_position):
				node.call(&"take_damage", spell.damage * power * Schools.payoff(node, spell), source)
				_hit[node.get_instance_id()] = true
				if spell.projectile_pierce >= 0 and _hit.size() >= maxi(spell.projectile_pierce, 1):
					_fizzle()
					return
	if _age >= spell.projectile_lifetime:
		_fizzle()
		return
	_trail.append(global_position)
	if _trail.size() > 6:
		_trail.remove_at(0)
	queue_redraw()


## Homing (like Terraria's Chlorophyte Bullet): turn toward the nearest enemy within
## projectile_homing_tiles, seen or behind a wall, and steer around blocks ahead of it.
func _home_in(delta: float) -> void:
	var best: Vector2 = Vector2.INF
	var best_d := spell.projectile_homing_tiles * TILE
	for e in world.enemies():
		if not e.summon_should_attack() or _hit.has(e.get_instance_id()):
			continue
		var c := e.hit_rect().get_center()
		var d := c.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = c
	if best == Vector2.INF:
		return
	var want := (best - global_position).angle()
	var now := direction.angle()
	# A wall ahead: turn toward whichever side is open (the one nearer the target first).
	if not _open_toward(now):
		var side := signf(angle_difference(now, want))
		if side == 0.0:
			side = 1.0
		for k in [1.0, 2.0, 3.0, 4.0]:
			if _open_toward(now + side * k * PI / 8.0):
				want = now + side * k * PI / 8.0
				break
			if _open_toward(now - side * k * PI / 8.0):
				want = now - side * k * PI / 8.0
				break
	var turn := clampf(angle_difference(now, want), -spell.projectile_homing_turn * delta, spell.projectile_homing_turn * delta)
	direction = Vector2.from_angle(now + turn)


## True when the next `homing_look_tiles` along `angle` are open.
func _open_toward(angle: float) -> bool:
	var d := Vector2.from_angle(angle)
	for i in range(1, ceili(homing_look_tiles * 2.0) + 1):
		if world.blocks_hits(world.world_to_tile(global_position + d * (i * TILE * 0.5))):
			return false
	return true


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
		3:
			_draw_bolt(c)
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


## A crossbow bolt (Phase 101): a short thick shaft with a dark head and pale fletching.
func _draw_bolt(c: Color) -> void:
	var d := direction
	var n := d.orthogonal()
	draw_line(-d * 5.0, d * 2.0, c, 1.5)
	draw_colored_polygon(PackedVector2Array([d * 4.5, d * 1.5 + n * 1.5, d * 1.5 - n * 1.5]), Color(0.55, 0.55, 0.6))
	draw_line(-d * 5.0, -d * 6.5 + n * 1.5, Color(0.92, 0.9, 0.82), 1.0)
	draw_line(-d * 5.0, -d * 6.5 - n * 1.5, Color(0.92, 0.9, 0.82), 1.0)
	if spell.projectile_homing_turn > 0.0 or spell.projectile_pierce != 1:
		draw_circle(Vector2.ZERO, 2.5, Color(0.75, 0.55, 1.0, 0.25))  # enchanted (floating)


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
