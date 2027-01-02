extends Node
## Preloaded ringside cue rack. No synthesis or file IO occurs in cue().

const SFX_DIR := "res://audio/ringside/"
const CATEGORIES := ["bell", "swing", "punch", "hook", "body", "kick", "teep", "block", "mat"]
const VARIANT_SUFFIXES := ["a", "b", "c", "d", "e", "f", "g", "h"]
const PLAYER_POOL_SIZE := 4
const CROWD_BASE_DB := -23.0
const DRY_STRIKES := ["punch","hook","body","kick"]
const CROWD_DUCK_DB := 5.0
const IMPACT_REFERENCE_STRENGTH := 1.35
const IMPACT_PLAYER_DB := -5.0 # WAV peak is ~-2 dBFS, so full strikes land near -7 dBFS.
const TARGET_DB := {
	"bell": -6.0,
	"swing": -12.0,
	"cheer": -10.0,
	"ko": -11.0,
}
const IMPACT_CATEGORIES := ["punch", "hook", "body", "kick", "teep", "block", "mat"]

var _rng := RandomNumberGenerator.new()
var _variants: Dictionary = {}
var _players_by_category: Dictionary = {}
var _next_player: Dictionary = {}
var _last_variant: Dictionary = {}
var beds: Array[AudioStreamPlayer] = []
var takes: Array[AudioStreamMP3] = []
var roar: AudioStreamPlayer
var heat := 0.0
var surge := 0.0
var cross_time := 0.0
var cross_length := 0.0
var room_db:=0.
var _crowd_duck_left := 0.0
var _crowd_duck_duration := 0.0
var _audio_enabled := false

func _ready() -> void:
	_audio_enabled = DisplayServer.get_name() != "headless"
	if not _audio_enabled:
		return
	_rng.randomize()
	_load_variant_cache()
	_load_crowd_bed()
	set_process(not beds.is_empty())

func _exit_tree() -> void:
	for bed in beds:
		bed.stop()
		bed.stream=null
	takes.clear()
	if roar:
		roar.stop()
		roar.stream=null
	for category_players in _players_by_category.values():
		for player in category_players:
			if is_instance_valid(player):
				player.stop()
				player.stream = null
	_players_by_category.clear()
	_next_player.clear()
	_last_variant.clear()
	_variants.clear()


signal played(event:String)

func cue(event: String, strength: float = 1.0, pan: float = 0.0) -> void:
	played.emit(event)
	if not _audio_enabled:
		return
	var category := event.to_lower()
	if category in ["cheer","ko"]:
		swell(1.0 if category=="ko" else .62, category=="ko")
		return
	if category in IMPACT_CATEGORIES:
		heat=minf(1,heat+strength*.26)
	var clips: Array = _variants.get(category, [])
	var pool: Array = _players_by_category.get(category, [])
	if clips.is_empty() or pool.is_empty():
		return
	var variant_index := _pick_variant(category, clips.size())
	var player_index: int = _next_player[category]
	var player: AudioStreamPlayer2D = pool[player_index]
	_next_player[category] = (player_index + 1) % pool.size()
	var clip: AudioStreamWAV = clips[variant_index]
	player.stream = clip
	player.position = _pan_position(pan) if not clip.stereo else _pan_position(0.0)
	player.volume_db = _cue_volume_db(category, strength)
	player.pitch_scale = _rng.randf_range(0.997, 1.003)
	player.play()
	if category in IMPACT_CATEGORIES:
		_duck_crowd(0.24)


func _load_variant_cache() -> void:
	for category in CATEGORIES:
		var clips: Array[AudioStreamWAV] = []
		for suffix in VARIANT_SUFFIXES:
			var path: String = SFX_DIR + ("dry/" if category in DRY_STRIKES else "") + category + "_" + suffix + ".wav"
			if not FileAccess.file_exists(path):
				break
			var clip := AudioStreamWAV.load_from_file(path)
			if clip == null:
				break
			clips.append(clip)
		if clips.is_empty():
			continue
		_variants[category] = clips
		var players: Array[AudioStreamPlayer2D] = []
		for i in range(PLAYER_POOL_SIZE):
			var player := AudioStreamPlayer2D.new()
			player.bus = "Effects"
			player.name = "Ringside_%s_%d" % [category, i]
			player.top_level = true
			player.panning_strength = 1.0
			player.attenuation = 0.0
			player.max_distance = 10000.0
			player.stream = clips[i % clips.size()]
			add_child(player)
			players.append(player)
		_players_by_category[category] = players
		_next_player[category] = 0
		_last_variant[category] = -1

