class_name AnimatedArms
extends Node2D
## Animated Arms (Phase 96): a weapon of yours that floats and fights on its own.
##
## ANIMATE (Animate Weapon): the held melee weapon floats beside you for the spell's
## duration and darts at the nearest enemy within `summon_tiles` every `arms_interval`
## seconds, striking for its melee damage x `arms_damage_mult`, then floats back.
## DANCE (Dancing Daggers): the held dagger floats beside you; `throw` sends it spinning
## to a point and back (passing through enemies, hitting each once a trip), `whirl` keeps
## it spinning at the cursor (Empower: Whirl), and `arms_images` afterimages juggle with
## it at `arms_image_share` of its damage.
##
## The weapon stays in its inventory slot; that slot is locked while it's out (Player.
## arms_slot). It ends when time runs out, when the weapon leaves its slot, and (Dancing
## Daggers) when you switch to another slot. One at a time: casting again replaces it.

enum State { IDLE, OUT, BACK, WHIRL }

const TILE := float(World.TILE)

class Blade:
	var pos := Vector2.ZERO
	var state := State.IDLE
	var target := Vector2.ZERO
	var enemy: Node2D
	var angle := 0.0
	var ready_at := 0.0
	var share := 1.0
	var hit: Dictionary[int, bool] = {}
	var tick := 0.0

var world: World
var spell: SpellData
var item: ItemData
var slot := -1
var power := 1.0
var time_left := 60.0
var blades: Array[Blade] = []
var _next_throw := 0.0
var _clock := 0.0
var _next_warn := 0.0
var _halo: GlowHalo


func setup(w: World, s: SpellData, weapon: ItemData, in_slot: int, spell_power: float) -> void:
	world = w
	spell = s
	item = weapon
	slot = in_slot
	power = spell_power
	time_left = s.duration
	z_index = 40
	var count := 1 + (maxi(s.arms_images, 0) if s.cast == SpellData.Cast.DANCE else 0)
	for i in count:
		var b := Blade.new()
		b.share = 1.0 if i == 0 else s.arms_image_share
		b.pos = _home(i)
		blades.append(b)
	_halo = GlowHalo.make(s.projectile_color, 12.0)
	_halo.strength = 0.3
	add_child(_halo)


## Where blade `i` floats when it's idle: behind your shoulder, each copy a bit further.
func _home(i: int) -> Vector2:
	var p := world.player
	var bob := sin(_clock * 3.0 + i * 1.7) * 2.0
	if spell.cast == SpellData.Cast.CROSSBOW:
		return p.global_position + Vector2(-14.0 * p.facing, -54.0 + bob)  # over your back shoulder
	return p.global_position + Vector2((-16.0 - 11.0 * i) * p.facing, -46.0 - 5.0 * i + bob)


## The weapon's hit before the share: its melee damage with your melee gear, times the
## spell's multiplier and spell power.
func damage() -> float:
	var p := world.player
	return item.melee_damage * (1.0 + p.stat(&"melee_damage")) * spell.arms_damage_mult * power


## Dancing Daggers: throws the next ready blade toward `at` (out to arms_range). False if
## none is ready yet.
func throw(at: Vector2) -> bool:
	if spell.cast != SpellData.Cast.DANCE or _clock < _next_throw:
		return false
	for b in blades:
		if b.state == State.IDLE and _clock >= b.ready_at:
			var from := world.player.chest()
			var to := at
			if from.distance_to(to) > spell.arms_range * TILE:
				to = from + (to - from).normalized() * spell.arms_range * TILE
			b.state = State.OUT
			b.target = to
			b.hit.clear()
			_next_throw = _clock + spell.arms_interval
			EventBus.sound_requested.emit(&"melee_swing", b.pos)
			return true
	return false


## Floating Crossbow (Phase 101): fires your ammo from the crossbow toward `at` when it's
## reloaded. False if it isn't, or there's no ammo.
func shoot(at: Vector2) -> bool:
	if spell.cast != SpellData.Cast.CROSSBOW or _clock < _next_throw:
		return false
	var b := blades[0]
	var tip := b.pos + Vector2.from_angle(b.angle) * 6.0
	if not world.item_user.fire_ammo(item, tip, at, spell):
		if _clock >= _next_warn:
			_next_warn = _clock + 1.0
			EventBus.debug_message.emit("No %s" % (ItemData.find(item.ammo).display_name if ItemData.find(item.ammo) else String(item.ammo)))
		return false
	_next_throw = _clock + item.reload_seconds * maxf(spell.bow_reload_mult, 0.05)
	b.tick = 0.12  # a little kick back
	return true


## Seconds until it can shoot again.
func reload_left() -> float:
	return maxf(_next_throw - _clock, 0.0)


## Dancing Daggers with Whirl: the main blade spins at `at` while `on` (held right click).
func whirl(at: Vector2, on: bool) -> void:
	if spell.cast != SpellData.Cast.DANCE or spell.arms_whirl <= 0:
		return
	var b := blades[0]
	if on:
		if b.state != State.WHIRL:
			b.hit.clear()
		b.state = State.WHIRL
		b.target = at
	elif b.state == State.WHIRL:
		b.state = State.BACK


