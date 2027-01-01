class_name Player
extends CharacterBody3D
## The last musketeer of the wreck: legs, eyes, belt and stomach.

const EYE := 1.62
const WALK := 6.4
const RUN := 10.4
const JUMP := 8.2
const SLOTS := 30
const BELT := 8

var cam: Camera3D
var lamp: OmniLight3D
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var armour := 0.0
var food := 85.0
var water := 85.0
var breath := 100.0
var xp := 0
var skills := {"gunner": 0, "blade": 0, "body": 0, "wind": 0, "hands": 0, "drill": 0}
var bag: Array = []
var slot := 0
var mags := {"musket": 1, "blunder": 1, "repeater": 0}
var prayed := -1
var spawn := Vector3.ZERO
var dead := false
var kills := 0

var wait := 0.0            # until the hand is free again
var reload := 0.0
var reload_full := 1.0
var since := 9.0           # since the last shot or blow
var swing_hit := false
var raise := 0.0           # a new thing coming up into the hand
var bob := 0.0
var kick := 0.0
var quake := 0.0
var lunge := 0.0
var lunge_cd := 0.0
var cry_cd := 0.0
var pain := 0.0
var grin := 0.0
var glance := 0.0
var glance_t := 2.0
var hungry_tick := 0.0
var step_t := 0.0
var air := false
var winded := false
var zoom := 0.0
var touch_move := Vector2.ZERO
var building := ""
var turn := 0
var ghost: Node3D
var ghost_ok := false
var ghost_at := Transform3D()
var looking: Thing


func _ready() -> void:
	for i in SLOTS: bag.append({})
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.38
	c.height = 1.8
	cs.shape = c
	cs.position.y = 0.9
	add_child(cs)
	cam = Camera3D.new()
	cam.position.y = EYE
	cam.fov = 78.0
	cam.near = 0.06
	cam.far = 600.0
	add_child(cam)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.68, 0.34)
	lamp.omni_range = 17.0
	lamp.position = Vector3(0.3, 1.7, 0)
	lamp.visible = false
	add_child(lamp)


func max_hp() -> float: return 100.0 + 15.0 * skills.body
func max_breath() -> float: return 100.0 + 20.0 * skills.wind
func most() -> float: return 100.0


# --- the pack -------------------------------------------------------------------------------------------------------

func holding() -> String:
	return "" if bag[slot].is_empty() else bag[slot].id


func count(id: String) -> int:
	var n := 0
	for b in bag: if not b.is_empty() and b.id == id: n += b.n
	return n


func room(id: String) -> bool:
	for b in bag: if b.is_empty() or b.id == id and b.n < Data.stack(id): return true
	return false


## Puts things in the pack.  Returns how many did not fit.
func take(id: String, n: int, quiet := false) -> int:
	if id == "armour":
		armour = 100.0
		return 0
	var left := n
	for b in bag:
		if left <= 0: break
		if not b.is_empty() and b.id == id:
			var k := mini(left, Data.stack(id) - b.n)
			b.n += k
			left -= k
	for i in SLOTS:
		if left <= 0: break
		if bag[i].is_empty():
			var k := mini(left, Data.stack(id))
			bag[i] = {"id": id, "n": k}
			left -= k
	if left < n and not quiet: G.hud.took(id, n - left)
	return left


func spend(id: String, n: int) -> bool:
	if count(id) < n: return false
	for i in range(SLOTS - 1, -1, -1):
		if n <= 0: break
		if not bag[i].is_empty() and bag[i].id == id:
			var k := mini(n, bag[i].n)
			bag[i].n -= k
			n -= k
			if bag[i].n <= 0: bag[i] = {}
	return true


func can_pay(cost: Dictionary) -> bool:
	for id in cost: if count(id) < cost[id]: return false
	return true


func pay(cost: Dictionary) -> void:
	for id in cost: spend(id, cost[id])


func gain(n: int) -> void:
	xp += n
	G.hud.xp_shown = 1.5


func skill_price(k: String) -> int:
	return 60 * (skills[k] + 1)


func learn(k: String) -> bool:
	if skills[k] >= 5 or xp < skill_price(k): return false
	xp -= skill_price(k)
	skills[k] += 1
	if k == "body": hp += 15.0
	return true


