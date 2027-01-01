class_name Nav
extends RefCounted
## Finds ways across the island.  Two nets of squares: a fine one for the small, a wide one for the big.
## Rock, water, trunks and old walls cannot be crossed.  What the player builds can, at a price: the creatures look for
## the gap first, and break through only when going round is too far.

const CELL := [0.75, 1.5]
const ROOM := [0.3, 0.8]        # how far a body keeps from a wall
const PRICE := {"doorway": 14.0, "wall": 30.0, "palisade": 40.0, "stone_wall": 60.0, "stairs": 30.0}

var nets: Array[AStarGrid2D] = []
var wide: Array[int] = []       # squares along one side
var rock: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
var solid := [{}, {}]
var price := [{}, {}]
var frame := -1
var asked := 0
var rest_until := 0


func _init(w: World) -> void:
	var half := World.SIZE * 0.5
	for k in 2:
		var g := AStarGrid2D.new()
		var n := int(World.SIZE / CELL[k]) + 1
		g.region = Rect2i(0, 0, n, n)
		g.cell_size = Vector2.ONE * CELL[k]
		g.offset = Vector2(-half, -half)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		nets.append(g)
		wide.append(n)
		rock[k].resize(n * n)
	for j in World.N - 1:
		for i in World.N - 1:
			var a := w._h(i, j); var b := w._h(i + 1, j); var c := w._h(i, j + 1); var d := w._h(i + 1, j + 1)
			var s := maxf(Vector2(b - a, c - a).length(), Vector2(d - c, d - b).length()) / World.STEP
			if s < 1.3 and maxf(maxf(a, b), maxf(c, d)) > 0.5: continue
			var r := Rect2(i * World.STEP - half, j * World.STEP - half, World.STEP, World.STEP)
			for k in 2:
				for id in _under(k, r):
					rock[k][id.y * wide[k] + id.x] = 1
					nets[k].set_point_solid(id)


func at(k: int, p: Vector2) -> Vector2i:
	var i := Vector2i(((p + Vector2.ONE * World.SIZE * 0.5) / CELL[k]).round())
	return i.clamp(Vector2i.ZERO, Vector2i.ONE * (wide[k] - 1))


func _under(k: int, r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var half := Vector2.ONE * World.SIZE * 0.5
	var a: Vector2 = ((r.position + half) / CELL[k]).ceil()
	var b: Vector2 = ((r.end + half) / CELL[k]).floor()
	for y in range(maxi(0, int(a.y)), mini(wide[k] - 1, int(b.y)) + 1):
		for x in range(maxi(0, int(a.x)), mini(wide[k] - 1, int(b.x)) + 1): out.append(Vector2i(x, y))
	return out


## Something that will not move (n = 1), or that is gone (n = -1).
func wall(r: Rect2, n := 1) -> void:
	for k in 2:
		for id in _under(k, r.grow(ROOM[k])):
			var c: int = solid[k].get(id, 0) + n
			solid[k][id] = c
			nets[k].set_point_solid(id, c > 0 or rock[k][id.y * wide[k] + id.x] == 1)


func post(p: Vector3, r: float, n := 1) -> void:
	wall(Rect2(p.x - r, p.z - r, r * 2.0, r * 2.0), n)


## Something built: it may be broken, so it only costs.
func toll(r: Rect2, c: float) -> void:
	for k in 2:
		for id in _under(k, r.grow(ROOM[k])):
			var s: float = maxf(0.0, price[k].get(id, 0.0) + c)
			price[k][id] = s
			nets[k].set_point_weight_scale(id, 1.0 + s)


func clear_line(k: int, a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / (CELL[k] * 0.7)) + 1
	for i in range(1, n + 1):
		var id := at(k, a.lerp(b, float(i) / n))
		if nets[k].is_point_solid(id) or price[k].get(id, 0.0) > 0.0: return false
	return true


func _open(k: int, p: Vector2) -> Vector2i:
	var c := at(k, p)
	if not nets[k].is_point_solid(c): return c
	for r in range(1, 6):
		var best := Vector2i(-1, -1)
		var near := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r: continue
				var q := c + Vector2i(x, y)
				if not nets[k].is_in_boundsv(q) or nets[k].is_point_solid(q): continue
				var d := nets[k].get_point_position(q).distance_to(p)
				if d < near:
					near = d
					best = q
		if best.x >= 0: return best
	return c


## Only a few ways are looked for in one moment, so that a crowd does not stop the clock.
func may_ask() -> bool:
	if Time.get_ticks_msec() < rest_until: return false
	var f := Engine.get_physics_frames()
	if f != frame:
		frame = f
		asked = 0
	asked += 1
	return asked <= 2


func way(k: int, a: Vector2, b: Vector2) -> PackedVector2Array:
	var t := Time.get_ticks_usec()
	var p := nets[k].get_point_path(_open(k, a), _open(k, b), true)
	# a long search is paid for with a short silence
	rest_until = Time.get_ticks_msec() + int((Time.get_ticks_usec() - t) / 1000.0) * 4
	return p
