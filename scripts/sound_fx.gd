extends Node

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sound_files: Dictionary = {
		"slash": "res://assets/audio/slash.wav",
		"hit": "res://assets/audio/hit.wav",
		"hurt": "res://assets/audio/hurt.wav",
		"jump": "res://assets/audio/jump.wav",
		"dash": "res://assets/audio/dash.wav",
		"heal": "res://assets/audio/heal.wav",
		"mission_clear": "res://assets/audio/mission_clear.wav",
	}
	for key in sound_files.keys():
		var path: String = String(sound_files[key])
		if ResourceLoader.exists(path):
			_streams[key] = load(path)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func play(sfx_name: String, pitch_jitter: float = 0.06, volume_db: float = -4.0) -> void:
	if MissionManager != null and not MissionManager.sound_enabled:
		return
	if not _streams.has(sfx_name) or _players.is_empty():
		return

	var p: AudioStreamPlayer = _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()