func _load_crowd_bed() -> void:
	for i in range(1,5):
		var stream=AudioStreamMP3.load_from_file(SFX_DIR+"arena/roar_%d.mp3"%i)
		if stream:
			stream.loop=true
			takes.append(stream)
	roar=AudioStreamPlayer.new()
	roar.bus="Crowd"
	add_child(roar)
	if takes.size()<2:
		push_warning("Arena ambience unavailable")
		return
	for i in 2:
		var bed=AudioStreamPlayer.new()
		bed.bus="Crowd"
		add_child(bed)
		beds.append(bed)
	_start_bed(beds[0])
	beds[0].volume_db=room_db+CROWD_BASE_DB
	cross_length=_rng.randf_range(3.2,5.6)

func _start_bed(bed):
	bed.stream=takes[_pick_variant("ambience",takes.size())]
	bed.volume_db=-65
	bed.pitch_scale=_rng.randf_range(.94,1.04)
	bed.play(_rng.randf_range(8.7,12.7))

func swell(amount: float, finish=false):
	if beds.is_empty():
		return
	heat=minf(1,heat+amount)
	if surge>0 and not finish:
		return
	var index=_pick_variant("reaction",takes.size())
	roar.stream=takes[index]
	roar.pitch_scale=_rng.randf_range(.97,1.03)
	roar.volume_db=-60
	roar.play([11.8,8.75,7.3,7.55][index])
	surge=6.5 if finish else 3.2
	roar.set_meta("finish",finish)

func _process(delta: float) -> void:
	if beds.is_empty():
		return
	heat=move_toward(heat,0,delta*.21)
	_crowd_duck_left=maxf(0,_crowd_duck_left-delta)
	var level=room_db+CROWD_BASE_DB+heat*6.0-CROWD_DUCK_DB*_crowd_duck_left/maxf(.01,_crowd_duck_duration)
	cross_time+=delta
	var blend=smoothstep(cross_length-1.6,cross_length,cross_time)
	if blend>0 and not beds[1].playing:
		_start_bed(beds[1])
	beds[0].volume_db=level+linear_to_db(maxf(.001,sqrt(1-blend)))
	beds[1].volume_db=level+linear_to_db(maxf(.001,sqrt(blend)))
	if cross_time>=cross_length:
		beds[0].stop()
		beds.reverse()
		cross_length=_rng.randf_range(3.2,6.0)
		cross_time=0
	if surge>0:
		surge=maxf(0,surge-delta)
		var gain=room_db+(-9.0 if roar.get_meta("finish") else -15.0)
		roar.volume_db=move_toward(roar.volume_db,gain,delta*230)
		if surge<1.25:
			roar.volume_db=gain+linear_to_db(maxf(.001,smoothstep(0,1.25,surge)))
		if surge==0:
			roar.stop()

func _duck_crowd(duration: float) -> void:
	_crowd_duck_left=duration
	_crowd_duck_duration=duration

func _pick_variant(category: String, count: int) -> int:
	if count <= 1:
		_last_variant[category] = 0
		return 0
	var previous: int = int(_last_variant.get(category, -1))
	var choice: int
	if previous < 0:
		choice = _rng.randi_range(0, count - 1)
	else:
		choice = _rng.randi_range(0, count - 2)
		if choice >= previous:
			choice += 1
	_last_variant[category] = choice
	return choice

func _pan_position(pan: float) -> Vector2:
	var view_size := get_viewport().get_visible_rect().size
	return Vector2(view_size.x * (0.5 + clampf(pan, -1.0, 1.0) * 0.32), view_size.y * 0.5)

func _cue_volume_db(category: String, strength: float) -> float:
	var amount := clampf(strength, 0.15, 1.6)
	if category in IMPACT_CATEGORIES:
		return IMPACT_PLAYER_DB + linear_to_db(amount / IMPACT_REFERENCE_STRENGTH)
	return float(TARGET_DB.get(category, -10.0)) + linear_to_db(amount)