func select(i: int) -> void:
	i = posmod(i, BELT)
	if i == slot and building == "": return
	stop_building()
	slot = i
	raise = 1.0
	reload = 0.0
	wait = 0.18
	Sfx.ui("ui_toggle", -14.0, 0.1)


# --- eyes and legs --------------------------------------------------------------------------------------------------

func look(d: Vector2) -> void:
	if dead: return
	var k := 1.0 - zoom * 0.55
	yaw -= d.x * k
	pitch = clampf(pitch - d.y * k, -1.5, 1.5)


func shake(k: float) -> void:
	quake = maxf(quake, k)


func throw(v: Vector3) -> void:
	velocity += v


func aim() -> Vector3:
	return -cam.global_transform.basis.z


func _physics_process(dt: float) -> void:
	if dead:
		cam.position.y = move_toward(cam.position.y, 0.35, dt * 2.5)
		cam.rotation.z = move_toward(cam.rotation.z, 0.7, dt * 1.6)
		velocity.y -= 24.0 * dt
		position.y = maxf(position.y, G.world.ground(position.x, position.z))
		return
	rotation.y = yaw
	var free: bool = not G.hud.busy()
	var m := Vector2.ZERO
	if free:
		m = Input.get_vector("left", "right", "forward", "back")
		if touch_move.length() > 0.1: m = touch_move
	var run := (Input.is_action_pressed("run") and free or touch_move.length() > 0.92) and m.y < 0.2 and m.length() > 0.5 and not winded
	var wade := G.world.ground(position.x, position.z) < 0.0 and position.y < 0.6
	var speed := RUN if run else WALK
	if wade: speed *= 0.5
	if food <= 0.0 or water <= 0.0: speed *= 0.8
	if zoom > 0.5: speed *= 0.6
	if run: breath -= dt * 13.0
	else: breath += dt * (22.0 if food > 0.0 and water > 0.0 else 9.0)
	breath = clampf(breath, 0.0, max_breath())
	if breath <= 0.0: winded = true
	elif breath > 25.0: winded = false
	var want := (transform.basis * Vector3(m.x, 0, m.y)) * speed
	var ground := G.world.ground(position.x, position.z)
	var on_earth := position.y <= ground + 0.02
	var standing := on_earth or is_on_floor()
	var grip := 75.0 if standing else 26.0
	if lunge > 0.0:
		lunge -= dt
	else:
		velocity.x = move_toward(velocity.x, want.x, grip * dt)
		velocity.z = move_toward(velocity.z, want.z, grip * dt)
	if standing:
		if air:
			air = false
			if velocity.y < -9.0:
				kick -= 0.05
				Sfx.ui("dig", -12.0, 0.1)
			if velocity.y < -17.0: hurt((-velocity.y - 17.0) * 5.0, position)
		if free and Input.is_action_pressed("jump"):
			velocity.y = JUMP
			position.y += 0.05
			air = true
		elif velocity.y < 0.0: velocity.y = -2.0
	if not standing or velocity.y > 0.0:
		velocity.y -= 23.0 * dt
		air = true
	# small steps are walked up, not bumped into
	var ahead := Vector3(velocity.x, 0, velocity.z) * dt
	if standing and ahead.length() > 0.01 and test_move(global_transform, ahead):
		var up := global_transform.translated(Vector3(0, 0.45, 0))
		if not test_move(global_transform, Vector3(0, 0.45, 0)) and not test_move(up, ahead + ahead.normalized() * 0.12):
			position += Vector3(0, 0.3, 0) + ahead * 0.5
	move_and_slide()
	ground = G.world.ground(position.x, position.z)
	if position.y < ground:
		var n := G.world.slope(position.x, position.z)
		position.y = ground
		if velocity.y < 0.0 and not air: velocity.y = 0.0
		if n.y < 0.62:        # too steep to climb
			var down := Vector3(n.x, 0, n.z).normalized()
			var into := Vector3(velocity.x, 0, velocity.z).dot(down)
			if into < 0.0:
				velocity -= down * into
				position -= down * into * dt
			velocity += down * 20.0 * dt
	if ground < -1.2:       # the sea gives you back
		var home := Vector3(-position.x, 0, -position.z).normalized()
		velocity += home * 40.0 * dt
	position.y = maxf(position.y, -0.9)
	var flat := Vector2(velocity.x, velocity.z).length()
	if standing and flat > 1.0:
		bob += dt * flat * 1.15
		step_t -= dt * flat
		if step_t <= 0.0:
			step_t = 3.1
			Sfx.ui("dig", -25.0, 0.25)
	_hands(dt, free, run)


