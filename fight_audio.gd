extends Node
## Preloaded ringside cue rack. No synthesis or file IO occurs in cue().

const SFX_DIR := "res://audio/ringside/"
const CATEGORIES := ["bell", "swing", "punch", "hook", "body", "kick", "teep", "block", "cheer", "ko", "mat"]
const VARIANT_SUFFIXES := ["a", "b", "c", "d", "e", "f", "g", "h"]
const PLAYER_POOL_SIZE := 4
const CROWD_BASE_DB := -10.0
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
var _crowd_player: AudioStreamPlayer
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
	set_process(_crowd_player != null)

func _exit_tree() -> void:
	if is_instance_valid(_crowd_player):
		_crowd_player.stop()
		_crowd_player.stream = null
	for category_players in _players_by_category.values():
		for player in category_players:
			if is_instance_valid(player):
				player.stop()
				player.stream = null
	_players_by_category.clear()
	_next_player.clear()
	_last_variant.clear()
	_variants.clear()
	_crowd_player = null

func cue(event: String, strength: float = 1.0, pan: float = 0.0) -> void:
	if not _audio_enabled:
		return
	var category := event.to_lower()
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
	elif category == "ko":
		_duck_crowd(0.55)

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
	var path := SFX_DIR + "crowd.wav"
	if not FileAccess.file_exists(path):
		return
	var stream := AudioStreamWAV.load_from_file(path)
	if stream == null or not stream.stereo or stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.data.size() / 4)
	_crowd_player = AudioStreamPlayer.new()
	_crowd_player.name = "RingsideCrowdBed"
	_crowd_player.stream = stream
	_crowd_player.volume_db = CROWD_BASE_DB
	add_child(_crowd_player)
	_crowd_player.play()

func _process(delta: float) -> void:
	if _crowd_duck_left <= 0.0 or not is_instance_valid(_crowd_player):
		return
	_crowd_duck_left = maxf(0.0, _crowd_duck_left - delta)
	var fade := _crowd_duck_left / maxf(0.001, _crowd_duck_duration)
	_crowd_player.volume_db = CROWD_BASE_DB - CROWD_DUCK_DB * fade

func _duck_crowd(duration: float) -> void:
	if not is_instance_valid(_crowd_player):
		return
	if duration >= _crowd_duck_left:
		_crowd_duck_left = duration
		_crowd_duck_duration = duration
	_crowd_player.volume_db = CROWD_BASE_DB - CROWD_DUCK_DB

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

