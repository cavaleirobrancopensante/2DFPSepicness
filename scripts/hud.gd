class_name Hud
extends Control
## Everything painted on the glass: the weapon in hand, the bar with the face, the pack, and every menu.

const GOLD := Color(0.95, 0.78, 0.42)
const PALE := Color(0.93, 0.87, 0.76)
const DIM := Color(0.66, 0.58, 0.48)
const RED := Color(0.86, 0.2, 0.15)

var screen := ""
var tab := "pack"
var title: Font
var body: Font
var panel: StyleBoxTexture
var card: StyleBoxTexture
var spots: Array = []          # what can be clicked in this picture: rect, callable
var mouse := Vector2.ZERO
var toasts: Array = []
var head := ["", "", 0.0]
var story := ["", 0.0]
var place := ""
var place_t := 0.0
var xp_shown := 0.0
var tint := Color(0, 0, 0, 0)
var black := 0.0
var blows: Array = []
var chosen := -1
var box: Thing
var tex := {}
var t := 0.0
var back_to := "menu"
var sway := Vector2.ZERO
var last_yaw := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	title = load("res://assets/fonts/Cinzel.ttf")
	body = load("res://assets/fonts/AlegreyaSans-Bold.ttf")
	panel = _style("crown_panel")
	card = _style("crown_card")


func _style(n: String) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://assets/hud/%s.png" % n)
	s.set_texture_margin_all(26)
	return s


func pic(path: String) -> Texture2D:
	if not tex.has(path): tex[path] = load("res://assets/%s.png" % path)
	return tex[path]


func busy() -> bool: return screen != ""


func open(s: String) -> void:
	screen = s
	chosen = -1
	mouse_filter = Control.MOUSE_FILTER_STOP


func open_bag(o: Thing = null) -> void:
	box = o if o and o.built and o.kind == "chest" else null
	if box: tab = "pack"
	G.main.release()
	open("bag")


func close() -> void:
	screen = ""
	box = null
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func toast(s: String, c := PALE) -> void:
	if not toasts.is_empty() and toasts[-1][0] == s:
		toasts[-1][1] = 3.5
		return
	toasts.append([s, 3.5, c, "", 0])
	if toasts.size() > 7: toasts.pop_front()


func took(id: String, n: int) -> void:
	for e in toasts:
		if e[3] == id:
			e[4] += n
			e[1] = 2.6
			e[0] = "+%d %s" % [e[4], Data.ITEMS[id][0]]
			return
	toasts.append(["+%d %s" % [n, Data.ITEMS[id][0]], 2.6, PALE, id, n])
	if toasts.size() > 7: toasts.pop_front()


func headline(a: String, b: String) -> void: head = [a, b, 5.0]
func tale(s: String) -> void: story = [s, 13.0]
func flash(c: Color) -> void: tint = c
func fade() -> void: black = 1.0


func here(k: String) -> void:
	if k == place: return
	place = k
	place_t = 3.5 if k != "" else 0.0


func struck_from(p: Vector3) -> void:
	blows.append([p, 1.0])
	if blows.size() > 5: blows.pop_front()


func _process(dt: float) -> void:
	t += dt
	for i in range(toasts.size() - 1, -1, -1):
		toasts[i][1] -= dt
		if toasts[i][1] <= 0.0: toasts.remove_at(i)
	head[2] = maxf(0.0, head[2] - dt)
	story[1] = maxf(0.0, story[1] - dt)
	place_t = maxf(0.0, place_t - dt)
	xp_shown = maxf(0.0, xp_shown - dt)
	tint.a = maxf(0.0, tint.a - dt * 0.5)
	black = maxf(0.0, black - dt * 0.5)
	for i in range(blows.size() - 1, -1, -1):
		blows[i][1] -= dt
		if blows[i][1] <= 0.0: blows.remove_at(i)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse: mouse = e.position
	if screen == "": return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in range(spots.size() - 1, -1, -1):
			if spots[i][0].has_point(e.position):
				spots[i][1].call()
				break
		accept_event()


# --- small brushes --------------------------------------------------------------------------------------------------

func say(s: String, p: Vector2, px := 20, c := PALE, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, f: Font = null) -> void:
	if f == null: f = body
	draw_string_outline(f, p, s, al, w, px, 5, Color(0.05, 0.02, 0.01, 0.85 * c.a))
	draw_string(f, p, s, al, w, px, c)


func button(r: Rect2, s: String, cb: Callable, on := true, lit := false, px := 22) -> void:
	var hot: bool = on and r.has_point(mouse) and not G.main.opts.touch
	draw_rect(r, Color(0.24, 0.12, 0.07, 0.95) if hot else (Color(0.3, 0.17, 0.07, 0.95) if lit else Color(0.1, 0.055, 0.035, 0.92)))
	draw_rect(r, GOLD if hot or lit else Color(0.5, 0.33, 0.16), false, 2.0)
	say(s, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + px * 0.34), px, (GOLD if hot or lit else PALE) if on else Color(DIM, 0.6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if on: spots.append([r, func(): Sfx.ui("ui_click", -6.0); cb.call()])


func icon(r: Rect2, id: String, n: int, fade_to := 1.0) -> void:
	draw_texture_rect(Data.icon(id), r.grow(-3), false, Color(1, 1, 1, fade_to))
	if n > 1: say(str(n), Vector2(r.position.x, r.end.y - 3), 16, Color(PALE, fade_to), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 3)


func cell(r: Rect2, b: Dictionary, lit := false) -> void:
	draw_rect(r, Color(0.07, 0.04, 0.03, 0.85))
	draw_rect(r, GOLD if lit else Color(0.42, 0.28, 0.14), false, 2.0)
	if not b.is_empty(): icon(r, b.id, b.n)


func meter(r: Rect2, k: float, c: Color, s: String) -> void:
	draw_rect(r, Color(0.05, 0.03, 0.02, 0.9))
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4) * clampf(k, 0, 1), r.size.y - 4)), c if k > 0.25 or fmod(t, 0.6) < 0.35 else Color(1, 0.9, 0.8))
	draw_rect(r, Color(0.42, 0.28, 0.14), false, 1.0)
	say(s, r.position + Vector2(6, r.size.y - 4), 14, PALE)


