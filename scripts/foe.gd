class_name Foe
extends CharacterBody3D
## Every creature that wants you dead.  Frames of a sheet: 0-3 walk, 4 ready, 5 strike, 6 hurt, 7 dead.

var kind := ""
var d: Dictionary
var side := ""
var hp := 1.0
var full := 1.0
var r := 0.5
var fly := 0.0
var s: MeshInstance3D
var mat: ShaderMaterial
var state := "idle"
var t := 0.0
var walk := 0.0
var dead := false
var target: Node3D
var home := Vector3.ZERO
var lair := -1
var hunter := false
var aware := false
var think := 0.0
var stroll := Vector3.ZERO
var detour := 0.0
var detour_way := 1.0
var rest := 0.0
var flash := 0.0
var push := Vector3.ZERO
var charging := 0.0
var struck := false
var block: Thing
var spoke := 0.0
var calls := 0
var stuck := 0.0
var last_at := Vector3.ZERO
var net := 0                 # which net of squares it walks by
var route := PackedVector2Array()
var leg := 0
var route_t := 0.0
var sees := false


static func spawn(k: String, at: Vector3) -> Foe:
	var f := Foe.new()
	f.kind = k
	f.d = Data.FOES[k]
	f.position = at
	f.home = at
	G.world.add_child(f)
	G.main.foes.append(f)
	return f


func _ready() -> void:
	side = d.side
	r = d.r
	fly = d.get("fly", 0.0)
	hp = d.hp * (1.0 + 0.07 * minf(G.main.day(), 12.0)) * G.main.rule("hp")
	full = hp
	net = 1 if r > 0.65 else 0
	var tex: Texture2D = load("res://assets/sprites/%s.png" % kind)
	s = Bill.sprite("res://assets/sprites/%s.png" % kind, d.h * tex.get_height() / d.px, 8, 0.0)
	mat = s.material_override
	add_child(s)
	collision_layer = 2
	collision_mask = 1 if fly <= 0.0 else 0
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = maxf(d.h * 0.9, r * 2.0 + 0.05)
	cs.shape = c
	cs.position.y = c.height * 0.5 + 0.1
	add_child(cs)
	walk = randf() * 4.0
	think = randf() * 0.4
	spoke = randf_range(2.0, 9.0)
	stroll = position
	if fly > 0.0: position.y += fly


func middle() -> Vector3:
	return position + Vector3(0, d.h * 0.5, 0)


func _sees(o: Node3D, far: float) -> bool:
	var to: Vector3 = o.position + Vector3(0, 1.3, 0)
	var from := position + Vector3(0, d.h * 0.8, 0)
	var gap := from.distance_to(to)
	if gap > far: return false
	var way := (to - from) / gap
	if G.world.ground_ray(from, way, gap) < gap - 1.0: return false
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _pick() -> void:
	var p := G.player
	var near := 999.0
	var best: Node3D = null
	if not p.dead:
		near = position.distance_to(p.position)
		var sight := (34.0 if not G.main.is_night() else 26.0) + (12.0 if p.holding() == "torch" else 0.0)
		if d.has("boss"): sight = 40.0
		if aware and near < 75.0 or hunter or near < 5.0 or near < sight and _sees(p, sight): best = p
	# the three enemies of the Crown hate each other as well
	for f: Foe in G.main.foes:
		if f.dead or f.side == side: continue
		var g := position.distance_to(f.position)
		if g < 15.0 and g < near * 0.8:
			near = g
			best = f
	if best == p and not aware:
		aware = true
		_speak(3.0)
		for f: Foe in G.main.foes:      # the cry wakes those around it
			if f.side == side and not f.aware and f.position.distance_to(position) < 14.0: f.aware = true
		if d.has("boss"): G.main.boss_wakes(self)
	target = best
	if best and d.has("shot"): sees = _sees(best, 60.0)
	if best == null: aware = false


func _speak(db := 0.0) -> void:
	spoke = randf_range(5.0, 12.0)
	match kind:
		"tyrant", "brute": Sfx.at("roar", position, db + 4.0)
		"clock", "gearknight": Sfx.at("ratchet", position, db)
		"rebel": pass
		_: Sfx.at(kind + "_attack", position, db - 3.0)


func _frame(f: int) -> void:
	mat.set_shader_parameter("frame", float(f))


