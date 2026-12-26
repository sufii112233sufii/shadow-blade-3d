extends CharacterBody3D

signal died(enemy_node: Node3D, death_pos: Vector3)

@export var detect_range: float = 18.0
@export var attack_range: float = 2.1
@export var attack_cooldown: float = 1.25
@export var attack_windup: float = 0.28
@export var damage: int = 14
@export var move_speed: float = 3.8
@export var patrol_speed: float = 2.1
@export var max_health: int = 70
@export var turn_speed: float = 10.0

var player: Node3D = null
var gravity: float = 16.0
var state: String = "patrol"
var health: int = 70
var is_dead: bool = false

var attack_cooldown_timer: float = 0.0
var windup_timer: float = 0.0
var hit_flash_timer: float = 0.0
var knockback_vel: Vector3 = Vector3.ZERO
var _walk_phase: float = 0.0

var patrol_points: Array[Vector3] = []
var patrol_index: int = 0

@onready var visuals: Node3D = get_node_or_null("Visuals")
@onready var sword_arm: Node3D = get_node_or_null("Visuals/SwordArm")
@onready var left_leg: Node3D = get_node_or_null("Visuals/LeftLeg")
@onready var right_leg: Node3D = get_node_or_null("Visuals/RightLeg")
@onready var body_mesh: MeshInstance3D = get_node_or_null("Visuals/Torso")
@onready var hp_bar_root: Node3D = get_node_or_null("HealthBarRoot")
@onready var hp_bar_fill: MeshInstance3D = get_node_or_null("HealthBarRoot/BarFill")


func _ready() -> void:
	add_to_group("enemy")
	health = max_health
	player = get_tree().get_first_node_in_group("player") as Node3D

	if body_mesh != null:
		var mat := body_mesh.get_surface_override_material(0)
		if mat != null:
			body_mesh.set_surface_override_material(0, mat.duplicate())
	_update_health_bar()


func apply_mission_scaling(speed_mult: float, hp_bonus: int) -> void:
	move_speed *= speed_mult
	max_health += hp_bonus
	health = max_health
	_update_health_bar()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(hit_flash_timer - delta, 0.0)
		_update_hit_flash()

	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(attack_cooldown_timer - delta, 0.0)

	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		move_and_slide()
		return

	if knockback_vel.length_squared() > 0.05:
		knockback_vel = knockback_vel.move_toward(Vector3.ZERO, 24.0 * delta)
	else:
		knockback_vel = Vector3.ZERO

	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D

	var player_alive: bool = player != null and is_instance_valid(player) and not bool(player.get("is_dead"))

	if not player_alive:
		state = "patrol"
	else:
		var to_player: Vector3 = player.global_position - global_position
		var horiz_dist: float = Vector2(to_player.x, to_player.z).length()
		var vert_dist: float = absf(to_player.y)

		if state == "windup":
			pass
		elif horiz_dist <= attack_range and vert_dist <= 2.4 and _has_line_of_sight(player.global_position):
			state = "attack"
		elif horiz_dist <= detect_range:
			state = "chase"
		else:
			state = "patrol"

	match state:
		"patrol":
			_process_patrol(delta)
		"chase":
			_process_chase(delta)
		"attack":
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta) + knockback_vel.x
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta) + knockback_vel.z
			if player_alive:
				_face_horizontal(player.global_position, delta)
				if attack_cooldown_timer <= 0.0:
					state = "windup"
					windup_timer = attack_windup
		"windup":
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta) + knockback_vel.x
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta) + knockback_vel.z
			if player_alive:
				_face_horizontal(player.global_position, delta)
			windup_timer -= delta
			if windup_timer <= 0.0:
				_execute_attack(player_alive)
				attack_cooldown_timer = attack_cooldown
				state = "attack"

	move_and_slide()
	_animate_enemy(delta)
	_orient_health_bar()


func _process_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta) + knockback_vel.x
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta) + knockback_vel.z
		return

	var target: Vector3 = patrol_points[patrol_index]
	var offset: Vector3 = target - global_position
	offset.y = 0.0
	if offset.length() < 1.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		target = patrol_points[patrol_index]
		offset = target - global_position
		offset.y = 0.0

	if offset.length_squared() > 0.001:
		var dir: Vector3 = offset.normalized()
		velocity.x = dir.x * patrol_speed + knockback_vel.x
		velocity.z = dir.z * patrol_speed + knockback_vel.z
		_face_horizontal(target, delta)
	else:
		velocity.x = knockback_vel.x
		velocity.z = knockback_vel.z