func _process(delta: float) -> void:
	if world == null or world.player == null or world.player.dead:
		_end()
		return
	_clock += delta
	time_left -= delta
	var p := world.player
	var inv := p.character.inventory if p.character else null
	if time_left <= 0.0 or inv == null or inv.item(slot) != item \
			or (spell.cast in [SpellData.Cast.DANCE, SpellData.Cast.CROSSBOW] and p.home_slot() != slot):
		_end()
		return
	var speed := spell.arms_speed * TILE
	for i in blades.size():
		var b := blades[i]
		match b.state:
			State.IDLE:
				b.pos = b.pos.lerp(_home(i), minf(8.0 * delta, 1.0))
				if spell.cast == SpellData.Cast.CROSSBOW:
					# It aims at the cursor (the art points right; flipped when aiming left).
					b.angle = lerp_angle(b.angle, (p.aim_point() - b.pos).angle(), minf(14.0 * delta, 1.0))
					if b.tick > 0.0:
						b.pos -= Vector2.from_angle(b.angle) * b.tick * 20.0
						b.tick = maxf(b.tick - delta, 0.0)
					continue
				b.angle = lerp_angle(b.angle, -PI * 0.25 * p.facing, minf(6.0 * delta, 1.0))
				if spell.cast == SpellData.Cast.ANIMATE and _clock >= b.ready_at:
					var e := _nearest_enemy()
					if e:
						b.state = State.OUT
						b.enemy = e
						b.hit.clear()
			State.OUT:
				if spell.cast == SpellData.Cast.ANIMATE:
					if not is_instance_valid(b.enemy) or b.enemy.is_queued_for_deletion():
						b.state = State.BACK
						continue
					b.target = (b.enemy.call(&"hit_rect") as Rect2).get_center()
				b.angle += 18.0 * delta
				b.pos = b.pos.move_toward(b.target, speed * delta)
				_hit_along(b)
				if world.blocks_hits(world.world_to_tile(b.pos)) or b.pos.distance_to(b.target) < 2.0 \
						or (spell.cast == SpellData.Cast.ANIMATE and not b.hit.is_empty()):
					b.state = State.BACK
			State.BACK:
				b.angle += 18.0 * delta
				var home := _home(i)
				b.pos = b.pos.move_toward(home, speed * 1.2 * delta)
				if spell.cast == SpellData.Cast.DANCE:
					_hit_along(b)  # a returning dagger cuts too (each enemy once a trip)
				if b.pos.distance_to(home) < 4.0:
					b.state = State.IDLE
					b.ready_at = _clock + (spell.arms_interval if spell.cast == SpellData.Cast.ANIMATE else 0.1)
			State.WHIRL:
				b.angle += 30.0 * delta
				b.pos = b.pos.move_toward(b.target, speed * delta)
				b.tick -= delta
				if b.tick <= 0.0:
					b.tick = 1.0 / maxf(spell.arms_whirl_rate, 0.1)
					_hit_around(b.pos, spell.arms_whirl_tiles * TILE, damage() * spell.arms_whirl_share)
	if _halo:
		_halo.global_position = blades[0].pos
		_halo.fade = clampf(time_left / 3.0, 0.0, 1.0)
	queue_redraw()


## Hits what the blade touches (each target once a trip).
func _hit_along(b: Blade) -> void:
	for node in get_tree().get_nodes_in_group(&"damageable"):
		if not _can_hit(node) or b.hit.has(node.get_instance_id()):
			continue
		if (node.call(&"hit_rect") as Rect2).grow(3.0).has_point(b.pos):
			b.hit[node.get_instance_id()] = true
			_strike(node, damage() * b.share, b.pos)


func _hit_around(at: Vector2, radius: float, amount: float) -> void:
	for node in get_tree().get_nodes_in_group(&"damageable"):
		if _can_hit(node) and (node.call(&"hit_rect") as Rect2).grow(radius).has_point(at):
			_strike(node, amount, at)


func _can_hit(node: Node) -> bool:
	if node == world.player or not is_instance_valid(node) or node.is_queued_for_deletion():
		return false
	return not (node is Enemy and (node as Enemy).is_summon())


func _strike(node: Node, amount: float, from: Vector2) -> void:
	node.call(&"take_damage", amount * Schools.payoff(node, spell), world.player)
	if node.has_method(&"knock_back"):
		node.call(&"knock_back", from, item.knockback * 0.5, false)
	EventBus.sound_requested.emit(&"melee_hit", from)


## Animate Weapon's target: the nearest enemy it should attack within summon_tiles.
func _nearest_enemy() -> Enemy:
	var told := world.commanded_target()
	if told:
		return told
	var best: Enemy = null
	var best_d := spell.summon_tiles * TILE
	var from := world.player.chest()
	for e in world.enemies():
		if not e.summon_should_attack():
			continue
		var d := e.hit_rect().get_center().distance_to(from)
		if d < best_d:
			best_d = d
			best = e
	return best


func _end() -> void:
	if world and world.player and world.player.arms == self:
		world.player.arms = null
		world.player.arms_slot = -1
		world.player.refresh_held()
	queue_free()


## Ends it now (casting it again, or the player asked).
func stop() -> void:
	_end()


func _draw() -> void:
	var tex: Texture2D = item.held.texture if item.held and item.held.texture else item.icon
	if tex == null:
		return
	var fade := clampf(time_left / 3.0, 0.0, 1.0)
	var size := tex.get_size()
	for i in blades.size():
		var b := blades[i]
		var c := Color(1, 1, 1, fade) if i == 0 else Color(0.7, 0.8, 1.0, 0.55 * fade)
		# A crossbow's art points right: flip it upright when it aims left.
		var flip := spell.cast == SpellData.Cast.CROSSBOW and cos(b.angle) < 0.0
		draw_set_transform(to_local(b.pos), b.angle, Vector2(1, -1) if flip else Vector2.ONE)
		draw_texture_rect(tex, Rect2(-size * 0.5, size), false, c)
		if b.state in [State.OUT, State.BACK, State.WHIRL]:
			draw_arc(Vector2.ZERO, maxf(size.x, size.y) * 0.6, 0.0, TAU, 16, Color(spell.projectile_color, 0.35 * fade), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
