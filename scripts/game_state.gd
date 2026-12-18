extends Node

## Global match configuration, team palettes, and match statistics.

const DEFAULT_PLAYER_TEAM_NAME := "SKY KINGS"
const DEFAULT_RIVAL_TEAM_NAME := "CORAL SQUAD"
const MAX_TEAM_NAME_LENGTH := 15
const SETTINGS_STORAGE_KEY := "neon_street_striker_settings_v1"

const PLAYER_TEAM := {
	"primary": Color("#74BEE0"),
	"accent": Color("#F6D472"),
}

const RIVAL_TEAM := {
	"primary": Color("#EE8D7D"),
	"accent": Color("#F6D472"),
}

const AI_PROFILE := {
	"ai_speed_mult": 1.00,
	"ai_shot_accuracy": 0.98,
	"ai_press_aggression": 1.05,
	"ai_foresight": 1.00,
}

const DURATIONS: Array[int] = [90, 120, 180]

signal team_names_changed()
signal settings_changed()

var player_team_name: String = DEFAULT_PLAYER_TEAM_NAME
var rival_team_name: String = DEFAULT_RIVAL_TEAM_NAME
var match_duration: int = 120 # seconds
var is_muted: bool = false

# Match runtime stats
var player_score: int = 0
var rival_score: int = 0
var player_goals: int = 0
var player_tackles: int = 0

var _unsub_auto_save: Callable


func _ready() -> void:
	_register_auto_save()
	_load_settings()
	var root_win := get_tree().root
	if root_win != null:
		if not root_win.size_changed.is_connected(_update_responsive_viewport):
			root_win.size_changed.connect(_update_responsive_viewport)
		_update_responsive_viewport()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			save_settings()


func _exit_tree() -> void:
	var root_win := get_tree().root if get_tree() != null else null
	if root_win != null and root_win.size_changed.is_connected(_update_responsive_viewport):
		root_win.size_changed.disconnect(_update_responsive_viewport)
	if _unsub_auto_save.is_valid():
		_unsub_auto_save.call()


func _update_responsive_viewport() -> void:
	var root_win := get_tree().root if get_tree() != null else null
	if root_win == null:
		return
	var win_sz := Vector2(root_win.size)
	if win_sz.x <= 0.0 or win_sz.y <= 0.0:
		return
	var target_scale_size := Vector2i(720, 1280) if win_sz.y > win_sz.x else Vector2i(1280, 720)
	if root_win.content_scale_size != target_scale_size:
		root_win.content_scale_size = target_scale_size


static func compute_camera_dist_scale(vp_sz: Vector2, base_aspect: float = 16.0 / 9.0, fill_bias: float = 1.0) -> float:
	if vp_sz.x <= 0.0 or vp_sz.y <= 0.0:
		return 1.0
	var vp_aspect := vp_sz.x / vp_sz.y
	if vp_aspect >= base_aspect:
		return 1.0
	return clampf((base_aspect / maxf(vp_aspect, 0.35)) * fill_bias, 1.0, 4.6)


func sanitize_team_name(raw: String, fallback: String) -> String:
	var cleaned := raw.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	while cleaned.contains("  "):
		cleaned = cleaned.replace("  ", " ")
	if cleaned.length() > MAX_TEAM_NAME_LENGTH:
		cleaned = cleaned.left(MAX_TEAM_NAME_LENGTH).strip_edges()
	if cleaned.is_empty():
		return fallback
	return cleaned.to_upper()


func get_player_team_name() -> String:
	return sanitize_team_name(player_team_name, DEFAULT_PLAYER_TEAM_NAME)


func get_rival_team_name() -> String:
	return sanitize_team_name(rival_team_name, DEFAULT_RIVAL_TEAM_NAME)


func set_team_names(p_name: String, r_name: String, save_now: bool = true) -> void:
	var new_p := sanitize_team_name(p_name, DEFAULT_PLAYER_TEAM_NAME)
	var new_r := sanitize_team_name(r_name, DEFAULT_RIVAL_TEAM_NAME)
	var changed := (new_p != player_team_name) or (new_r != rival_team_name)
	player_team_name = new_p
	rival_team_name = new_r
	if save_now:
		save_settings()
	if changed:
		team_names_changed.emit()
		settings_changed.emit()


func set_match_duration(seconds: int, save_now: bool = true) -> void:
	if DURATIONS.has(seconds):
		var changed := (match_duration != seconds)
		match_duration = seconds
		if save_now:
			save_settings()
		if changed:
			settings_changed.emit()


func _build_settings_payload() -> Dictionary:
	return {
		"schemaVersion": 1,
		"playerTeamName": get_player_team_name(),
		"rivalTeamName": get_rival_team_name(),
		"matchDuration": match_duration,
	}


