extends "res://test/check.gd"
func ring(c: Vector3, gap: bool, n := 3) -> void:
	for i in n:
		for s in [-1, 1]:
			var o := (i - (n - 1) * 0.5) * 3.0
			var e := n * 1.5
			if not (gap and i == n / 2 and s == -1): m.raise_build("wall", Vector3(c.x + o, c.y, c.z + s * e), 0.0, true)
			m.raise_build("wall", Vector3(c.x + s * e, c.y, c.z + o), PI * 0.5, true)

func _ready() -> void:
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await steps(5)
	m.new_game(7)
	m.opts.touch = false
	var p: Player = G.player
	for c in [["raptor", true], ["clock", true], ["raptor", false], ["brute", true], ["raptor_far", true]]:
		calm()
		for o in get_tree().get_nodes_in_group("things"): if o.built: o.queue_free()
		await steps(3)
		var v: Vector2 = World.PLACES.village.at + Vector2(-2, 17)
		stand(Vector3(v.x, 0, v.y))
		var at := Vector3(p.position.x, G.world.ground(p.position.x, p.position.z), p.position.z)
		ring(at, c[1])
		await steps(5)
		var walls := 0
		for o in get_tree().get_nodes_in_group("things"): if o.built: walls += 1
		# always from the side away from the gap
		var far := 50.0 if c[0] == "raptor_far" else 14.0
		var q := at + Vector3(0, 0, far)
		q.y = G.world.ground(q.x, q.z)
		var f := Foe.spawn(c[0].replace("_far", ""), q)
		f.aware = true; f.hunter = true
		p.hp = 1000.0
		var t := 0
		while p.hp > 995.0 and t < 5400:
			await steps(1)
			p.velocity = Vector3.ZERO
			t += 1
		var left := 0
		for o in get_tree().get_nodes_in_group("things"): if o.built: left += 1
		ok("%s, %s: reached you in %.1f s, %d of %d walls broken" % [c[0], "one gap" if c[1] else "no gap", t / 60.0, walls - left, walls], t < 5400 and (left == walls if c[1] and c[0] != "brute" else true))
	print("PASSED" if bad == 0 else "FAILED: %d" % bad)
	get_tree().quit(1 if bad else 0)
