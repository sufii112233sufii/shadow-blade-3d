extends Node

signal mission_updated(mission_data: Dictionary, kills: int, target_kills: int)
signal mission_completed(mission_data: Dictionary, xp_earned: int)
signal all_missions_completed(total_xp: int)
signal xp_changed(total_xp: int, level: int)

const SAVE_PATH := "user://shadow_blade_save.cfg"

var missions: Array[Dictionary] = []
var current_index: int = 0
var kills_this_mission: int = 0
var total_xp: int = 0
var all_completed: bool = false
var sound_enabled: bool = true

const MISSION_TITLES: Array[String] = [
	"Shadow Initiate",
	"Courtyard Ambush",
	"Moonlit Patrol",
	"Crimson Scouts",
	"Silent Strike",
	"Temple Siege",
	"Blade Dancer",
	"Night Watchers",
	"Iron Ronin",
	"Blood Moon",
	"Phantom Guard",
	"Master of Shadows",
]

const MISSION_DESCS: Array[String] = [
	"Defeat the first courtyard guards.",
	"Clear the ambushers near the pillars.",
	"Eliminate the night patrol squads.",
	"Hunt down the fast crimson scouts.",
	"Strike swiftly before being surrounded.",
	"Hold the temple dais against waves.",
	"Outmaneuver and defeat elite blades.",
	"Break through the temple watch.",
	"Defeat the armored iron ronin.",
	"Survive the blood moon assault.",
	"Shatter the phantom honor guard.",
	"Defeat the final shadow legion.",
]


func _ready() -> void:
	_build_missions()
	load_progress()


func _build_missions() -> void:
	missions.clear()
	for i in range(1, 13):
		var target: int = 2 + i
		if i >= 9:
			target = 4 + i
		var mission_dict: Dictionary = {
			"id": "M%02d" % i,
			"number": i,
			"title": MISSION_TITLES[i - 1],
			"description": MISSION_DESCS[i - 1],
			"target_kills": target,
			"reward_xp": 100 * i,
			"max_enemies": mini(2 + int((i + 1) / 2), 7),
			"enemy_speed_mult": 1.0 + (i - 1) * 0.04,
			"enemy_hp_bonus": (i - 1) * 8,
		}
		missions.append(mission_dict)


func get_current_mission() -> Dictionary:
	if missions.is_empty():
		return {}
	var safe_idx: int = clampi(current_index, 0, missions.size() - 1)
	return missions[safe_idx]


func get_player_level() -> int:
	return 1 + int(total_xp / 250)


func register_kill() -> void:
	if missions.is_empty():
		return
	if all_completed:
		total_xp += 25
		xp_changed.emit(total_xp, get_player_level())
		save_progress()
		return

	var current: Dictionary = get_current_mission()
	var target: int = int(current.get("target_kills", 1))
	kills_this_mission += 1
	total_xp += 20
	xp_changed.emit(total_xp, get_player_level())
	mission_updated.emit(current, mini(kills_this_mission, target), target)

	if kills_this_mission >= target:
		complete_mission()
	else:
		save_progress()


func complete_mission() -> void:
	if missions.is_empty() or all_completed:
		return

	var completed: Dictionary = get_current_mission()
	var xp_earned: int = int(completed.get("reward_xp", 100))
	total_xp += xp_earned
	xp_changed.emit(total_xp, get_player_level())
	mission_completed.emit(completed, xp_earned)

	if current_index >= missions.size() - 1:
		all_completed = true
		kills_this_mission = int(completed.get("target_kills", 1))
		save_progress()
		mission_updated.emit(completed, kills_this_mission, int(completed.get("target_kills", 1)))
		all_missions_completed.emit(total_xp)
	else:
		current_index += 1
		kills_this_mission = 0
		save_progress()
		var next_mission: Dictionary = get_current_mission()
		mission_updated.emit(next_mission, 0, int(next_mission.get("target_kills", 1)))


func reset_campaign() -> void:
	current_index = 0
	kills_this_mission = 0
	all_completed = false
	save_progress()
	var current: Dictionary = get_current_mission()
	mission_updated.emit(current, 0, int(current.get("target_kills", 1)))


func restart_current_mission() -> void:
	kills_this_mission = 0
	if all_completed and current_index == missions.size() - 1:
		all_completed = false
	var current: Dictionary = get_current_mission()
	mission_updated.emit(current, 0, int(current.get("target_kills", 1)))


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	save_progress()


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "current_index", current_index)
	cfg.set_value("progress", "kills_this_mission", kills_this_mission)
	cfg.set_value("progress", "total_xp", total_xp)
	cfg.set_value("progress", "all_completed", all_completed)
	cfg.set_value("settings", "sound_enabled", sound_enabled)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	var err: int = cfg.load(SAVE_PATH)
	if err != OK:
		return
	current_index = clampi(int(cfg.get_value("progress", "current_index", 0)), 0, maxi(0, missions.size() - 1))
	kills_this_mission = maxi(0, int(cfg.get_value("progress", "kills_this_mission", 0)))
	total_xp = maxi(0, int(cfg.get_value("progress", "total_xp", 0)))
	all_completed = bool(cfg.get_value("progress", "all_completed", false))
	sound_enabled = bool(cfg.get_value("settings", "sound_enabled", true))