# --- the picture ----------------------------------------------------------------------------------------------------

func _draw() -> void:
	spots.clear()
	if G.main.playing and screen not in ["win"]: _play()
	match screen:
		"menu": _menu()
		"new": _new()
		"options": _options()
		"help": _help()
		"pause": _pause()
		"bag": _bag()
		"map": _map()
		"death": _death()
		"win": _win()


func _play() -> void:
	var p := G.player
	var W := size.x
	var H := size.y
	if not p.dead: _weapon(p, W, H)
	if p.pain > 0.0: _edge(Color(0.7, 0.02, 0.02, p.pain * 0.55))
	elif p.hp < 30.0: _edge(Color(0.6, 0.02, 0.02, 0.18 + 0.12 * sin(t * 5.0)))
	if tint.a > 0.0: draw_rect(Rect2(Vector2.ZERO, size), tint)
	if p.dead: draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.0, 0.0, 0.35))
	var mid := size * 0.5
	if not busy() and not p.dead:
		for b in blows:
			var v: Vector3 = b[0] - p.position
			var a := atan2(v.x, v.z) - p.yaw + PI
			var d := Vector2(-sin(a), -cos(a)) * Vector2(-1, 1)
			var o := d.orthogonal()
			draw_colored_polygon([mid + d * 128 , mid + d * 104 + o * 26, mid + d * 104 - o * 26], Color(0.9, 0.1, 0.05, b[1] * 0.8))
		if p.building == "":
			var g := 5.0 + Vector2(p.velocity.x, p.velocity.z).length() * 0.7 + (10.0 if p.since < 0.12 else 0.0)
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(mid + d * g, mid + d * (g + 8), Color(0, 0, 0, 0.6), 4.0)
				draw_line(mid + d * (g + 1), mid + d * (g + 7), Color(1, 0.92, 0.75, 0.9), 2.0)
		if p.building != "":
			var b: Dictionary = Data.BUILDS[p.building]
			var s := "%s   " % b.name
			for id in b.cost: s += "%s %d/%d   " % [Data.ITEMS[id][0], p.count(id), b.cost[id]]
			say(s, Vector2(0, mid.y + 96), 22, GOLD if p.ghost_ok else RED, HORIZONTAL_ALIGNMENT_CENTER, W)
			say("Fire: build    R: turn    Right button: stop" if not G.main.opts.touch else "FIRE builds, LOAD turns, AIM stops", Vector2(0, mid.y + 122), 18, DIM, HORIZONTAL_ALIGNMENT_CENTER, W)
		elif is_instance_valid(p.looking):
			var l := p.looking.label()
			if l != "": say(("[E]  " if not G.main.opts.touch else "") + l, Vector2(0, mid.y + 74), 23, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
			if p.looking.built and p.looking.hp < p.looking.full: say("%d%% sound" % int(p.looking.hp / p.looking.full * 100), Vector2(0, mid.y + 98), 17, DIM, HORIZONTAL_ALIGNMENT_CENTER, W)
	_bar(p, W, H)
	# what was picked up, what was said
	var y := H * 0.40
	for e in toasts:
		var c: Color = e[2]
		c.a = minf(1.0, e[1])
		if e[3] != "": draw_texture_rect(Data.icon(e[3]), Rect2(18, y - 19, 26, 26), false, Color(1, 1, 1, c.a))
		say(e[0], Vector2(50 if e[3] != "" else 22, y), 20, c)
		y += 28
	_compass(p, W)
	if not busy():
		y = 34.0
		for k in G.main.DEEDS:
			var done: bool = G.main.deeds.has(k)
			if done and G.main.clock - float(G.main.deeds[k]) > 0.03: continue
			say(("✓ " if done else "• ") + G.main.deed_text(k), Vector2(18, y), 17, Color(0.6, 0.85, 0.5) if done else Color(PALE, 0.85))
			y += 23
	if is_instance_valid(G.main.boss) and not G.main.boss.dead:
		var r := Rect2(W * 0.5 - 260, 78, 520, 20)
		say("THE TYRANT", Vector2(0, 72), 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W, title)
		draw_rect(r, Color(0.05, 0.02, 0.02, 0.9))
		draw_rect(Rect2(r.position + Vector2(3, 3), Vector2((r.size.x - 6) * clampf(G.main.boss.hp / G.main.boss.full, 0, 1), 14)), RED)
		draw_rect(r, GOLD, false, 2.0)
	if head[2] > 0.0:
		var a := minf(1.0, head[2])
		say(head[0], Vector2(0, H * 0.26), 52, Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, W, title)
		say(head[1], Vector2(0, H * 0.26 + 36), 24, Color(PALE, a), HORIZONTAL_ALIGNMENT_CENTER, W)
	elif place_t > 0.0 and place != "": say(World.PLACES[place].name, Vector2(0, H * 0.24), 38, Color(PALE, minf(1.0, place_t)), HORIZONTAL_ALIGNMENT_CENTER, W, title)
	if story[1] > 0.0 and not busy():
		var w := minf(760.0, W - 80)
		draw_multiline_string_outline(body, Vector2(W * 0.5 - w * 0.5, H * 0.62), story[0], HORIZONTAL_ALIGNMENT_CENTER, w, 24, -1, 6, Color(0, 0, 0, 0.8 * minf(1.0, story[1])))
		draw_multiline_string(body, Vector2(W * 0.5 - w * 0.5, H * 0.62), story[0], HORIZONTAL_ALIGNMENT_CENTER, w, 24, -1, Color(PALE, minf(1.0, story[1])))
	if G.main.opts.touch and not busy() and not p.dead: _pads()
	if black > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, black))