func _process(dt: float) -> void:
	quake = move_toward(quake, 0.0, dt * 1.6)
	kick = lerpf(kick, 0.0, minf(1.0, dt * 9.0))
	pain = move_toward(pain, 0.0, dt * 1.8)
	grin = move_toward(grin, 0.0, dt)
	raise = move_toward(raise, 0.0, dt * 5.0)
	cry_cd = maxf(0.0, cry_cd - dt)
	lunge_cd = maxf(0.0, lunge_cd - dt)
	glance_t -= dt
	if glance_t < 0.0:
		glance_t = randf_range(1.5, 4.0)
		glance = [0.0, 0.0, -1.0, 1.0].pick_random()
	if dead: return
	cam.position.y = EYE + sin(bob * 2.0) * 0.045 - (0.0 if lunge <= 0.0 else 0.2)
	cam.rotation.x = clampf(pitch + kick, -1.55, 1.55) + randf_range(-1, 1) * quake * 0.06
	cam.rotation.z = randf_range(-1, 1) * quake * 0.05
	cam.rotation.y = randf_range(-1, 1) * quake * 0.05
	cam.fov = lerpf(cam.fov, 78.0 - zoom * 36.0, minf(1.0, dt * 14.0))
	lamp.visible = holding() == "torch"
	if lamp.visible: lamp.light_energy = 4.0 + sin(Time.get_ticks_msec() * 0.013) * 0.25
	# hunger and thirst
	var slow: float = (1.0 - 0.12 * skills.wind) * G.main.rule("hunger")
	food = maxf(0.0, food - dt * 0.105 * slow)
	water = maxf(0.0, water - dt * 0.14 * slow)
	hungry_tick += dt
	if hungry_tick > 2.0:
		hungry_tick = 0.0
		if food <= 0.0 or water <= 0.0: hurt(2.0, position, null, true)
		elif food > 55.0 and water > 55.0 and hp < max_hp(): hp = minf(max_hp(), hp + 1.0)
	_notice()


func _notice() -> void:
	looking = null
	var from := cam.global_position
	var best := 0.8
	for o: Thing in get_tree().get_nodes_in_group("things"):
		var mid := o.position + Vector3(0, 0.6 if o.kind != "doorway" else 1.3, 0)
		var v := mid - from
		var l := v.length()
		if l > 3.6: continue
		var a := aim().dot(v / l) + (0.14 if l < 2.2 else 0.0)
		if a > best and o.label() != "":
			best = a
			looking = o


# --- hands ----------------------------------------------------------------------------------------------------------

func _hands(dt: float, free: bool, _run: bool) -> void:
	since += dt
	wait = maxf(0.0, wait - dt)
	var id := holding()
	var w: Dictionary = Data.WEAPONS.get(id, {})
	zoom = move_toward(zoom, 1.0 if free and building == "" and id == "musket" and Input.is_action_pressed("alt") else 0.0, dt * 6.0)
	if building != "":
		_plan(free)
		return
	if reload > 0.0:
		reload -= dt
		if reload <= 0.0:
			var n := mini(w.mag - mags[id], count(w.ammo))
			spend(w.ammo, n)
			mags[id] += n
			raise = 0.35
			Sfx.ui("ui_click", -8.0)
		return
	# a blow lands a little after it starts
	if w.get("kind") == "melee" and not swing_hit and since > 0.09:
		swing_hit = true
		_blow(w)
	if not free: return
	if Input.is_action_just_pressed("alt") and id == "sabre" and lunge_cd <= 0.0 and breath > 15.0:
		lunge_cd = 1.1
		breath -= 15.0
		lunge = 0.26
		velocity = Vector3(aim().x, 0, aim().z).normalized() * 21.0 + Vector3(0, 1.5, 0)
		_swing(w)
		return
	if Input.is_action_just_pressed("reload"): start_reload()
	if not Input.is_action_pressed("fire") or wait > 0.0: return
	match w.get("kind", "item"):
		"melee": _swing(w)
		"gun":
			if mags[id] <= 0:
				if not start_reload() and Input.is_action_just_pressed("fire"):
					Sfx.ui("ui_error", -6.0)
					G.hud.toast("No %ss left" % Data.ITEMS[w.ammo][0].to_lower().trim_suffix("s"))
				return
			if w.has("auto") or Input.is_action_just_pressed("fire") or since > 0.6: _shoot(id, w)
		"throw":
			if not Input.is_action_just_pressed("fire"): return
			wait = w.rate
			since = 0.0
			spend("keg", 1)
			Shot.loose("keg", cam.global_position + aim() * 0.7, aim() * 17.0 + Vector3(0, 4.0, 0) + velocity * 0.5, w.dmg, self)
			Sfx.ui("swing", -2.0, 0.1)
			raise = 1.0
		"item":
			if id != "" and Input.is_action_just_pressed("fire"): consume(slot)