func _physics_process(dt: float) -> void:
	t += dt
	if flash > 0.0:
		flash = maxf(0.0, flash - dt * 7.0)
		mat.set_shader_parameter("flash_amount", flash)
	if dead:
		_lie(dt)
		return
	var far := position.distance_to(G.player.position)
	if far > 95.0 and not hunter: return      # asleep until somebody comes
	rest -= dt
	think -= dt
	spoke -= dt
	if think <= 0.0:
		think = 0.35 + randf() * 0.15
		_pick()
	if spoke <= 0.0 and aware and far < 40.0: _speak(-4.0)
	push = push.move_toward(Vector3.ZERO, dt * 22.0)
	var want := Vector3.ZERO
	match state:
		"idle": want = _idle()
		"chase": want = _chase(dt)
		"ready":
			_frame(4)
			if d.has("leap") and is_instance_valid(target) and t > d.wind * 0.7: want = _to(target.position) * d.leap
			if t > d.wind: _strike()
		"strike":
			_frame(5)
			if charging > 0.0: want = _charge(dt)
			elif d.has("leap") and t < 0.18: want = _to(target.position if is_instance_valid(target) else position) * d.leap
			if t > 0.28 and charging <= 0.0:
				rest = d.rest * randf_range(0.8, 1.3)
				_go("chase")
		"hurt":
			_frame(6)
			if t > 0.28: _go("chase")
	_move(want + push, dt)


func _go(st: String) -> void:
	state = st
	t = 0.0


func _to(p: Vector3) -> Vector3:
	var v := p - position
	v.y = 0.0
	return v.normalized()


func _idle() -> Vector3:
	if target:
		_go("chase")
		return Vector3.ZERO
	if position.distance_to(stroll) < 1.5 or t > 7.0:
		t = 0.0
		var a := randf() * TAU
		stroll = home + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 7.0) if not hunter else G.player.position
	if t < 2.5 and fly <= 0.0:
		_frame(0)
		return Vector3.ZERO
	walk += 0.016 * 4.0
	_frame(int(walk) % 4)
	return _to(stroll) * d.speed * 0.3


func _chase(dt: float) -> Vector3:
	if not is_instance_valid(target) or target.get("dead"):
		target = null
		_go("idle")
		return Vector3.ZERO
	var gap := position.distance_to(target.position) if fly <= 0.0 else Vector2(position.x - target.position.x, position.z - target.position.z).length()
	var tr: float = target.r if target is Foe else 0.4
	walk += dt * (d.speed * 1.5 / maxf(1.0, d.h * 0.6))
	_frame(int(walk) % 4)
	var way := _to(target.position)
	if fly > 0.0:
		# it circles overhead, then comes down
		if rest <= 0.0:
			if gap < d.reach + 0.6 and absf(position.y - target.position.y) < 2.4: _go("ready")
			return way * d.speed * 1.35
		return (way.rotated(Vector3.UP, 1.2) * d.speed * (1.0 if gap < 14.0 else 0.4) + way * (d.speed if gap > 12.0 else 0.0))
	if d.has("shot"):
		if rest <= 0.0 and gap < d.reach and _sees(target, d.reach):
			_go("ready")
			return Vector3.ZERO
		if gap < d.keep * 0.6: return -way * d.speed * 0.8
		if gap < d.keep and sees: return way.rotated(Vector3.UP, 1.5 * (1.0 if int(home.x * 7.0) % 2 == 0 else -1.0)) * d.speed * 0.5
	elif gap < d.reach + tr - 0.3:
		if rest <= 0.0 and absf(position.y - target.position.y) < d.h + 1.2:
			_go("ready")
		return Vector3.ZERO
	elif d.has("charge") and rest <= 0.0 and gap > 7.0 and gap < 22.0 and randf() < dt * 0.9 and G.world.nav.clear_line(net, Vector2(position.x, position.z), Vector2(target.position.x, target.position.z)):
		charging = 1.1
		struck = false
		_go("strike")
		Sfx.at("brute_charge", position, 3.0)
		return Vector3.ZERO
	# someone on a roof is brought down with the roof
	if block == null and gap < 3.0 and target.position.y - position.y > d.h + 1.0:
		var near := 4.0
		for o: Thing in get_tree().get_nodes_in_group("things"):
			if o.built and o.position.distance_to(position) < near:
				near = o.position.distance_to(position)
				block = o
	# it keeps at one wall until the wall is down, or until the way is clear
	if block and (not is_instance_valid(block) or block.position.distance_to(position) > 3.5 + r or block.kind == "doorway" and block.opened): block = null
	# go round what stands in the way, or through it if it was built
	if block and is_instance_valid(block) and rest <= 0.0:
		_go("ready")
		return Vector3.ZERO
	if detour > 0.0:
		detour -= dt
		return way.rotated(Vector3.UP, 1.25 * detour_way) * d.speed
	return _route(way, gap, dt) * d.speed


