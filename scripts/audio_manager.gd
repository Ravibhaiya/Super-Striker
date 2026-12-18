extends Node

## Manages background music (with browser gesture unlock) and pooled arcade SFX.

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _bgm_loaded: bool = false

const SFX_POOL_SIZE := 8
const SFX_PATHS := {
	"kick": "res://assets/audio/sfx_kick.wav",
	"pass": "res://assets/audio/sfx_pass.wav",
	"dash": "res://assets/audio/sfx_dash.wav",
	"bounce": "res://assets/audio/sfx_bounce.wav",
	"tackle": "res://assets/audio/sfx_tackle.wav",
	"whistle": "res://assets/audio/sfx_whistle.wav",
	"goal": "res://assets/audio/sfx_goal.wav",
	"click": "res://assets/audio/sfx_click.wav",
	"pickup": "res://assets/audio/sfx_pickup.wav",
	"magic": "res://assets/audio/sfx_magic.wav",
	"shield": "res://assets/audio/sfx_shield.wav",
	"magic_power_surge": "res://assets/audio/sfx_magic_power_surge.wav",
	"magic_titan_size": "res://assets/audio/sfx_magic_titan_size.wav",
	"magic_goal_shield": "res://assets/audio/sfx_magic_goal_shield.wav",
	"magic_ball_magnet": "res://assets/audio/sfx_magic_ball_magnet.wav",
	"magic_turbo_boost": "res://assets/audio/sfx_magic_turbo_boost.wav",
	"magic_frost_trap": "res://assets/audio/sfx_magic_frost_trap.wav",
	"magic_shockwave": "res://assets/audio/sfx_magic_shockwave.wav",
	"shockwave_blast": "res://assets/audio/sfx_shockwave_blast.wav",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -10.0
	_bgm_player.autoplay = false
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -3.0
		add_child(p)
		_sfx_players.append(p)

	for key in SFX_PATHS:
		var path: String = SFX_PATHS[key]
		if ResourceLoader.exists(path):
			_sfx_cache[key] = load(path)

	_defer_start_bgm()


func _defer_start_bgm() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_ensure_bgm_loaded()
	if not GameState.is_muted and _bgm_loaded and not _bgm_player.playing:
		_bgm_player.play()


func _ensure_bgm_loaded() -> void:
	if _bgm_loaded:
		return
	var bgm_path := "res://assets/audio/bgm_arcade.mp3"
	if ResourceLoader.exists(bgm_path):
		var stream: AudioStream = load(bgm_path)
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		_bgm_player.stream = stream
		_bgm_loaded = true


func _input(event: InputEvent) -> void:
	# Unlock WebAudio on first user gesture
	if GameState.is_muted:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed():
			_ensure_bgm_loaded()
			if _bgm_loaded and not _bgm_player.playing:
				_bgm_player.play()


func set_muted(muted: bool) -> void:
	GameState.is_muted = muted
	if muted:
		_bgm_player.stop()
	else:
		_ensure_bgm_loaded()
		if _bgm_loaded and not _bgm_player.playing:
			_bgm_player.play()


func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, volume_db: float = -3.0) -> void:
	if GameState.is_muted:
		return
	if not _sfx_cache.has(sfx_name):
		return
	var stream: AudioStream = _sfx_cache[sfx_name]
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.play()
			return
	# Fallback: reuse first player
	var first := _sfx_players[0]
	first.stream = stream
	first.volume_db = volume_db
	first.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	first.play()


func play_magic_activation_sfx(item_type: int, pitch_jitter: float = 0.03, volume_db: float = -1.0) -> void:
	var sfx_key := MagicItems.get_activation_sfx(item_type)
	if _sfx_cache.has(sfx_key):
		play_sfx(sfx_key, pitch_jitter, volume_db)
	else:
		play_sfx("magic", pitch_jitter, volume_db)

