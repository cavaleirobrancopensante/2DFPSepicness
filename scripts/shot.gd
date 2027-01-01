class_name Shot
extends Node3D
## Anything that flies slowly enough to be dodged: spit, musket balls of the rebels, and your own powder kegs.

var kind := "acid"
var vel := Vector3.ZERO
var dmg := 10.0
var who: Node
var t := 0.0
var s: MeshInstance3D


static func loose(k: String, from: Vector3, v: Vector3, d: float, w: Node) -> Shot:
	var o := Shot.new()
	o.kind = k
	o.position = from
	o.vel = v
	o.dmg = d
	o.who = w
	match k:
		"acid": o.s = Bill.sprite("res://assets/fx/acid_ball.png", 0.42, 1, 1.0, true)
		"keg": o.s = Bill.sprite("res://assets/fx/keg.png", 0.55, 7, 0.15, true)
		_: o.s = Bill.sprite("res://assets/icons/lead.png", 0.16, 1, 0.5, true)
	o.add_child(o.s)
	G.world.add_child(o)
	return o


func _physics_process(dt: float) -> void:
	t += dt
	if t > 6.0:
		queue_free()
		return
	if kind != "ball": vel.y -= (15.0 if kind == "keg" else 5.0) * dt
	var step := vel * dt
	var q := PhysicsRayQueryParameters3D.create(position, position + step, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var ground := G.world.ground(position.x + step.x, position.z + step.z)
	if kind == "keg":
		s.material_override.set_shader_parameter("frame", float(int(t * 12.0) % 7))
		if randf() < 0.6: G.fx.bit(position + Vector3(0, 0.3, 0), Vector3(randf_range(-1, 1), 2, randf_range(-1, 1)), Color(1, 0.8, 0.3), 0.05, 0.25, 4.0, false)
		for f: Foe in G.main.foes:
			if not f.dead and t > 0.1 and f.middle().distance_to(position) < f.r + 0.6: t = 9.0
		if t > 1.7:
			G.fx.burst(position, Data.WEAPONS.keg.burst, dmg, G.player)
			queue_free()
			return
		if hit:
			vel = vel.bounce(hit.normal) * 0.4
			return
		if position.y + step.y < ground + 0.25:
			vel = Vector3(vel.x * 0.6, absf(vel.y) * 0.35, vel.z * 0.6)
			position.y = ground + 0.26
			return
		position += step
		return
	if kind == "acid" and randf() < 0.5: G.fx.bit(position, Vector3.ZERO, Color(0.5, 0.95, 0.15), 0.08, 0.3, 5.0, false)
	var struck: Node = null
	if G.player and not G.player.dead and (G.player.position + Vector3(0, 1.0, 0)).distance_to(position) < 0.95: struck = G.player
	if struck == null:
		for f: Foe in G.main.foes:
			if f != who and not f.dead and f.side != (who.side if is_instance_valid(who) else "") and f.middle().distance_to(position) < f.r + 0.5: struck = f
	if struck or hit or position.y + step.y < ground:
		if struck: struck.hurt(dmg, position - vel.normalized() * 2.0, who if is_instance_valid(who) else null)
		elif hit and hit.collider is Thing and hit.collider.built: hit.collider.hurt(dmg, position)
		if kind == "acid":
			G.fx.strip("acid_splash", 5, position, 1.5, 18.0, 0.9)
			G.fx.blood(position, Vector3.ZERO, 8, false, true)
			Sfx.at("spit_hit", position, -4.0)
		else: G.fx.smoke(position, Vector3.ZERO, 4, Color(0.6, 0.55, 0.45))
		queue_free()
		return
	position += step