## Straight on while nothing is between; otherwise along the way the net gives.
func _route(straight: Vector3, gap: float, dt: float) -> Vector3:
	route_t -= dt
	var me := Vector2(position.x, position.z)
	if route_t <= 0.0:
		var nav := G.world.nav
		var goal := Vector2(target.position.x, target.position.z)
		if gap < 32.0 and nav.clear_line(net, me, goal):
			route = PackedVector2Array()
			block = null
			route_t = 0.3 + randf() * 0.15
		elif nav.may_ask():
			route = nav.way(net, me, goal)
			leg = 1
			route_t = 0.8 + gap * 0.04 + randf() * 0.5
	while leg < route.size() and me.distance_to(route[leg]) < Nav.CELL[net] * 0.75: leg += 1
	if leg >= route.size(): return straight
	var v := route[leg] - me
	return Vector3(v.x, 0, v.y).normalized()


func _charge(dt: float) -> Vector3:
	charging -= dt
	_frame(4 if int(t * 9.0) % 2 == 0 else 1)
	if t < 0.1 and is_instance_valid(target): stroll = _to(target.position)
	for o in [G.player] + G.main.foes:
		if o == self or struck or o.dead or (o is Foe and o.side == side): continue
		if position.distance_to(o.position) < r + 1.5:
			struck = true
			charging = minf(charging, 0.15)
			o.hurt(d.dmg * 1.1, position, self)
			if o is Player: o.throw(stroll * 11.0 + Vector3(0, 5, 0))
	if block and is_instance_valid(block):
		block.hurt(d.dmg * 3.0, position, self)
		charging = 0.0
		block = null
	if charging <= 0.0: rest = d.rest
	return stroll * d.charge


func _strike() -> void:
	_go("strike")
	Sfx.at(("skywing" if kind == "skywing" else kind) + "_attack" if kind != "rebel" else "musket", position, 2.0)
	if d.has("shot") and not (block and is_instance_valid(block)):
		if not is_instance_valid(target): return
		var from := position + Vector3(0, d.h * 0.78, 0) + _to(target.position) * (r + 0.3)
		var aim: Vector3 = target.position + Vector3(0, 1.1, 0)
		if target is Player: aim += Vector3(target.velocity.x, 0, target.velocity.z) * from.distance_to(aim) / 60.0
		if d.shot == "acid":
			var v := (aim - from).normalized() * 19.0
			v.y += 5.0 * from.distance_to(aim) / 19.0 * 0.5
			Shot.loose("acid", from, v, d.dmg, self)
		else:
			var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * from.distance_to(aim) * 0.045
			Shot.loose("ball", from, (aim + off - from).normalized() * 58.0, d.dmg, self)
			G.fx.smoke(from, _to(target.position) * 2.5, 9)
			G.fx.flare(from, Color(1, 0.8, 0.4), 2.5, 9.0)
		return
	if block and is_instance_valid(block) and (not is_instance_valid(target) or position.distance_to(target.position) > d.reach + 0.5):
		block.hurt(d.dmg * (2.0 if d.has("heavy") else 1.0), position, self)
		if block and (not is_instance_valid(block) or block.hp <= 0.0): block = null
		route_t = minf(route_t, 0.2)
		return
	block = null
	if d.has("heavy") and G.player.position.distance_to(position) < 16.0: G.player.shake(0.12 if kind != "tyrant" else 0.3)
	if not is_instance_valid(target): return
	var tr: float = target.r if target is Foe else 0.4
	if position.distance_to(target.position) < d.reach + tr + 0.35 or fly > 0.0 and middle().distance_to(target.position + Vector3.UP) < d.reach:
		target.hurt(d.dmg, position, self)
		if target is Player and d.has("heavy"): target.throw(_to(target.position) * 8.0 + Vector3(0, 3.5, 0))


