extends Node
## Every sound and every piece of music.  Sounds are Triumviwar's; numbered takes (raptor_attack_1, _2...) are picked at random.

const MUSIC := {
	"menu": ["menu_11", "menu"],
	"day": ["crown_peace", "crown_peace_5", "crown_peace_10"],
	"night": ["brood_peace_5", "clock_peace_3"],
	"crown": ["crown_battle", "crown_battle_13"],
	"brood": ["brood_battle_4", "brood_battle_11"],
	"clock": ["clock_battle", "clock_battle_15"],
	"boss": ["brood_battle_5"],
	"win": ["win_crown"],
	"lose": ["defeat_crown"],
}
var takes := {}
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var next := 0
var next_flat := 0
var song: Array[AudioStreamPlayer] = []
var deck := 0
var mood := ""
var ambience: AudioStreamPlayer
var amb_name := ""
var voice: AudioStreamPlayer
var volume := 0.8
var music_volume := 0.55
var last_played := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for f in ResourceLoader.list_directory("res://assets/audio"):
		if not (f.ends_with(".wav") or f.ends_with(".ogg")): continue
		var n := f.get_basename()
		var key := n
		var tail := n.get_slice("_", n.get_slice_count("_") - 1)
		if tail.is_valid_int(): key = n.trim_suffix("_" + tail)
		if not takes.has(key): takes[key] = []
		takes[key].append("res://assets/audio/" + f)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		add_child(p)
		song.append(p)
	song[0].finished.connect(_again)
	song[1].finished.connect(_again)
	ambience = AudioStreamPlayer.new()
	add_child(ambience)
	ambience.finished.connect(func(): ambience.play())
	voice = AudioStreamPlayer.new()
	add_child(voice)


## The 3D voices must live in the world they are heard in.
func enter(world: Node3D) -> void:
	pool.clear()
	for i in 22:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 9.0
		p.max_distance = 95.0
		p.attenuation_filter_cutoff_hz = 9000.0
		world.add_child(p)
		pool.append(p)


func leave() -> void:
	pool.clear()


func _take(id: String) -> AudioStream:
	if not takes.has(id): return null
	return load(takes[id].pick_random())


func at(id: String, pos: Vector3, db := 0.0, wobble := 0.08) -> void:
	if pool.is_empty(): return
	# the same sound many times in one moment is only noise
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(id, -1000)) < 45: return
	last_played[id] = now
	var s := _take(id)
	if s == null: return
	var p := pool[next]
	next = (next + 1) % pool.size()
	p.stream = s
	p.position = pos
	p.volume_db = db + linear_to_db(maxf(volume, 0.0001))
	p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()


func ui(id: String, db := 0.0, wobble := 0.0) -> void:
	var s := _take(id)
	if s == null: return
	var p := flat[next_flat]
	next_flat = (next_flat + 1) % flat.size()
	p.stream = s
	p.volume_db = db + linear_to_db(maxf(volume, 0.0001))
	p.pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()


func say(id: String, over := false) -> void:
	if voice.playing and not over: return
	voice.stream = load("res://assets/voice/%s.ogg" % id)
	voice.volume_db = linear_to_db(maxf(volume, 0.0001)) + 1.0
	voice.play()


func music(m: String) -> void:
	if m == mood: return
	mood = m
	_start()


func _start() -> void:
	var old := song[deck]
	deck = 1 - deck
	var p := song[deck]
	p.stream = load("res://assets/music/%s.ogg" % MUSIC[mood].pick_random())
	p.volume_db = -40.0
	p.play()
	var t := create_tween().set_parallel()
	t.tween_property(p, "volume_db", _song_db(), 1.2)
	t.tween_property(old, "volume_db", -60.0, 1.6)
	t.chain().tween_callback(func(): if old != song[deck]: old.stop())


func _again() -> void:
	if mood != "" and not song[deck].playing: _start()


func _song_db() -> float:
	return linear_to_db(maxf(music_volume, 0.0001))


func set_volumes(v: float, m: float) -> void:
	volume = v
	music_volume = m
	song[deck].volume_db = _song_db()
	ambience.volume_db = linear_to_db(maxf(volume * 0.35, 0.0001))


func around(id: String) -> void:
	if id == amb_name: return
	amb_name = id
	if id == "":
		ambience.stop()
		return
	ambience.stream = load("res://assets/audio/%s.ogg" % id)
	ambience.volume_db = linear_to_db(maxf(volume * 0.35, 0.0001))
	ambience.play()