func _edge(c: Color) -> void:
	var n := Color(c, 0.0)
	var q := Vector2(size.x * 0.22, size.y * 0.3)
	var W := size.x
	var H := size.y
	draw_polygon([Vector2(0, 0), Vector2(W, 0), Vector2(W - q.x, q.y), Vector2(q.x, q.y)], [c, c, n, n])
	draw_polygon([Vector2(0, H), Vector2(W, H), Vector2(W - q.x, H - q.y), Vector2(q.x, H - q.y)], [c, c, n, n])
	draw_polygon([Vector2(0, 0), Vector2(0, H), Vector2(q.x, H - q.y), Vector2(q.x, q.y)], [c, c, n, n])
	draw_polygon([Vector2(W, 0), Vector2(W, H), Vector2(W - q.x, H - q.y), Vector2(W - q.x, q.y)], [c, c, n, n])


func _weapon(p: Player, W: float, H: float) -> void:
	if p.building != "": return
	var id := p.holding()
	if id == "": return
	var turn := angle_difference(last_yaw, p.yaw)
	last_yaw = p.yaw
	sway = sway.lerp(Vector2(clampf(turn * 260.0, -40, 40), clampf(p.velocity.y * 1.6, -26, 26)), 0.18)
	var run := clampf(Vector2(p.velocity.x, p.velocity.z).length() / 8.0, 0.0, 1.2)
	var off := Vector2(cos(p.bob) * 15.0, absf(sin(p.bob)) * 13.0) * run + sway
	off.y += p.raise * p.raise * 190.0
	var w: Dictionary = Data.WEAPONS.get(id, {})
	var floor_y := H - 74.0        # the bar covers what lies below
	if w.get("kind") == "gun":
		var f := 0
		if p.reload > 0.0: f = 3
		elif p.since < 0.07: f = 1
		elif p.since < (0.24 if id != "repeater" else 0.1): f = 2
		var tx := pic("weapons/%s_%d" % [id, f])
		var k := H / 720.0 * (2.75 if id != "repeater" else 2.45)
		if id == "repeater" and f == 1 and int(t * 30.0) % 2 == 0: k *= 1.02
		var s := tx.get_size() * k
		if f == 3:
			var q := 1.0 - p.reload / p.reload_full
			off.y += absf(sin(q * PI * 3.0)) * 24.0
			off.x += sin(q * PI * 6.0) * 7.0
		elif f == 1: off.y += 14.0
		elif f == 2: off.y += 26.0
		off.x -= p.zoom * 0.0
		off.y += (10.0 if id != "repeater" else 48.0) - p.zoom * 12.0
		draw_texture_rect(tx, Rect2(Vector2(W * 0.5 - s.x * 0.5, floor_y - s.y) + off, s), false, _light())
	elif w.get("kind") == "melee" and id != "torch":
		var hit := p.since < 0.2
		var tx := pic("weapons/%s_%d" % [id, 1 if hit else 0])
		var k := H / 720.0 * 2.9
		var s := tx.get_size() * k
		if hit:
			var q := p.since / 0.2
			off += Vector2(lerpf(90.0, -190.0, q), lerpf(-30.0, 50.0, q))
		elif p.since < 0.36: off += Vector2(-60, 90) * (1.0 - (p.since - 0.2) / 0.16)
		draw_texture_rect(tx, Rect2(Vector2(W * 0.5 - s.x * 0.18, floor_y - s.y + 40) + off, s), false, _light())
	else:
		var tx := Data.icon(id)
		var s := Vector2(1, 1) * 48.0 * H / 720.0 * 4.0
		if p.since < 0.25 and id == "torch": off += Vector2(-80, 30)
		draw_texture_rect(tx, Rect2(Vector2(W * 0.63, floor_y - s.y * 0.86) + off, s), false, Color.WHITE if id == "torch" else _light())


func _light() -> Color:
	var m: Node = G.main
	var d := smoothstep(4.5, 7.5, m.hour()) * (1.0 - smoothstep(18.0, 20.5, m.hour()))
	var c := Color(0.5, 0.53, 0.7).lerp(Color.WHITE, d)
	return c if G.player.since > 0.1 or Data.WEAPONS.get(G.player.holding(), {}).get("kind") != "gun" else Color(1, 0.96, 0.85)


func _belt_rect(i: int) -> Rect2:
	var bw := minf(size.x - 16.0, 1180.0)
	return Rect2((size.x - bw) * 0.5 + 24 + i * 51, size.y - 70, 48, 48)


func belt_at(p: Vector2) -> int:
	for i in Player.BELT: if _belt_rect(i).grow(3).has_point(p): return i
	return -1


