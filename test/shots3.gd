extends "res://test/shots.gd"
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): out = a
	m = load("res://main.tscn").instantiate()
	add_child(m)
	m.begin(7, 1)
	print("old island: %d grow, village %s" % [m.world.growth.size(), World.PLACES.village.at])
	m.clear()
	await wait(0.3)
	m.hud.open("new")
	await wait(0.3); await snap("n1")
	m.new_game(12345); m.opts.touch = false
	await wait(0.6); await snap("n2")
	m.hud.open("map"); await wait(0.2); await snap("n3"); m.hud.close()
	var t: Vector2 = World.PLACES.tower.at
	var v: Vector2 = (World.PLACES.village.at - t).normalized()
	go("tower", v * 24.0, atan2(v.x, v.y), 0.1)
	await wait(1.0); await snap("n4")
	get_tree().quit()