func start_reload() -> bool:
	var id := holding()
	if not mags.has(id) or reload > 0.0: return false
	var w: Dictionary = Data.WEAPONS[id]
	if mags[id] >= w.mag or count(w.ammo) <= 0: return false
	reload_full = w.reload * (1.0 - 0.1 * skills.drill)
	reload = reload_full
	Sfx.ui("reload_repeater" if id == "repeater" else "ratchet", -7.0, 0.06)
	return true


func consume(i: int) -> void:
	if bag[i].is_empty(): return
	var id: String = bag[i].id
	if id == "map":
		G.hud.open("map")
		return
	if not Data.EAT.has(id): return
	var e: Array = Data.EAT[id]
	if e[2] > 0 and e[0] == 0 and hp >= max_hp():
		G.hud.toast("You are not wounded")
		return
	food = minf(100.0, food + e[0])
	water = minf(100.0, water + e[1])
	hp = clampf(hp + e[2], 1.0, max_hp())
	bag[i].n -= 1
	if bag[i].n <= 0: bag[i] = {}
	wait = 0.4
	raise = 1.0
	Sfx.ui("bite" if e[0] > 0 else "harvest", -6.0, 0.1)


func _swing(w: Dictionary) -> void:
	wait = w.rate
	since = 0.0
	swing_hit = false
	Sfx.ui("sabre" if holding() == "sabre" else "swing", -6.0, 0.12)