func _bar(p: Player, W: float, H: float) -> void:
	var bw := minf(W - 16.0, 1180.0)
	var x := (W - bw) * 0.5
	var y := H - 88.0
	draw_style_box(panel, Rect2(x, y, bw, 86))
	for i in Player.BELT:
		var r := _belt_rect(i)
		cell(r, p.bag[i], i == p.slot)
		say(str(i + 1), r.position + Vector2(4, 14), 13, Color(DIM, 0.9))
	# the face that tells how things stand
	var fx := x + bw * 0.5 + 62
	var k := p.hp / p.max_hp()
	var f := 0
	if p.dead: f = 7
	elif p.pain > 0.55: f = 2
	elif p.grin > 0.0: f = 6
	elif k < 0.25: f = 3
	elif k < 0.5: f = 2
	elif k < 0.75: f = 1
	elif p.glance < 0.0: f = 4
	elif p.glance > 0.0: f = 5
	var ft := pic("hud/face_%d" % f)
	draw_rect(Rect2(fx - 46, H - 124, 92, 120), Color(0.1, 0.05, 0.035))
	draw_texture_rect(ft, Rect2(fx - 45, H - 122, 90, 116), false)
	draw_rect(Rect2(fx - 47, H - 125, 94, 121), GOLD, false, 3.0)
	say(str(int(ceilf(p.hp))), Vector2(fx - 148, H - 32), 42, Color(1, 0.35, 0.26) if k < 0.3 else Color(0.95, 0.28, 0.2), HORIZONTAL_ALIGNMENT_RIGHT, 92, title)
	say("HEALTH", Vector2(fx - 148, H - 16), 13, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 92)
	say(str(int(ceilf(p.armour))), Vector2(fx + 54, H - 32), 42, Color(0.55, 0.75, 0.45) if p.armour > 0 else DIM, HORIZONTAL_ALIGNMENT_LEFT, -1, title)
	say("HIDE", Vector2(fx + 56, H - 16), 13, DIM)
	var mx := fx + 146
	meter(Rect2(mx, H - 72, 152, 16), p.food / 100.0, Color(0.72, 0.42, 0.14), "Food")
	meter(Rect2(mx, H - 53, 152, 16), p.water / 100.0, Color(0.2, 0.45, 0.72), "Water")
	meter(Rect2(mx, H - 34, 152, 16), p.breath / p.max_breath(), Color(0.45, 0.6, 0.28), "Breath")
	var ax := mx + 160
	var aw := x + bw - 26 - ax
	var w: Dictionary = Data.WEAPONS.get(p.holding(), {})
	if w.get("kind") == "gun":
		say("%d" % p.mags[p.holding()] if p.reload <= 0.0 else "···", Vector2(ax, H - 32), 42, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, aw, title)
		say("%d in the pouch" % p.count(w.ammo), Vector2(ax, H - 16), 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT, aw)
	elif p.holding() != "":
		say(str(p.bag[p.slot].n), Vector2(ax, H - 32), 42, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, aw, title)
		say(Data.ITEMS[p.holding()][0], Vector2(ax - 20, H - 16), 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT, aw + 20)
	if xp_shown > 0.0: say("%d experience" % p.xp, Vector2(0, H - 134), 18, Color(GOLD, minf(1.0, xp_shown)), HORIZONTAL_ALIGNMENT_RIGHT, W - 20)


func _compass(p: Player, W: float) -> void:
	var m: Node = G.main
	var r := Rect2(W - 236, 12, 224, 30)
	draw_rect(r, Color(0.05, 0.03, 0.02, 0.6))
	draw_rect(r, Color(0.42, 0.28, 0.14), false, 1.0)
	var mark := func(a: float, s: String, c: Color, px: int) -> void:
		var d := angle_difference(a, p.yaw) / 1.1
		if absf(d) < 0.95: say(s, Vector2(r.get_center().x + d * 112 - 30, r.position.y + 21), px, c, HORIZONTAL_ALIGNMENT_CENTER, 60)
	for e in [[0.0, "N"], [-PI * 0.5, "E"], [PI, "S"], [PI * 0.5, "W"]]: mark.call(e[0], e[1], PALE, 19)
	for k in ["village", "rebels", "foundry", "nest"]:
		if not m.deeds.has(k):
			var v: Vector2 = World.PLACES[k].at - Vector2(p.position.x, p.position.z)
			mark.call(atan2(-v.x, -v.y), "◆", RED if k != "village" else GOLD, 15)
	var h := int(m.hour())
	say("Day %d   %02d:%02d" % [m.day() + 1, h, int(fmod(m.hour(), 1.0) * 60)], Vector2(W - 236, 62), 17, Color(1, 0.55, 0.45) if m.is_night() else PALE, HORIZONTAL_ALIGNMENT_RIGHT, 224)


# --- fingers --------------------------------------------------------------------------------------------------------

func pad_rects() -> Array:
	var W := size.x
	var H := size.y
	var r := func(x: float, y: float, s: float) -> Rect2: return Rect2(W - x - s * 0.5, H - y - s * 0.5, s, s)
	var a := [["fire", r.call(120, 210, 116)], ["alt", r.call(236, 158, 74)], ["jump", r.call(52, 320, 78)], ["reload", r.call(236, 246, 70)],
		["cry", r.call(150, 318, 62)], ["bag", r.call(52, 100 + 320, 62)], ["build", r.call(128, 400, 62)], ["map", r.call(206, 400, 54)], ["pause", r.call(262, 690, 44)]]
	if is_instance_valid(G.player.looking): a.push_front(["use", Rect2(W * 0.5 - 75, H * 0.5 + 82, 150, 58)])
	return a


