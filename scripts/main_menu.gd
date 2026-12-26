extends Control

@onready var play_btn: Button = $CenterContainer/MainCard/VBox/Buttons/PlayBtn
@onready var new_btn: Button = $CenterContainer/MainCard/VBox/Buttons/NewCampaignBtn
@onready var controls_btn: Button = $CenterContainer/MainCard/VBox/Buttons/ControlsBtn
@onready var sound_btn: Button = $CenterContainer/MainCard/VBox/Buttons/SoundBtn
@onready var quit_btn: Button = $CenterContainer/MainCard/VBox/Buttons/QuitBtn

@onready var stats_label: Label = $CenterContainer/MainCard/VBox/StatsBox/StatsLabel
@onready var mission_label: Label = $CenterContainer/MainCard/VBox/StatsBox/MissionLabel
@onready var controls_panel: PanelContainer = $ControlsOverlay
@onready var close_controls_btn: Button = $ControlsOverlay/VBox/CloseControlsBtn
@onready var showcase_pivot: Node3D = get_node_or_null("BackgroundViewportContainer/SubViewport/ShowcasePivot")


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	controls_panel.visible = false

	play_btn.pressed.connect(_on_play_pressed)
	new_btn.pressed.connect(_on_new_campaign_pressed)
	controls_btn.pressed.connect(_on_controls_pressed)
	sound_btn.pressed.connect(_on_sound_toggled)
	quit_btn.pressed.connect(_on_quit_pressed)
	close_controls_btn.pressed.connect(func() -> void: controls_panel.visible = false)

	if OS.has_feature("mobile") or OS.has_feature("web"):
		quit_btn.visible = false

	_refresh_stats()


func _process(delta: float) -> void:
	if showcase_pivot != null:
		showcase_pivot.rotation.y += delta * 0.65


func _refresh_stats() -> void:
	if MissionManager == null:
		return
	var cur: Dictionary = MissionManager.get_current_mission()
	var lvl: int = MissionManager.get_player_level()
	stats_label.text = "Ninja Level: %d   |   Total XP: %d" % [lvl, MissionManager.total_xp]
	if MissionManager.all_completed:
		mission_label.text = "Campaign Status: All 12 Missions Completed! (Endless Ready)"
		play_btn.text = "CONTINUE (ENDLESS)"
	elif MissionManager.current_index > 0 or MissionManager.kills_this_mission > 0:
		mission_label.text = "Current Mission: %s - %s (%d/%d Kills)" % [
			String(cur.get("id", "M01")),
			String(cur.get("title", "Shadow Initiate")),
			MissionManager.kills_this_mission,
			int(cur.get("target_kills", 3))
		]
		play_btn.text = "CONTINUE MISSION"
	else:
		mission_label.text = "First Mission: %s - %s" % [
			String(cur.get("id", "M01")),
			String(cur.get("title", "Shadow Initiate"))
		]
		play_btn.text = "PLAY GAME"

	sound_btn.text = "SOUND: ON" if MissionManager.sound_enabled else "SOUND: OFF"


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/GameWorld.tscn")


func _on_new_campaign_pressed() -> void:
	if MissionManager != null:
		MissionManager.reset_campaign()
	get_tree().change_scene_to_file("res://scenes/GameWorld.tscn")


func _on_controls_pressed() -> void:
	controls_panel.visible = true


func _on_sound_toggled() -> void:
	if MissionManager != null:
		MissionManager.set_sound_enabled(not MissionManager.sound_enabled)
		if MissionManager.sound_enabled:
			SoundFX.play("heal", 0.02, -4.0)
	_refresh_stats()


func _on_quit_pressed() -> void:
	get_tree().quit()
