extends Node
## Optional announcer playback. Missing baked clips are silently skipped.

const VOICE_DIR := "res://audio/voices/"
const EVENTS := ["intro", "round_1", "round_2", "round_3", "ko", "decision"]

var _player: AudioStreamPlayer
var _audio_enabled := false

func _ready() -> void:
	_audio_enabled = DisplayServer.get_name() != "headless"
	if not _audio_enabled:
		return
	_player = AudioStreamPlayer.new()
	_player.name = "FightAnnouncer"
	_player.bus = "Announcer"
	add_child(_player)

func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.stop()
		_player.stream = null
	_player = null

func say(event: String) -> void:
	if not _audio_enabled:
		return
	if not EVENTS.has(event):
		return
	var path := VOICE_DIR + event + ".mp3"
	if not FileAccess.file_exists(path):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return
	var clip := AudioStreamMP3.new()
	clip.data = bytes
	if _player == null:
		return
	if _player.playing:
		_player.stop()
	_player.stream = clip
	_player.play()