func _pads() -> void:
	var names := {"fire": "FIRE", "alt": "AIM", "jump": "JUMP", "reload": "LOAD", "cry": "CRY", "bag": "PACK", "build": "BUILD", "map": "MAP", "pause": "II", "use": "USE"}
	for b in pad_rects():
		var r: Rect2 = b[1]
		var on: bool = b[0] in G.main.pads.values()
		if b[0] == "use":
			draw_rect(r, Color(0.3, 0.17, 0.07, 0.75))
			draw_rect(r, GOLD, false, 2.0)
		else:
			draw_circle(r.get_center(), r.size.x * 0.5, Color(0.45, 0.25, 0.1, 0.6) if on else Color(0.1, 0.05, 0.03, 0.4))
			draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 28, Color(GOLD, 0.65), 2.0)
		say(names[b[0]], Vector2(r.position.x, r.get_center().y + 6), 17, Color(PALE, 0.85), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if G.main.stick_id >= 0:
		draw_arc(G.main.stick_from, 80, 0, TAU, 32, Color(PALE, 0.35), 3.0)
		draw_circle(G.main.stick_from + (G.main.stick_at - G.main.stick_from).limit_length(80), 30, Color(PALE, 0.35))


# --- screens --------------------------------------------------------------------------------------------------------

func _veil(a := 0.72) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.015, 0.01, a))


func _backdrop() -> void:
	if not tex.has("menu"): tex["menu"] = load("res://assets/hud/menu.jpg")
	var i: Texture2D = tex["menu"]
	var k := maxf(size.x / i.get_width(), size.y / i.get_height())
	var s := i.get_size() * k
	draw_texture_rect(i, Rect2((size - s) * 0.5, s), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.01, 0.01, 0.35))


func _menu() -> void:
	_backdrop()
	var W := size.x
	var H := size.y
	say("2D FPS EPICNESS", Vector2(0, H * 0.24), 76, GOLD, HORIZONTAL_ALIGNMENT_CENTER, W, title)
	say("A tale of survival from the world of Triumviwar", Vector2(0, H * 0.24 + 40), 26, PALE, HORIZONTAL_ALIGNMENT_CENTER, W)
	var x := W * 0.5 - 160
	var y := H * 0.44
	if G.main.has_save():
		button(Rect2(x, y, 320, 52), "Continue", func(): if not G.main.resume(): toast("That save cannot be read"), true, true, 26)
		y += 64
	button(Rect2(x, y, 320, 52), "New Game", func(): open("new"), true, false, 26)
	y += 64
	button(Rect2(x, y, 320, 44), "How to Play", func(): back_to = "menu"; open("help"))
	y += 54
	button(Rect2(x, y, 320, 44), "Options", func(): back_to = "menu"; open("options"))
	y += 54
	if not OS.has_feature("web") and not OS.has_feature("mobile"): button(Rect2(x, y, 320, 44), "Quit", func(): get_tree().quit())
	draw_texture_rect(pic("hud/logo_salgarellius"), Rect2(20, H - 112, 92, 92), false)
	say("Made by Salgarellius Catholic Games with the help of AI", Vector2(124, H - 28), 17, PALE)
	say("v" + str(ProjectSettings.get_setting("application/config/version")), Vector2(0, H - 28), 17, DIM, HORIZONTAL_ALIGNMENT_RIGHT, W - 20)