func _process_chase(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var offset: Vector3 = player.global_position - global_position
	offset.y = 0.0
	if offset.length_squared() <= 0.001:
		velocity.x = knockback_vel.x
		velocity.z = knockback_vel.z
		return

	var dir: Vector3 = offset.normalized()
	dir = _steer_around_obstacles(dir)
	velocity.x = dir.x * move_speed + knockback_vel.x
	velocity.z = dir.z * move_speed + knockback_vel.z
	_face_horizontal(global_position + dir, delta)


func _steer_around_obstacles(desired_dir: Vector3) -> Vector3:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + desired_dir * 1.4, 1, [get_rid()])
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return desired_dir

	var right_dir: Vector3 = desired_dir.rotated(Vector3.UP, deg_to_rad(-55.0))
	var left_dir: Vector3 = desired_dir.rotated(Vector3.UP, deg_to_rad(55.0))
	var q_right := PhysicsRayQueryParameters3D.create(origin, origin + right_dir * 1.4, 1, [get_rid()])
	if space_state.intersect_ray(q_right).is_empty():
		return right_dir.normalized()
	var q_left := PhysicsRayQueryParameters3D.create(origin, origin + left_dir * 1.4, 1, [get_rid()])
	if space_state.intersect_ray(q_left).is_empty():
		return left_dir.normalized()
	return desired_dir


func _has_line_of_sight(target_pos: Vector3) -> bool:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from_pt: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
	var to_pt: Vector3 = target_pos + Vector3(0.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt, 1, [get_rid()])
	return space_state.intersect_ray(query).is_empty()


func _face_horizontal(target_pos: Vector3, delta: float) -> void:
	var diff: Vector3 = target_pos - global_position
	diff.y = 0.0
	if diff.length_squared() <= 0.0005:
		return
	var target_yaw: float = atan2(-diff.x, -diff.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _execute_attack(player_alive: bool) -> void:
	if not player_alive or player == null or not is_instance_valid(player):
		return
	var to_player: Vector3 = player.global_position - global_position
	var horiz_dist: float = Vector2(to_player.x, to_player.z).length()
	if horiz_dist <= attack_range + 0.5 and absf(to_player.y) <= 2.5 and _has_line_of_sight(player.global_position):
		if player.has_method("take_damage"):
			player.take_damage(damage, global_position)


func take_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	health = maxi(0, health - amount)
	hit_flash_timer = 0.16
	_update_hit_flash()
	_update_health_bar()

	var kb := Vector3(knockback_dir.x, 0.0, knockback_dir.z)
	if kb.length_squared() > 0.001:
		knockback_vel = kb.normalized() * 8.0

	if health <= 0:
		_die()


func _die() -> void:
	is_dead = true
	state = "dead"
	var col := get_node_or_null("CollisionShape3D")
	if col is CollisionShape3D:
		(col as CollisionShape3D).set_deferred("disabled", true)
	if hp_bar_root != null:
		hp_bar_root.visible = false
	if MissionManager != null:
		MissionManager.register_kill()
	died.emit(self, global_position)

	var tween := create_tween()
	if visuals != null:
		tween.tween_property(visuals, "rotation:x", deg_to_rad(-85.0), 0.22)
		tween.parallel().tween_property(visuals, "scale", Vector3.ONE * 0.1, 0.35).set_delay(0.15)
	tween.tween_callback(queue_free)


func _update_hit_flash() -> void:
	if body_mesh == null:
		return
	var mat := body_mesh.get_surface_override_material(0)
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if hit_flash_timer > 0.0:
			sm.emission_enabled = true
			sm.emission = Color(1.0, 0.85, 0.75)
			sm.emission_energy_multiplier = 2.2
		else:
			sm.emission_enabled = false


func _update_health_bar() -> void:
	if hp_bar_fill == null:
		return
	var ratio: float = clampf(float(health) / float(maxi(1, max_health)), 0.0, 1.0)
	hp_bar_fill.scale.x = maxf(0.01, ratio)
	hp_bar_fill.position.x = -(1.0 - ratio) * 0.45
	if hp_bar_root != null:
		hp_bar_root.visible = health < max_health and not is_dead


func _orient_health_bar() -> void:
	if hp_bar_root == null or not hp_bar_root.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var cam_pos := Vector3(cam.global_position.x, hp_bar_root.global_position.y, cam.global_position.z)
		if hp_bar_root.global_position.distance_squared_to(cam_pos) > 0.001:
			hp_bar_root.look_at(cam_pos, Vector3.UP)


func _animate_enemy(delta: float) -> void:
	if is_dead:
		return
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.2:
		_walk_phase += delta * horiz_speed * 2.2
		var swing: float = sin(_walk_phase) * 0.55
		if left_leg != null:
			left_leg.rotation.x = swing
		if right_leg != null:
			right_leg.rotation.x = -swing
	else:
		if left_leg != null:
			left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		if right_leg != null:
			right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, clampf(10.0 * delta, 0.0, 1.0))

	if sword_arm != null:
		if state == "windup":
			sword_arm.rotation.x = lerp(sword_arm.rotation.x, deg_to_rad(-115.0), clampf(16.0 * delta, 0.0, 1.0))
		elif attack_cooldown_timer > attack_cooldown - 0.18:
			sword_arm.rotation.x = lerp(sword_arm.rotation.x, deg_to_rad(45.0), clampf(25.0 * delta, 0.0, 1.0))
		else:
			sword_arm.rotation.x = lerp(sword_arm.rotation.x, deg_to_rad(10.0), clampf(10.0 * delta, 0.0, 1.0))
