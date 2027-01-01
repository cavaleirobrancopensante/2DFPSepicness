extends Node
## Takes pictures of the game for a look:  godot --path . res://test/shots.tscn -- OUTDIR
var m
var out := "/tmp"

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): out = a
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await wait(0.6)
	await snap("menu")
	m.new_game(7)
	m.opts.touch = false
	await wait(0.5)
	await snap("start")
	go("village", Vector2(3, 24), 0.0, 0.0)
	await wait(1.2)
	await snap("village")
	m.hud.story[1] = 0.0
	go("rebels", Vector2(-24, 0), -PI * 0.5, 0.0)
	await wait(1.5)
	await snap("rebels")
	G.player.take("repeater", 1); G.player.mags.repeater = 30; G.player.take("bolts", 200)
	G.player.hp = 100
	go("foundry", Vector2(0, 24), 0.0, 0.0)
	G.player.slot = slot_of("repeater")
	await wait(1.2)
	Input.action_press("fire")
	await wait(0.35)
	await snap("foundry")
	await wait(1.0)
	await snap("foundry2")
	Input.action_release("fire")
	G.player.hp = 100; G.player.dead = false
	go("nest", Vector2(10, 21), 0.45, 0.05)
	await wait(1.2)
	await snap("nest")
	go("tower", Vector2(0, 16), 0.0, 0.0)
	await wait(1.0)
	await snap("tower")
	go("farm", Vector2(0, 26), 0.0, 0.0)
	await wait(1.0)
	await snap("farm")
	for f in m.foes: f.queue_free()
	m.foes = []
	G.player.hp = 100; G.player.dead = false
	var b = G.player.position
	for e in [["wood", 50], ["stone", 50], ["fibre", 20], ["ore", 9], ["claw", 6], ["cog", 8], ["ingot", 6]]: G.player.take(e[0], e[1])
	m.hud.open_bag()
	await wait(0.2)
	await snap("bag")
	m.hud.tab = "build"
	await wait(0.1)
	await snap("build")
	m.hud.tab = "skills"
	await wait(0.1)
	await snap("skills")
	m.hud.close()
	m.hud.open("map")
	await wait(0.1)
	await snap("map")
	m.hud.close()
	m.clock = 21.5 / 24.0
	m.nights = 3
	m.warned = 0
	go("village", Vector2(-3, 10), 0.3, 0.0)
	await wait(4.0)
	G.player.hp = 100; G.player.dead = false; G.player.slot = slot_of("musket")
	await snap("night")
	get_tree().quit()

func slot_of(id: String) -> int:
	for i in 8: if not G.player.bag[i].is_empty() and G.player.bag[i].id == id: return i
	return 0

func go(k: String, off: Vector2, yaw: float, pitch: float) -> void:
	var p: Vector2 = World.PLACES[k].at + off
	G.player.position = Vector3(p.x, m.world.ground(p.x, p.y) + 0.1, p.y)
	G.player.velocity = Vector3.ZERO
	G.player.yaw = yaw; G.player.pitch = pitch

func wait(s: float) -> void: await get_tree().create_timer(s).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n, " foes ", m.foes.size(), " fps ", Engine.get_frames_per_second())