func _new() -> void:
	_backdrop()
	var r := _frame(640, 470, "A New Island")
	say("No two islands are alike. How hard shall it be?", Vector2(r.position.x, r.position.y + 96), 21, PALE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var y := r.position.y + 122
	for e in [["Easy", "Weaker enemies, smaller attacks, more powder"], ["Normal", "As it was meant to be"], ["Hard", "Crueller in every way, and powder is scarce"]]:
		button(Rect2(r.position.x + 60, y, 150, 56), e[0], func(): G.main.new_game(0, e[0]), true, e[0] == "Normal", 25)
		say(e[1], Vector2(r.position.x + 228, y + 36), 20, PALE)
		y += 70
	if G.main.has_save(): say("This replaces the game you saved.", Vector2(r.position.x, y + 20), 18, RED, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	button(Rect2(r.get_center().x - 110, r.end.y - 78, 220, 46), "Back", func(): open("menu"))


func _frame(w: float, h: float, s: String) -> Rect2:
	var r := Rect2((size.x - w) * 0.5, (size.y - h) * 0.5, w, h)
	draw_style_box(card, r)
	say(s, Vector2(r.position.x, r.position.y + 58), 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER, w, title)
	return r


func _options() -> void:
	if back_to == "menu": _backdrop()
	else: _veil()
	var r := _frame(640, 520, "Options")
	var o: Dictionary = G.main.opts
	var y := r.position.y + 100
	for e in [["sound", "Sounds", 0.1, 0.0, 1.0], ["music", "Music", 0.1, 0.0, 1.0], ["speed", "Turning speed", 0.1, 0.2, 3.0]]:
		say(e[1], Vector2(r.position.x + 60, y + 28), 24)
		button(Rect2(r.position.x + 330, y, 44, 40), "-", func(): o[e[0]] = clampf(o[e[0]] - e[2], e[3], e[4]); G.main.keep_options())
		say("%d%%" % roundi(o[e[0]] * 100), Vector2(r.position.x + 374, y + 28), 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 130)
		button(Rect2(r.position.x + 504, y, 44, 40), "+", func(): o[e[0]] = clampf(o[e[0]] + e[2], e[3], e[4]); G.main.keep_options())
		y += 60
	say("Pixels", Vector2(r.position.x + 60, y + 28), 24)
	var n := 0
	for e in [[3, "Chunky"], [2, "Medium"], [1, "Fine"]]:
		button(Rect2(r.position.x + 250 + n * 108, y, 100, 40), e[1], func(): o.pixels = e[0]; G.main.keep_options(), true, o.pixels == e[0], 20)
		n += 1
	y += 60
	say("Up and down", Vector2(r.position.x + 60, y + 28), 24)
	button(Rect2(r.position.x + 358, y, 208, 40), "Inverted" if o.invert else "Normal", func(): o.invert = not o.invert; G.main.keep_options())
	button(Rect2(r.get_center().x - 110, r.end.y - 78, 220, 46), "Back", func(): open(back_to))


func _help() -> void:
	if back_to == "menu": _backdrop()
	else: _veil()
	var r := _frame(980, 620, "How to Play")
	var left := [["W A S D", "walk"], ["Shift", "run"], ["Space", "jump"], ["Left button", "fire, strike, eat, drink"], ["Right button", "aim the musket, lunge with the sabre"], ["R", "reload, or turn what you build"],
		["E", "open, drink, pray, cook, sleep"], ["1 to 8, wheel", "your belt"], ["Q", "battle cry: staggers all around you"], ["Tab", "pack, crafting, skills"], ["B", "building"], ["M", "map"]]
	var y := r.position.y + 100
	for e in left:
		say(e[0], Vector2(r.position.x + 46, y), 20, GOLD)
		say(e[1], Vector2(r.position.x + 186, y), 20)
		y += 33
	var tips := "By day, gather wood, stone and fibre, search the houses, and build.\n\nBy night the bell tolls and the enemy comes to you. Walls and claw traps buy time.\n\nFood and water run down. Drink at wells; cook meat on a campfire. Well fed, you slowly heal.\n\nKilling with a blade gives back health.\n\nThe Brood, the Clockwork and the rebels hate each other. Lead one into the other.\n\nFell the Gearknights for cogs: the forge can turn them into the Ratchet Repeater.\n\nDrive all three from the island and it is yours."
	draw_multiline_string(body, Vector2(r.position.x + 546, r.position.y + 100), tips, HORIZONTAL_ALIGNMENT_LEFT, 390, 20, -1, PALE)
	button(Rect2(r.get_center().x - 110, r.end.y - 74, 220, 46), "Back", func(): open(back_to))


func _pause() -> void:
	_veil()
	var r := _frame(440, 470, "Paused")
	var x := r.position.x + 70
	var y := r.position.y + 92
	button(Rect2(x, y, 300, 50), "Back to the fight", G.main.unpause, true, true)
	button(Rect2(x, y + 64, 300, 44), "How to Play", func(): back_to = "pause"; open("help"))
	button(Rect2(x, y + 120, 300, 44), "Options", func(): back_to = "pause"; open("options"))
	button(Rect2(x, y + 176, 300, 44), "Save and leave", G.main.to_menu)
	var p := G.player
	say("%d enemies slain,  %d nights" % [p.kills, G.main.nights], Vector2(r.position.x, y + 262), 20, DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	say("Island %d,  %s" % [G.world.seed_no, G.main.level], Vector2(r.position.x, y + 316), 17, DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	say("The game saves itself every half minute.", Vector2(r.position.x, y + 290), 17, DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _death() -> void:
	_veil(0.55)
	say("YOU HAVE FALLEN", Vector2(0, size.y * 0.36), 64, RED, HORIZONTAL_ALIGNMENT_CENTER, size.x, title)
	say("Requiescat in pace. But not yet.", Vector2(0, size.y * 0.36 + 44), 26, PALE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	button(Rect2(size.x * 0.5 - 150, size.y * 0.56, 300, 54), "Rise again", G.main.rise, true, true, 26)


func _win() -> void:
	_backdrop()
	_veil(0.35)
	say("THE ISLAND IS YOURS", Vector2(0, size.y * 0.3), 66, GOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x, title)
	say("The Tyrant is dead, the Foundry is cold, and the rebels are scattered.", Vector2(0, size.y * 0.3 + 52), 26, PALE, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	say("%d enemies slain.  %d days on the island." % [G.player.kills, G.main.day() + 1], Vector2(0, size.y * 0.3 + 90), 24, DIM, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	button(Rect2(size.x * 0.5 - 160, size.y * 0.6, 320, 54), "Stay on the island", G.main.unpause, true, true, 24)
	button(Rect2(size.x * 0.5 - 160, size.y * 0.6 + 68, 320, 46), "Leave", G.main.to_menu)


func _map() -> void:
	_veil()
	var s := minf(size.y - 60, 640.0)
	var r := Rect2((size.x - s) * 0.5, (size.y - s) * 0.5, s, s)
	draw_style_box(card, r.grow(22))
	draw_texture_rect(G.world.chart, r, false)
	draw_rect(r, Color(0.9, 0.75, 0.5, 0.12))
	var at := func(p: Vector2) -> Vector2: return r.position + (p / World.SIZE + Vector2(0.5, 0.5)) * s
	for k in World.PLACES:
		var q: Vector2 = at.call(World.PLACES[k].at)
		var foe: bool = k in ["rebels", "foundry", "nest"]
		draw_circle(q, 5, GOLD if not foe else (RED if not G.main.deeds.has(k) else Color(0.5, 0.8, 0.4)))
		say(World.PLACES[k].name, q + Vector2(-90, -10), 17, PALE, HORIZONTAL_ALIGNMENT_CENTER, 180)
	for o: Thing in get_tree().get_nodes_in_group("things"):
		var q: Vector2 = at.call(Vector2(o.position.x, o.position.z))
		if o.kind == "pack":
			draw_texture_rect(pic("props/chest"), Rect2(q - Vector2(9, 9), Vector2(18, 18)), false)
			say("Your pack", q + Vector2(-60, 24), 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 120)
		elif o.built: draw_rect(Rect2(q - Vector2(2, 2), Vector2(4, 4)), Color(0.9, 0.9, 1.0))
	var me: Vector2 = at.call(Vector2(G.player.position.x, G.player.position.z))
	var d := Vector2(-sin(G.player.yaw), -cos(G.player.yaw))
	draw_colored_polygon([me + d * 13, me - d * 7 + d.orthogonal() * 7, me - d * 7 - d.orthogonal() * 7], Color(1, 0.95, 0.8))
	draw_polyline([me + d * 13, me - d * 7 + d.orthogonal() * 7, me - d * 7 - d.orthogonal() * 7, me + d * 13], Color(0.2, 0, 0), 2.0)
	button(Rect2(r.end.x + 40, r.end.y - 46, 130, 46), "Close", _leave)


func _leave() -> void:
	close()
	G.main.grab()


func near(kind: String) -> bool:
	if kind == "hand": return true
	for o: Thing in get_tree().get_nodes_in_group("things"):
		if o.kind == kind and o.position.distance_to(G.player.position) < 5.0: return true
	return false


func _bag() -> void:
	_veil(0.5)
	var r := Rect2((size.x - 1060) * 0.5, (size.y - 610) * 0.5 - 30, 1060, 610)
	draw_style_box(card, r)
	var x := r.position.x + 40
	for e in [["pack", "Pack and Craft"], ["build", "Build"], ["skills", "Skills"]]:
		button(Rect2(x, r.position.y + 32, 200, 42), e[1], func(): tab = e[0]; box = null, true, tab == e[0])
		x += 212
	button(Rect2(r.end.x - 160, r.position.y + 32, 120, 42), "Close", _leave)
	match tab:
		"pack": _pack_tab(r)
		"build": _build_tab(r)
		"skills": _skills_tab(r)


func _pack_tab(r: Rect2) -> void:
	var p := G.player
	var x0 := r.position.x + 40
	var y0 := r.position.y + 116
	say("Your pack    (the first row and two more are your belt)", Vector2(x0, y0 - 12), 17, DIM)
	for i in Player.SLOTS:
		var q := Rect2(x0 + (i % 6) * 66, y0 + (i / 6) * 66, 62, 62)
		cell(q, p.bag[i], i == chosen)
		if i < Player.BELT: say(str(i + 1), q.position + Vector2(5, 15), 14, GOLD)
		spots.append([q, func(): _pick(i)])
	var y := y0 + 5 * 66 - 2
	if chosen >= 0 and not p.bag[chosen].is_empty():
		var id: String = p.bag[chosen].id
		say(Data.ITEMS[id][0], Vector2(x0, y + 24), 26, GOLD)
		draw_multiline_string(body, Vector2(x0, y + 50), Data.ITEMS[id][1], HORIZONTAL_ALIGNMENT_LEFT, 390, 18, 2, PALE)
		if Data.EAT.has(id): button(Rect2(x0, y + 78, 120, 40), "Use", func(): p.consume(chosen))
		button(Rect2(x0 + 132, y + 78, 120, 40), "Drop", func():
			Drop.put(p.bag[chosen].id, p.bag[chosen].n, p.position + p.aim() * 1.0 + Vector3(0, 1, 0), p.aim() * 6.0 + Vector3(0, 2, 0))
			p.bag[chosen] = {}
			chosen = -1)
	else: say("Click one thing, then another place, to move it.", Vector2(x0, y + 24), 18, DIM)
	var x1 := r.position.x + 470
	if box and is_instance_valid(box):
		say("The chest    (click to move things across)", Vector2(x1, y0 - 12), 17, DIM)
		for i in box.store.size():
			var q := Rect2(x1 + (i % 6) * 66, y0 + (i / 6) * 66, 62, 62)
			cell(q, box.store[i])
			spots.append([q, func(): _unstore(i)])
		return
	say("Make    (bright: you can make it here and now)", Vector2(x1, y0 - 12), 17, DIM)
	var n := 0
	for rc in Data.RECIPES:
		var q := Rect2(x1 + (n % 2) * 278, y0 + (n / 2) * 56, 270, 52)
		var here_ok: bool = near(rc[3])
		var ok: bool = here_ok and p.can_pay(rc[2])
		var hot: bool = q.has_point(mouse)
		draw_rect(q, Color(0.26, 0.14, 0.07, 0.95) if ok else Color(0.08, 0.045, 0.03, 0.85))
		draw_rect(q, GOLD if ok else Color(0.36, 0.24, 0.13), false, 2.0 if hot else 1.0)
		icon(Rect2(q.position + Vector2(3, 2), Vector2(46, 46)), rc[0], rc[1], 1.0 if ok else 0.45)
		var nm: String = "Hide Armour" if rc[0] == "armour" else Data.ITEMS[rc[0]][0]
		say(nm, q.position + Vector2(54, 21), 18, PALE if ok else DIM)
		if not here_ok: say("at a " + rc[3], q.position + Vector2(54, 21), 14, Color(0.8, 0.5, 0.3), HORIZONTAL_ALIGNMENT_RIGHT, 210)
		var cx := 54.0
		for id in rc[2]:
			draw_texture_rect(Data.icon(id), Rect2(q.position + Vector2(cx, 26), Vector2(22, 22)), false)
			say("%d" % rc[2][id], q.position + Vector2(cx + 23, 44), 16, Color(0.65, 0.85, 0.5) if p.count(id) >= rc[2][id] else Color(0.9, 0.4, 0.3))
			cx += 50
		if ok: spots.append([q, func(): _make(rc)])
		n += 1


func _pick(i: int) -> void:
	var bag := G.player.bag
	if box and is_instance_valid(box):
		if bag[i].is_empty(): return
		for pass_no in 2:
			for j in box.store.size():
				var b: Dictionary = box.store[j]
				if pass_no == 0 and not b.is_empty() and b.id == bag[i].id and b.n < Data.stack(b.id):
					var k: int = mini(Data.stack(b.id) - b.n, bag[i].n)
					b.n += k
					bag[i].n -= k
					if bag[i].n <= 0:
						bag[i] = {}
						return
				if pass_no == 1 and b.is_empty():
					box.store[j] = bag[i]
					bag[i] = {}
					return
		return
	Sfx.ui("ui_toggle", -14.0)
	if chosen == -1:
		if not bag[i].is_empty(): chosen = i
	elif chosen == i: chosen = -1
	else:
		var a: Dictionary = bag[chosen]
		var b: Dictionary = bag[i]
		if not b.is_empty() and a.id == b.id and b.n < Data.stack(b.id):
			var k: int = mini(Data.stack(b.id) - b.n, a.n)
			b.n += k
			a.n -= k
			if a.n <= 0: bag[chosen] = {}
		else:
			bag[chosen] = b
			bag[i] = a
		chosen = -1


func _unstore(i: int) -> void:
	var b: Dictionary = box.store[i]
	if b.is_empty(): return
	b.n = G.player.take(b.id, b.n, true)
	if b.n <= 0: box.store[i] = {}


func _make(rc: Array) -> void:
	var p := G.player
	if not p.can_pay(rc[2]): return
	p.pay(rc[2])
	var left := p.take(rc[0], rc[1])
	if left > 0: Drop.put(rc[0], left, p.position + Vector3(0, 1, 0), p.aim() * 3.0)
	p.gain(4)
	Sfx.ui("forge" if rc[3] == "forge" else "build", -5.0, 0.08)
	if rc[0] == "repeater":
		p.grin = 4.0
		headline("THE RATCHET REPEATER", "Now wind it up.")


func _build_tab(r: Rect2) -> void:
	var p := G.player
	var n := 0
	for k in Data.BUILDS:
		var b: Dictionary = Data.BUILDS[k]
		var q := Rect2(r.position.x + 40 + (n % 4) * 248, r.position.y + 100 + (n / 4) * 152, 238, 142)
		var ok := p.can_pay(b.cost)
		draw_rect(q, Color(0.24, 0.13, 0.07, 0.95) if ok else Color(0.08, 0.045, 0.03, 0.85))
		draw_rect(q, GOLD if ok else Color(0.36, 0.24, 0.13), false, 2.0 if q.has_point(mouse) else 1.0)
		var tx: Texture2D = pic("props/" + b.sprite) if b.has("sprite") else pic("textures/" + b.tex)
		var s := tx.get_size() * minf(78.0 / tx.get_width(), 78.0 / tx.get_height())
		draw_texture_rect(tx, Rect2(q.position + Vector2(52, 50) - s * 0.5, s), false, Color(1, 1, 1, 1.0 if ok else 0.5))
		say(b.name, q.position + Vector2(102, 36), 20, PALE if ok else DIM)
		say("strength %d" % b.hp, q.position + Vector2(102, 60), 15, DIM)
		var cx := 14.0
		for id in b.cost:
			draw_texture_rect(Data.icon(id), Rect2(q.position + Vector2(cx, 102), Vector2(30, 30)), false)
			say("%d/%d" % [p.count(id), b.cost[id]], q.position + Vector2(cx + 34, 124), 17, Color(0.65, 0.85, 0.5) if p.count(id) >= b.cost[id] else Color(0.9, 0.4, 0.3))
			cx += 108
		if ok: spots.append([q, func(): _leave(); p.start_building(k); Sfx.ui("ui_click", -6.0)])
		n += 1


func _skills_tab(r: Rect2) -> void:
	var p := G.player
	say("%d experience to spend" % p.xp, Vector2(r.position.x + 40, r.position.y + 116), 24, GOLD)
	var y := r.position.y + 140
	for k in Data.SKILLS:
		var s: Array = Data.SKILLS[k]
		say(s[0], Vector2(r.position.x + 50, y + 34), 25, PALE)
		say(s[1], Vector2(r.position.x + 190, y + 33), 19, DIM)
		for i in 5:
			var q := Rect2(r.position.x + 640 + i * 30, y + 12, 24, 24)
			draw_rect(q, GOLD if i < p.skills[k] else Color(0.1, 0.06, 0.04))
			draw_rect(q, Color(0.5, 0.33, 0.16), false, 2.0)
		if p.skills[k] < 5: button(Rect2(r.position.x + 820, y + 4, 190, 42), "Learn  (%d)" % p.skill_price(k), func(): if p.learn(k): Sfx.ui("ui_achievement", -6.0), p.xp >= p.skill_price(k))
		y += 62