func _blow(w: Dictionary) -> void:
	var from := cam.global_position
	var dir := aim()
	var blade: float = 1.0 + 0.15 * skills.blade
	var hand: float = 1.0 + 0.25 * skills.hands
	var any := false
	var list := []
	for f: Foe in G.main.foes:
		if f.dead: continue
		var lo := f.position + Vector3(0, 0.3, 0)
		var hi := f.position + Vector3(0, f.d.h * 0.95, 0)
		var near := Geometry3D.get_closest_point_to_segment(from + dir * w.reach * 0.6, lo, hi)
		var v := near - from
		if v.length() - f.r < w.reach and dir.dot(v.normalized()) > (0.5 if w.has("arc") else 0.72): list.append([v.length() - f.r, f])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for e in list.slice(0, 3 if w.has("arc") else 1):
		var f: Foe = e[1]
		f.hurt(w.dmg * blade * (1.35 if lunge > 0.0 else 1.0), from, self)
		if f.dead:       # blood for blood
			hp = minf(max_hp(), hp + (16.0 if f.d.has("heavy") else 5.0))
		any = true
	if any:
		Sfx.ui("melee", -2.0, 0.1)
		kick += 0.02
		G.main.freeze(0.035)
		return
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (w.reach + 0.5), 1 | 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		if G.world.ground_ray(from, dir, w.reach) < w.reach:
			for i in 4: G.fx.bit(from + dir * w.reach * 0.9, Vector3(randf_range(-1, 1), 2, randf_range(-1, 1)), Color(0.4, 0.28, 0.15), 0.07, 0.5)
		return
	kick += 0.015
	if hit.collider.has_meta("growth"):
		var i: int = hit.collider.get_meta("growth")
		var g: Dictionary = G.world.growth[i]
		var got := G.world.strike(i, w.tree, w.rock)
		for id in got: if got[id] > 0: got[id] = int(ceil(got[id] * hand))
		G.main.scatter(got, hit.position - dir * 0.5)
		if g.gone >= 0.0:
			g.gone = G.main.clock
			gain(4)
			Sfx.at("collapse" if g.what == "tree" else "dig", hit.position)
		var c := Color(0.55, 0.38, 0.2) if g.what == "tree" else (Color(0.25, 0.4, 0.1) if g.what == "bush" else Color(0.55, 0.55, 0.52))
		for k in 9: G.fx.bit(hit.position, Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2)) - dir * 1.5, c, randf_range(0.05, 0.14), 0.7)
		Sfx.at("dig" if g.what in ["tree", "bush"] else "gear_hit", hit.position, -2.0)
	elif hit.collider is Thing:
		var o: Thing = hit.collider
		if o.built:
			if holding() == "hatchet" and o.hp < o.full and spend("wood", 1):
				o.mend()
				Sfx.at("build", hit.position)
				G.hud.toast("Mended: %d%%" % int(o.hp / o.full * 100.0))
		else: o.hurt(w.dmg, from, self)
	else:
		Sfx.at("gear_hit", hit.position, -8.0)
		for k in 5: G.fx.bit(hit.position, Vector3(randf_range(-1, 1), randf_range(1, 3), randf_range(-1, 1)) - dir, Color(1, 0.85, 0.5), 0.04, 0.3, 9.0, false)


func _shoot(id: String, w: Dictionary) -> void:
	mags[id] -= 1
	wait = w.rate
	since = 0.0
	kick += w.kick
	shake(w.kick * 2.0)
	var power: float = 1.0 + 0.1 * skills.gunner
	var from := cam.global_position
	var mouth := from + aim() * 0.9 - cam.global_transform.basis.y * 0.22
	Sfx.ui(id, 1.0 if id != "repeater" else -5.0, 0.06)
	G.fx.flare(mouth, Color(1.0, 0.8, 0.45), 4.0, 15.0)
	if id != "repeater": G.fx.smoke(mouth + aim() * 0.8, aim() * 4.0, 14 if id == "musket" else 22)
	if id == "blunder": throw(-aim() * 3.0)
	for p in w.pellets:
		var s: float = w.spread * (1.0 - zoom * 0.9) * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.03)
		var b := cam.global_transform.basis
		var dir := (aim() + b.x * randfn(0, s) + b.y * randfn(0, s)).normalized()
		_ball(from, dir, w, w.dmg * power, mouth, p % 3 == 0)
	# the whole country hears a gun
	for f: Foe in G.main.foes:
		if not f.dead and f.position.distance_to(position) < 30.0: f.aware = true
	if mags[id] <= 0 and not w.has("auto") and count(w.ammo) > 0: wait = maxf(wait, 0.3)


