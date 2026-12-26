extends Node3D

@export var enemy_scene: PackedScene = preload("res://scenes/Enemy.tscn")
@export var health_orb_scene: PackedScene = preload("res://scenes/HealthOrb.tscn")

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var enemies_container: Node3D = $Enemies
@onready var pickups_container: Node3D = $Pickups

var _spawn_points: Array[Vector3] = [
	Vector3(-17.0, 0.2, -17.0),
	Vector3(17.0, 0.2, -17.0),
	Vector3(-17.0, 0.2, 17.0),
	Vector3(17.0, 0.2, 17.0),
	Vector3(0.0, 0.2, -20.0),
	Vector3(0.0, 0.2, 20.0),
]

var _patrol_routes: Array[Array] = [
	[Vector3(-15.0, 0.2, -15.0), Vector3(-6.0, 0.2, -15.0), Vector3(-6.0, 0.2, -6.0)],
	[Vector3(15.0, 0.2, -15.0), Vector3(15.0, 0.2, -6.0), Vector3(6.0, 0.2, -6.0)],
	[Vector3(-15.0, 0.2, 15.0), Vector3(-15.0, 0.2, 6.0), Vector3(-6.0, 0.2, 6.0)],
	[Vector3(15.0, 0.2, 15.0), Vector3(6.0, 0.2, 15.0), Vector3(6.0, 0.2, 6.0)],
	[Vector3(-8.0, 0.2, -18.0), Vector3(8.0, 0.2, -18.0)],
	[Vector3(-8.0, 0.2, 18.0), Vector3(8.0, 0.2, 18.0)],
]

var _spawn_timer: float = 0.6


func _ready() -> void:
	if hud != null and hud.has_method("bind_player") and player != null:
		hud.bind_player(player)
	if MissionManager != null:
		MissionManager.mission_completed.connect(_on_mission_completed)

	var initial_count: int = mini(3, _get_desired_enemy_count())
	for i in range(initial_count):
		_spawn_enemy()


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or bool(player.get("is_dead")):
		return
	var alive_count: int = enemies_container.get_child_count()
	var desired: int = _get_desired_enemy_count()
	if alive_count < desired:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_enemy()
			_spawn_timer = 1.4


func _get_desired_enemy_count() -> int:
	if MissionManager == null:
		return 3
	var m: Dictionary = MissionManager.get_current_mission()
	return int(m.get("max_enemies", 3))


func _spawn_enemy() -> void:
	if enemy_scene == null or enemies_container == null:
		return

	var valid_indices: Array[int] = []
	for i in range(_spawn_points.size()):
		var pt: Vector3 = _spawn_points[i]
		if player == null or pt.distance_to(player.global_position) >= 9.0:
			valid_indices.append(i)

	var chosen_idx: int = valid_indices[randi() % valid_indices.size()] if not valid_indices.is_empty() else randi() % _spawn_points.size()
	var enemy: Node3D = enemy_scene.instantiate() as Node3D
	enemy.position = _spawn_points[chosen_idx] + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2))

	var patrol_arr: Array[Vector3] = []
	for wp in _patrol_routes[chosen_idx % _patrol_routes.size()]:
		patrol_arr.append(wp as Vector3)
	enemy.set("patrol_points", patrol_arr)

	enemies_container.add_child(enemy)

	if MissionManager != null and enemy.has_method("apply_mission_scaling"):
		var m: Dictionary = MissionManager.get_current_mission()
		enemy.apply_mission_scaling(float(m.get("enemy_speed_mult", 1.0)), int(m.get("enemy_hp_bonus", 0)))

	if enemy.has_signal("died"):
		enemy.died.connect(_on_enemy_died)


func _on_enemy_died(_enemy_node: Node3D, death_pos: Vector3) -> void:
	if health_orb_scene != null and pickups_container != null and randf() <= 0.42:
		var orb := health_orb_scene.instantiate() as Node3D
		orb.position = Vector3(death_pos.x, maxf(0.8, death_pos.y + 0.75), death_pos.z)
		pickups_container.add_child(orb)


func _on_mission_completed(_mission_data: Dictionary, _xp: int) -> void:
	if player != null and is_instance_valid(player) and player.has_method("heal"):
		player.heal(25)
