class_name Drop
extends Node3D
## Something lying on the ground.  Walk over it.

var id := ""
var n := 1
var vel := Vector3.ZERO
var t := 0.0
var s: MeshInstance3D
var told := 0.0


static func put(what: String, count: int, at: Vector3, v := Vector3.ZERO) -> void:
	var d := Drop.new()
	d.id = what
	d.n = count
	d.position = at
	d.vel = v
	G.world.add_child(d)
	G.main.drops.append(d)


func _ready() -> void:
	s = Bill.sprite("res://assets/icons/%s.png" % ("hide" if id == "armour" else id), 0.62, 1, 0.25)
	add_child(s)


func _process(dt: float) -> void:
	t += dt
	told -= dt
	if vel != Vector3.ZERO:
		vel.y -= 16.0 * dt
		position += vel * dt
		var g := G.world.ground(position.x, position.z) + 0.1
		var q := PhysicsRayQueryParameters3D.create(position + Vector3(0, 0.6, 0), position - Vector3(0, 0.1, 0), 1)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if h: g = maxf(g, h.position.y + 0.05)
		if position.y < g and vel.y < 0.0:
			position.y = g
			vel = Vector3.ZERO
	else: s.position.y = 0.1 + sin(t * 3.0) * 0.07
	if t > 0.5 and G.player and not G.player.dead:
		var d := G.player.position.distance_to(position)
		if d < 1.9:
			var left: int = G.player.take(id, n)
			if left < n: Sfx.ui("ui_toggle", -6.0, 0.1)
			n = left
			if n <= 0: _gone()
			elif told <= 0.0:
				told = 4.0
				G.hud.toast("Your pack is full")
		elif d < 3.6 and G.player.room(id): position = position.move_toward(G.player.position, dt * 7.0)
	if t > 420.0: _gone()


func _gone() -> void:
	G.main.drops.erase(self)
	queue_free()