func _ball(from: Vector3, dir: Vector3, w: Dictionary, dmg: float, mouth: Vector3, trace: bool) -> void:
	var far: float = w.get("range", 130.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * far, 1)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(q)
	var stop: float = far if hit.is_empty() else from.distance_to(hit.position)
	var g := G.world.ground_ray(from, dir, stop)
	var end := minf(stop, g)
	var hits := []
	for f: Foe in G.main.foes:
		if f.dead: continue
		# a flat sprite is hit where it is seen: an upright pill as wide as its picture
		var lo := f.position + Vector3(0, f.r * 0.7, 0)
		var hi := f.position + Vector3(0, maxf(f.d.h - f.r * 0.6, f.r), 0)
		var pts := Geometry3D.get_closest_points_between_segments(from, from + dir * end, lo, hi)
		if pts[0].distance_to(pts[1]) < f.r * 1.05 + 0.08: hits.append([from.distance_to(pts[0]), f, pts[0]])
	hits.sort_custom(func(a, b): return a[0] < b[0])
	var left: int = w.pierce
	for h in hits:
		if left <= 0: break
		left -= 1
		end = h[0]
		var f: Foe = h[1]
		var head: bool = h[2].y > f.position.y + f.d.h * 0.78
		var fall := 1.0 if not w.has("range") else clampf(1.25 - h[0] / w.range, 0.35, 1.0)
		if w.has("burst"): G.fx.burst(h[2] - dir * 0.3, w.burst, dmg * 0.35, self, true)
		f.hurt(dmg * fall * (1.6 if head and w.pellets == 1 else 1.0), from, self)
		if f.dead and (f.d.has("heavy") or w.pellets > 1): G.main.freeze(0.05)
	if left > 0:
		end = minf(stop, g)
		var p := from + dir * end
		if end < far:
			if w.has("burst"): G.fx.burst(p - dir * 0.2, w.burst, dmg * 0.35, self, true)
			for i in 4: G.fx.bit(p, Vector3(randf_range(-1, 1), randf_range(1, 3), randf_range(-1, 1)), Color(0.5, 0.42, 0.3), 0.07, 0.5)
			if not hit.is_empty() and g >= stop and hit.collider is Thing and not hit.collider.built: hit.collider.hurt(dmg, from, self)
	if trace: G.fx.tracer(mouth, from + dir * end, Color(1.0, 0.9, 0.6) if not w.has("burst") else Color(1.0, 0.7, 0.3))


func cry() -> void:
	if cry_cd > 0.0 or dead: return
	cry_cd = 24.0
	Sfx.say("taunt_%d" % randi_range(1, 8), true)
	breath = max_breath()
	winded = false
	grin = 2.0
	shake(0.25)
	G.hud.flash(Color(1, 0.85, 0.4, 0.25))
	for f: Foe in G.main.foes:
		if not f.dead and f.position.distance_to(position) < 13.0 and not f.d.has("boss"):
			f.charging = 0.0
			f._go("hurt")
			f.t = -0.9
			f.push = (f.position - position).normalized() * 8.0


func hurt(d: float, from: Vector3, _by: Node = null, inside := false) -> void:
	if dead: return
	if not inside: d *= G.main.rule("harm")
	if not inside and armour > 0.0:
		var k := minf(armour, d * 0.5)
		armour -= k
		d -= k
	hp -= d
	pain = minf(1.0, pain + 0.25 + d * 0.02)
	shake(minf(0.35, d * 0.012))
	if from != position: G.hud.struck_from(from)
	Sfx.ui("melee", -6.0, 0.15)
	if hp < 30.0 and randf() < 0.3: Sfx.say("under_attack")
	if hp <= 0.0:
		hp = 0.0
		dead = true
		lamp.visible = false
		stop_building()
		Sfx.ui("human_death", 2.0)
		G.main.player_died()


# --- building -------------------------------------------------------------------------------------------------------

func start_building(k: String) -> void:
	stop_building()
	building = k
	ghost = Node3D.new()
	G.world.add_child(ghost)
	var b: Dictionary = Data.BUILDS[k]
	if b.has("sprite"): ghost.add_child(Bill.sprite("res://assets/props/%s.png" % b.sprite, Thing.HEIGHT[k]))
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in Thing.parts_of(k): Bill.box(st, p[0], p[1])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = Bill.solid(b.tex).duplicate()
		mi.material_override.set_shader_parameter("ghost", 1.0)
		ghost.add_child(mi)
	wait = 0.25


func stop_building() -> void:
	building = ""
	if is_instance_valid(ghost): ghost.queue_free()
	ghost = null


