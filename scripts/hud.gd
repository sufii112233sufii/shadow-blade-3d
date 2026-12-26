extends CanvasLayer

@onready var hp_bar: ProgressBar = $TopBar/LeftPanel/VBox/HealthBar
@onready var hp_label: Label = $TopBar/LeftPanel/VBox/HealthLabel
@onready var stats_label: Label = $TopBar/LeftPanel/VBox/StatsLabel
@onready var dash_label: Label = $TopBar/LeftPanel/VBox/DashLabel

@onready var mission_title_label: Label = $TopBar/MissionPanel/VBox/MissionTitle
@onready var mission_prog_label: Label = $TopBar/MissionPanel/VBox/MissionProgress
@onready var mission_desc_label: Label = $TopBar/MissionPanel/VBox/MissionDesc

@onready var pause_button: Button = $TopBar/PauseButton
@onready var toast_panel: PanelContainer = $ToastBanner
@onready var toast_label: Label = $ToastBanner/ToastLabel

@onready var pause_overlay: ColorRect = $PauseOverlay
@onready var game_over_overlay: ColorRect = $GameOverOverlay
@onready var victory_overlay: ColorRect = $VictoryOverlay
@onready var victory_xp_label: Label = $VictoryOverlay/Panel/VBox/VictoryXPLabel
@onready var touch_controls: Control = $TouchControls
@onready var pc_hint_label: Label = $PCHintLabel

var _toast_timer: float = 0.0
var _player: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.visible = false
	game_over_overlay.visible = false
	victory_overlay.visible = false
	toast_panel.visible = false

	pause_button.pressed.connect(_toggle_pause)
	$PauseOverlay/Panel/VBox/ResumeBtn.pressed.connect(_toggle_pause)
	$PauseOverlay/Panel/VBox/RestartBtn.pressed.connect(_restart_level)
	$PauseOverlay/Panel/VBox/MenuBtn.pressed.connect(_go_main_menu)

	$GameOverOverlay/Panel/VBox/RetryBtn.pressed.connect(_restart_level)
	$GameOverOverlay/Panel/VBox/MenuBtn.pressed.connect(_go_main_menu)

	$VictoryOverlay/Panel/VBox/ContinueBtn.pressed.connect(_continue_endless)
	$VictoryOverlay/Panel/VBox/ReplayCampaignBtn.pressed.connect(_replay_campaign)
	$VictoryOverlay/Panel/VBox/MenuBtn.pressed.connect(_go_main_menu)

	if MissionManager != null:
		MissionManager.mission_updated.connect(_on_mission_updated)
		MissionManager.mission_completed.connect(_on_mission_completed)
		MissionManager.all_missions_completed.connect(_on_all_missions_completed)
		MissionManager.xp_changed.connect(_on_xp_changed)
		_refresh_mission_ui(
			MissionManager.get_current_mission(),
			MissionManager.kills_this_mission,
			int(MissionManager.get_current_mission().get("target_kills", 1))
		)
		_on_xp_changed(MissionManager.total_xp, MissionManager.get_player_level())

	var is_mobile: bool = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	pc_hint_label.visible = not is_mobile


func bind_player(p: Node) -> void:
	_player = p
	if touch_controls != null and touch_controls.has_method("set_player"):
		touch_controls.set_player(p)
	if p.has_signal("health_changed"):
		p.health_changed.connect(_on_health_changed)
	if p.has_signal("dash_cooldown_changed"):
		p.dash_cooldown_changed.connect(_on_dash_cooldown_changed)
	if p.has_signal("died"):
		p.died.connect(_on_player_died)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false

	if Input.is_action_just_pressed("pause"):
		if not game_over_overlay.visible and not victory_overlay.visible:
			_toggle_pause()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or game_over_overlay.visible or victory_overlay.visible:
		return
	var is_mobile: bool = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not is_mobile and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				pc_hint_label.visible = false


func _on_health_changed(cur_hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = cur_hp
	hp_label.text = "HP: %d / %d" % [cur_hp, max_hp]


func _on_dash_cooldown_changed(remaining: float, total: float) -> void:
	if touch_controls != null and touch_controls.has_method("set_dash_cooldown"):
		touch_controls.set_dash_cooldown(remaining, total)
	if remaining <= 0.05:
		dash_label.text = "Dash: READY"
	else:
		dash_label.text = "Dash: %.1fs" % remaining


func _on_xp_changed(total_xp: int, level: int) -> void:
	stats_label.text = "LVL %d  •  %d XP" % [level, total_xp]


func _on_mission_updated(mission_data: Dictionary, kills: int, target_kills: int) -> void:
	_refresh_mission_ui(mission_data, kills, target_kills)


func _refresh_mission_ui(mission_data: Dictionary, kills: int, target_kills: int) -> void:
	if mission_data.is_empty():
		return
	var m_id: String = String(mission_data.get("id", "M01"))
	var m_title: String = String(mission_data.get("title", "Mission"))
	var m_desc: String = String(mission_data.get("description", ""))
	if MissionManager != null and MissionManager.all_completed:
		mission_title_label.text = "%s: %s (CLEARED)" % [m_id, m_title]
		mission_prog_label.text = "Endless Mode Active!"
	else:
		mission_title_label.text = "%s: %s" % [m_id, m_title]
		mission_prog_label.text = "Enemies Defeated: %d / %d" % [kills, target_kills]
	mission_desc_label.text = m_desc


func _on_mission_completed(mission_data: Dictionary, xp_earned: int) -> void:
	SoundFX.play("mission_clear", 0.02, -3.0)
	var m_title: String = String(mission_data.get("title", "Mission"))
	_show_toast("%s Complete! +%d XP" % [m_title, xp_earned], 3.0)


func _on_all_missions_completed(total_xp: int) -> void:
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	victory_xp_label.text = "All 12 Shadow Missions Cleared!\nTotal XP: %d  (Level %d)" % [total_xp, MissionManager.get_player_level()]
	victory_overlay.visible = true


func _on_player_died() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	await get_tree().create_timer(0.8).timeout
	if is_inside_tree():
		get_tree().paused = true
		game_over_overlay.visible = true


func _show_toast(msg: String, duration: float) -> void:
	toast_label.text = msg
	toast_panel.visible = true
	_toast_timer = duration


func _toggle_pause() -> void:
	var new_paused: bool = not get_tree().paused
	get_tree().paused = new_paused
	pause_overlay.visible = new_paused
	if new_paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		var is_mobile: bool = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
		if not is_mobile:
			pc_hint_label.visible = true


func _restart_level() -> void:
	get_tree().paused = false
	if MissionManager != null:
		MissionManager.restart_current_mission()
	get_tree().reload_current_scene()


func _continue_endless() -> void:
	victory_overlay.visible = false
	get_tree().paused = false


func _replay_campaign() -> void:
	get_tree().paused = false
	if MissionManager != null:
		MissionManager.reset_campaign()
	get_tree().reload_current_scene()


func _go_main_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