func _move(v: Vector3, dt: float) -> void:
	# keep a little room between one body and the next
	for f: Foe in G.main.foes:
		if f == self or f.dead: continue
		var a := position - f.position
		a.y = 0.0
		var gap := a.length()
		var room := r + f.r
		if gap < room and gap > 0.01: v += a / gap * (room - gap) * 7.0
	if fly > 0.0:
		var g := G.world.ground(position.x, position.z)
		var high := g + fly + sin(walk * 1.3) * 0.5
		if target and rest <= 0.0 and state in ["chase", "ready", "strike"]:
			high = target.position.y + 0.5
		position += Vector3(v.x, 0, v.z) * dt
		position.y = move_toward(position.y, maxf(high, g + 0.4), dt * 7.0)
		return
	velocity.x = v.x
	velocity.z = v.z
	velocity.y -= 24.0 * dt
	var near := position.distance_squared_to(G.player.position) < 2500.0
	if near: move_and_slide()
	else: position += velocity * dt
	var g := G.world.ground(position.x, position.z)
	if position.y <= g:
		position.y = g
		velocity.y = 0.0
	if g < 0.1: position -= Vector3(velocity.x, 0, velocity.z) * dt * 1.2     # none of them swims
	if near and v.length() > 1.0 and state == "chase":
		stuck += dt
		if stuck > 0.45:
			if position.distance_to(last_at) < v.length() * 0.45 * 0.35:
				detour = randf_range(0.25, 0.6)
				route_t = 0.0
				detour_way = -detour_way if randf() < 0.6 else detour_way
				for i in get_slide_collision_count():
					var c := get_slide_collision(i).get_collider()
					if c is Thing and c.built: block = c
			last_at = position
			stuck = 0.0


func hurt(dmg: float, from: Vector3, by: Node = null, blast := false) -> void:
	if dead: return
	hp -= dmg
	flash = 0.75
	var away := middle() - from
	away.y = 0.0
	away = away.normalized()
	G.fx.blood(middle() - away * r * 0.6, away, clampi(int(dmg / 5.0), 4, 18), d.has("metal"), kind == "spitter" and randf() < 0.3)
	if not d.has("metal") and randf() < 0.6: G.fx.stain(position + away * randf_range(0.3, 1.5), randf_range(0.6, 1.5))
	if by is Player or by == null:
		aware = true
		if by is Player: target = by
	elif by is Foe and by.side != side and randf() < 0.6: target = by
	if hp <= 0.0:
		_die(dmg, away, by, blast)
		return
	if d.has("metal"): Sfx.at("gear_hit", position, -4.0)
	var weight := 400.0 if d.has("heavy") else 45.0
	if d.has("boss"): weight = 2600.0
	if randf() < dmg / weight and state != "hurt":
		charging = 0.0
		_go("hurt")
	if not d.has("heavy"): push = away * minf(9.0, dmg * 0.13)
	if d.has("boss"):
		if calls < 3 and hp < full * (0.75 - calls * 0.25):
			calls += 1
			G.main.boss_calls(self)


func _die(dmg: float, away: Vector3, by: Node, blast: bool) -> void:
	dead = true
	t = 0.0
	collision_layer = 0
	collision_mask = 0
	velocity = away * (3.0 if d.has("heavy") else clampf(dmg * 0.09, 2.5, 9.0)) + Vector3(0, 2.5, 0)
	var cry := {"rebel": "human_death", "clock": "clock_death"}
	Sfx.at(cry.get(kind, kind + "_death"), position, 3.0)
	G.fx.stain(position, 2.0 + r * 2.0, Color(0.28, 0.01, 0.02) if not d.has("metal") else Color(0.1, 0.07, 0.04))
	if dmg > d.hp * 0.9 + 25.0 and not d.has("heavy") or blast and not d.has("boss") and dmg > 60.0:
		G.fx.splat(middle(), d.has("metal"))      # nothing is left to lie down
		s.visible = false
		Sfx.at("egg_death" if not d.has("metal") else "collapse", position, 1.0)
	G.main.foe_died(self, by)


func _lie(dt: float) -> void:
	_frame(6 if t < 0.16 else 7)
	velocity.y -= 20.0 * dt
	velocity.x = move_toward(velocity.x, 0.0, dt * 14.0)
	velocity.z = move_toward(velocity.z, 0.0, dt * 14.0)
	position += velocity * dt
	var g := G.world.ground(position.x, position.z)
	if position.y < g:
		position.y = g
		velocity.y = 0.0
	if t > 45.0:
		s.position.y -= dt * 0.5
		if t > 48.0: queue_free()
	elif not s.visible and t > 1.0: queue_free()