func _plan(free: bool) -> void:
	var from := cam.global_position
	var dir := aim()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 7.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var far := 7.0 if hit.is_empty() else from.distance_to(hit.position)
	var g := G.world.ground_ray(from, dir, far)
	var p := from + dir * minf(far, g)
	if g >= 7.0 and hit.is_empty():
		p = from + dir * 5.0
		p.y = G.world.ground(p.x, p.z)
	if free and Input.is_action_just_pressed("reload"): turn = (turn + 1) % 4
	var quarter := posmod(roundi(yaw / (PI * 0.5)) + turn, 4)
	var b: Dictionary = Data.BUILDS[building]
	var at := p
	if not b.has("sprite") and building != "spikes":
		# the three metre grid that lets walls and floors meet
		var cx := floorf(p.x / 3.0) * 3.0 + 1.5
		var cz := floorf(p.z / 3.0) * 3.0 + 1.5
		var base := _base(cx, cz, p.y)
		if building in ["floor", "stairs"]:
			at = Vector3(cx, base if building == "stairs" else base, cz)
			if building == "floor" and hit and hit.collider is Thing and hit.collider.kind in ["wall", "stone_wall", "doorway", "palisade", "stairs"] and dir.y > -0.25:
				at.y = hit.collider.position.y + 3.0      # an upper floor on top of the walls
		else:
			var dx := p.x - cx
			var dz := p.z - cz
			if quarter % 2 == 0: at = Vector3(cx, base, cz + (1.5 if dz > 0.0 else -1.5))
			else: at = Vector3(cx + (1.5 if dx > 0.0 else -1.5), base, cz)
			if hit and hit.collider is Thing and hit.collider.kind in ["wall", "stone_wall", "doorway", "palisade"] and dir.y > 0.1:
				at = hit.collider.position + Vector3(0, 3, 0)
				quarter = roundi(hit.collider.rotation.y / (PI * 0.5))
	elif hit.is_empty() or g < far: at.y = G.world.ground(at.x, at.z)
	ghost_at = Transform3D(Basis(Vector3.UP, quarter * PI * 0.5), at)
	ghost.transform = ghost_at
	ghost_ok = can_pay(b.cost) and at.y > 0.8 and position.distance_to(at) > (1.0 if building != "floor" else 0.0)
	for o: Thing in get_tree().get_nodes_in_group("things"):
		if o.position.distance_to(at) < (0.3 if not b.has("sprite") else 0.9) and (o.kind == building or b.has("sprite")) and absf(angle_difference(o.rotation.y, quarter * PI * 0.5)) < 0.1: ghost_ok = false
	var c := Color(0.6, 1.0, 0.6) if ghost_ok else Color(1.0, 0.35, 0.3)
	ghost.get_child(0).material_override.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	if not free or wait > 0.0: return
	if Input.is_action_just_pressed("alt"):
		stop_building()
		return
	if Input.is_action_just_pressed("fire"):
		if not ghost_ok:
			Sfx.ui("ui_error", -6.0)
			if not can_pay(b.cost): G.hud.toast("Not enough to build that")
			return
		pay(b.cost)
		G.main.raise_build(building, at, quarter * PI * 0.5)
		gain(3)
		wait = 0.2
		if not can_pay(b.cost): G.hud.toast("That was the last you could afford")


## Height at which a piece in this field stands: a floor already there, or the highest corner of the ground.
func _base(cx: float, cz: float, y: float) -> float:
	var best := -99.0
	for o: Thing in get_tree().get_nodes_in_group("things"):
		if o.kind == "floor" and absf(o.position.x - cx) < 1.6 and absf(o.position.z - cz) < 1.6 and absf(o.position.y - y) < 1.7:
			if absf(o.position.y - y) < absf(best - y): best = o.position.y
	if best > -90.0: return best
	# line up with a floor or wall next door, if it is near in height
	var g := -99.0
	for a in [-1.3, 1.3]:
		for b in [-1.3, 1.3]: g = maxf(g, G.world.ground(cx + a, cz + b))
	for o: Thing in get_tree().get_nodes_in_group("things"):
		if o.built and not Data.BUILDS[o.kind].has("sprite") and o.kind != "spikes" and Vector2(o.position.x - cx, o.position.z - cz).length() < 3.4:
			if absf(o.position.y - g) < 1.3: return o.position.y
	return g + 0.1


# --- remembering ----------------------------------------------------------------------------------------------------

func save() -> Dictionary:
	return {"at": position, "yaw": yaw, "hp": hp, "armour": armour, "food": food, "water": water, "xp": xp, "skills": skills, "bag": bag,
		"slot": slot, "mags": mags, "prayed": prayed, "spawn": spawn, "kills": kills}


func load_from(s: Dictionary) -> void:
	position = s.at
	for k in ["yaw", "hp", "armour", "food", "water", "xp", "skills", "bag", "slot", "mags", "prayed", "spawn", "kills"]: set(k, s[k])