const CONFIG_SETTINGS_PATH := "user://settings.cfg"
const LOCAL_SETTINGS_PATH := "user://street_striker_settings.json"


func save_settings() -> void:
	var payload := _build_settings_payload()
	if PillowfortStorage != null and OS.has_feature("web"):
		PillowfortStorage.set_value(SETTINGS_STORAGE_KEY, payload)
	else:
		_save_local_settings(payload)


func _register_auto_save() -> void:
	if PillowfortStorage == null or not OS.has_feature("web"):
		return
	_unsub_auto_save = PillowfortStorage.on_auto_save(func(_reason: String) -> Dictionary:
		return {SETTINGS_STORAGE_KEY: _build_settings_payload()}
	, {"intervalMs": 15000})


func _load_settings() -> void:
	if PillowfortStorage != null and OS.has_feature("web"):
		var res: Dictionary = await PillowfortStorage.get_value(SETTINGS_STORAGE_KEY, null)
		if not is_inside_tree():
			return
		if not bool(res.get("ok", false)) or not (res.get("data") is Dictionary):
			return
		_apply_loaded_settings(res["data"] as Dictionary)
	else:
		var local_data := _load_local_settings()
		if not local_data.is_empty():
			_apply_loaded_settings(local_data)


func _apply_loaded_settings(raw: Dictionary) -> void:
	var loaded_p := sanitize_team_name(str(raw.get("playerTeamName", DEFAULT_PLAYER_TEAM_NAME)), DEFAULT_PLAYER_TEAM_NAME)
	var loaded_r := sanitize_team_name(str(raw.get("rivalTeamName", DEFAULT_RIVAL_TEAM_NAME)), DEFAULT_RIVAL_TEAM_NAME)
	var dur_changed := false
	var raw_dur: Variant = raw.get("matchDuration", match_duration)
	if raw_dur is int or raw_dur is float:
		var dur_i := int(raw_dur)
		if DURATIONS.has(dur_i) and dur_i != match_duration:
			match_duration = dur_i
			dur_changed = true
	var names_changed := (loaded_p != player_team_name) or (loaded_r != rival_team_name)
	player_team_name = loaded_p
	rival_team_name = loaded_r
	if names_changed:
		team_names_changed.emit()
	if names_changed or dur_changed:
		settings_changed.emit()


func _save_local_settings(payload: Dictionary) -> void:
	# Primary Android / native persistence via ConfigFile (user://settings.cfg)
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "schema_version", int(payload.get("schemaVersion", 1)))
	cfg.set_value("teams", "player_team_name", str(payload.get("playerTeamName", DEFAULT_PLAYER_TEAM_NAME)))
	cfg.set_value("teams", "rival_team_name", str(payload.get("rivalTeamName", DEFAULT_RIVAL_TEAM_NAME)))
	cfg.set_value("match", "match_duration", int(payload.get("matchDuration", match_duration)))
	var cfg_err := cfg.save(CONFIG_SETTINGS_PATH)
	if cfg_err != OK:
		push_warning("GameState: Failed to save %s (err=%d)" % [CONFIG_SETTINGS_PATH, cfg_err])

	# Also keep legacy JSON mirror flushed to disk for backwards compatibility
	var file := FileAccess.open(LOCAL_SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload))
		file.flush()
		file.close()


func _load_local_settings() -> Dictionary:
	# 1. Primary: load from ConfigFile (user://settings.cfg)
	if FileAccess.file_exists(CONFIG_SETTINGS_PATH):
		var cfg := ConfigFile.new()
		if cfg.load(CONFIG_SETTINGS_PATH) == OK:
			return {
				"schemaVersion": int(cfg.get_value("meta", "schema_version", 1)),
				"playerTeamName": str(cfg.get_value("teams", "player_team_name", DEFAULT_PLAYER_TEAM_NAME)),
				"rivalTeamName": str(cfg.get_value("teams", "rival_team_name", DEFAULT_RIVAL_TEAM_NAME)),
				"matchDuration": int(cfg.get_value("match", "match_duration", match_duration)),
			}

	# 2. Legacy fallback: migrate from user://street_striker_settings.json if present
	if not FileAccess.file_exists(LOCAL_SETTINGS_PATH):
		return {}
	var file := FileAccess.open(LOCAL_SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return {}
	var raw_text := file.get_as_text()
	file.close()
	if raw_text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var migrated := parsed as Dictionary
		_save_local_settings(migrated)
		return migrated
	return {}


func get_difficulty() -> Dictionary:
	return AI_PROFILE


func get_duration_label() -> String:
	var mins := match_duration / 60
	var secs := match_duration % 60
	return "%d:%02d" % [mins, secs]


func reset_match_stats() -> void:
	player_score = 0
	rival_score = 0
	player_goals = 0
	player_tackles = 0
