extends CharacterBody3D

signal health_changed(current_hp: int, max_hp: int)
signal dash_cooldown_changed(remaining: float, total: float)
signal died

@export var speed: float = 6.0
@export var sprint_speed: float = 9.2
@export var jump_velocity: float = 6.8
@export var turn_speed: float = 14.0
@export var deceleration: float = 34.0
@export var max_health: int = 100
@export var attack_damage: int = 35
@export var attack_range: float = 2.6
@export var dash_speed: float = 18.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 1.0
@export var mouse_sensitivity: float = 0.0028

var gravity: float = 16.0
var health: int = 100
var is_dead: bool = false

var camera_yaw: float = 0.0
var camera_pitch: float = -0.34
var coyote_timer: float = 0.0
var invuln_timer: float = 0.0
var hit_flash_timer: float = 0.0

var attack_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var combo_step: int = 0
var _hit_ids_this_swing: Array[int] = []

var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_dir: Vector3 = Vector3.FORWARD

var touch_move_input: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var _walk_phase: float = 0.0

@onready var visuals: Node3D = get_node_or_null("Visuals")
@onready var camera_pivot: Node3D = get_node_or_null("CameraPivot")
@onready var spring_arm: SpringArm3D = get_node_or_null("CameraPivot/SpringArm3D")
@onready var sword_hitbox: Area3D = get_node_or_null("Visuals/SwordHitbox")
@onready var sword_arm: Node3D = get_node_or_null("Visuals/SwordArm")
@onready var left_arm: Node3D = get_node_or_null("Visuals/LeftArm")
@onready var left_leg: Node3D = get_node_or_null("Visuals/LeftLeg")
@onready var right_leg: Node3D = get_node_or_null("Visuals/RightLeg")
@onready var slash_arc: MeshInstance3D = get_node_or_null("Visuals/SlashArc")
@onready var body_mesh: MeshInstance3D = get_node_or_null("Visuals/Torso")


func _ready() -> void:
	add_to_group("player")
	health = max_health
	if camera_pivot != null:
		camera_pivot.top_level = true
		camera_pivot.global_position = global_position + Vector3(0.0, 1.35, 0.0)
		camera_pivot.rotation = Vector3(camera_pitch, camera_yaw, 0.0)
	if spring_arm != null:
		spring_arm.add_excluded_object(get_rid())
	if slash_arc != null:
		slash_arc.visible = false
	health_changed.emit(health, max_health)
	dash_cooldown_changed.emit(0.0, dash_cooldown)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		add_camera_look(Vector2(-mm.relative.x * mouse_sensitivity, -mm.relative.y * mouse_sensitivity))


func add_camera_look(delta_angles: Vector2) -> void:
	camera_yaw = wrapf(camera_yaw + delta_angles.x, -PI, PI)
	camera_pitch = clampf(camera_pitch + delta_angles.y, deg_to_rad(-58.0), deg_to_rad(18.0))


func set_touch_move(vec: Vector2, sprinting: bool = false) -> void:
	touch_move_input = vec.limit_length(1.0)
	touch_sprint = sprinting


func trigger_attack() -> void:
	if is_dead or attack_cooldown_timer > 0.0:
		return
	attack_timer = 0.22
	attack_cooldown_timer = 0.36
	combo_step = (combo_step + 1) % 2
	_hit_ids_this_swing.clear()
	if slash_arc != null:
		slash_arc.visible = true
		slash_arc.rotation.z = 0.22 if combo_step == 0 else -0.22
		slash_arc.scale = Vector3.ONE * 1.05
	SoundFX.play("slash", 0.08, -3.0)
	_apply_sword_hits()


func trigger_jump() -> void:
	if is_dead:
		return
	if coyote_timer > 0.0:
		velocity.y = jump_velocity
		coyote_timer = 0.0
		SoundFX.play("jump", 0.07, -6.0)


func trigger_dash() -> void:
	if is_dead or dash_cooldown_timer > 0.0:
		return
	var move_vec: Vector2 = _get_combined_move_input()
	if move_vec.length_squared() > 0.02:
		var cam_basis := Basis(Vector3.UP, camera_yaw)
		var dir: Vector3 = cam_basis * Vector3(move_vec.x, 0.0, move_vec.y)
		dir.y = 0.0
		dash_dir = dir.normalized()
	elif visuals != null:
		dash_dir = (-visuals.global_transform.basis.z).normalized()
	else:
		dash_dir = Vector3.FORWARD

	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	invuln_timer = maxf(invuln_timer, dash_duration + 0.08)
	dash_cooldown_changed.emit(dash_cooldown_timer, dash_cooldown)
	SoundFX.play("dash", 0.08, -4.0)


func _get_combined_move_input() -> Vector2:
	var kb: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var combined: Vector2 = kb + touch_move_input
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func _physics_process(delta: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(invuln_timer - delta, 0.0)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(hit_flash_timer - delta, 0.0)
		_update_hit_flash()

	if attack_cooldown_timer > 0.0:
		attack_cooldown_timer = maxf(attack_cooldown_timer - delta, 0.0)
	if attack_timer > 0.0:
		attack_timer = maxf(attack_timer - delta, 0.0)
		_apply_sword_hits()
		if attack_timer <= 0.0 and slash_arc != null:
			slash_arc.visible = false

	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
		dash_cooldown_changed.emit(dash_cooldown_timer, dash_cooldown)

	if not is_on_floor():
		velocity.y -= gravity * delta
		coyote_timer = maxf(coyote_timer - delta, 0.0)
	else:
		coyote_timer = 0.12

	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		move_and_slide()
		_update_camera(delta)
		return

	if Input.is_action_just_pressed("jump"):
		trigger_jump()
	if Input.is_action_just_pressed("attack"):
		trigger_attack()
	if Input.is_action_just_pressed("dash"):
		trigger_dash()

	if dash_timer > 0.0:
		dash_timer = maxf(dash_timer - delta, 0.0)
		velocity.x = dash_dir.x * dash_speed
		velocity.z = dash_dir.z * dash_speed
		if visuals != null:
			var dash_rot: float = atan2(-dash_dir.x, -dash_dir.z)
			visuals.rotation.y = lerp_angle(visuals.rotation.y, dash_rot, clampf(24.0 * delta, 0.0, 1.0))
	else:
		var input_dir: Vector2 = _get_combined_move_input()
		var sprinting: bool = Input.is_action_pressed("sprint") or touch_sprint or touch_move_input.length() > 0.85
		var cur_speed: float = sprint_speed if sprinting else speed

		var cam_basis := Basis(Vector3.UP, camera_yaw)
		var direction: Vector3 = cam_basis * Vector3(input_dir.x, 0.0, input_dir.y)
		direction.y = 0.0

		if direction.length_squared() > 0.001:
			direction = direction.normalized()
			var move_scale: float = clampf(input_dir.length(), 0.25, 1.0)
			velocity.x = direction.x * cur_speed * move_scale
			velocity.z = direction.z * cur_speed * move_scale
			if visuals != null:
				var target_rot: float = atan2(-direction.x, -direction.z)
				visuals.rotation.y = lerp_angle(visuals.rotation.y, target_rot, clampf(turn_speed * delta, 0.0, 1.0))
		else:
			velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
			velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)

	move_and_slide()
	_update_camera(delta)
	_animate_character(delta)


func _update_camera(delta: float) -> void:
	if camera_pivot == null:
		return
	var target_pivot: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
	camera_pivot.global_position = camera_pivot.global_position.lerp(target_pivot, clampf(16.0 * delta, 0.0, 1.0))
	camera_pivot.rotation = Vector3(camera_pitch, camera_yaw, 0.0)


func _apply_sword_hits() -> void:
	var lvl_bonus: int = 0
	if MissionManager != null:
		lvl_bonus = (MissionManager.get_player_level() - 1) * 4
	var total_damage: int = attack_damage + lvl_bonus

	var candidates: Array[Node3D] = []
	if sword_hitbox != null:
		for body in sword_hitbox.get_overlapping_bodies():
			if body is Node3D and body.is_in_group("enemy"):
				candidates.append(body as Node3D)

	var forward_dir: Vector3 = -visuals.global_transform.basis.z if visuals != null else Vector3.FORWARD
	forward_dir.y = 0.0
	forward_dir = forward_dir.normalized()

	for enemy_node in get_tree().get_nodes_in_group("enemy"):
		if not (enemy_node is Node3D):
			continue
		var en := enemy_node as Node3D
		if candidates.has(en):
			continue
		var to_enemy: Vector3 = en.global_position - global_position
		to_enemy.y = 0.0
		var dist: float = to_enemy.length()
		if dist <= attack_range and (dist < 0.9 or forward_dir.dot(to_enemy.normalized()) >= 0.1):
			candidates.append(en)

	for enemy_node in candidates:
		if not is_instance_valid(enemy_node):
			continue
		var id: int = enemy_node.get_instance_id()
		if _hit_ids_this_swing.has(id):
			continue
		if enemy_node.has_method("take_damage"):
			_hit_ids_this_swing.append(id)
			var knock: Vector3 = enemy_node.global_position - global_position
			knock.y = 0.0
			if knock.length_squared() > 0.001:
				knock = knock.normalized()
			else:
				knock = forward_dir
			enemy_node.take_damage(total_damage, knock)
			SoundFX.play("hit", 0.08, -2.0)


func take_damage(amount: int, _source_pos: Vector3 = Vector3.ZERO) -> void:
	if is_dead or invuln_timer > 0.0:
		return
	health = maxi(0, health - amount)
	invuln_timer = 0.45
	hit_flash_timer = 0.18
	_update_hit_flash()
	health_changed.emit(health, max_health)
	SoundFX.play("hurt", 0.08, -2.0)

	if health <= 0:
		is_dead = true
		if slash_arc != null:
			slash_arc.visible = false
		if visuals != null:
			visuals.rotation.x = deg_to_rad(-75.0)
		died.emit()


func heal(amount: int) -> void:
	if is_dead:
		return
	health = mini(max_health, health + amount)
	health_changed.emit(health, max_health)
	SoundFX.play("heal", 0.05, -4.0)


func _update_hit_flash() -> void:
	if body_mesh == null:
		return
	var mat := body_mesh.get_surface_override_material(0)
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if hit_flash_timer > 0.0:
			sm.emission_enabled = true
			sm.emission = Color(1.0, 0.2, 0.25)
			sm.emission_energy_multiplier = 1.8
		else:
			sm.emission_enabled = false


func _animate_character(delta: float) -> void:
	if visuals == null:
		return
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()

	if is_on_floor() and horiz_speed > 0.25:
		_walk_phase += delta * horiz_speed * 2.1
		var swing: float = sin(_walk_phase) * 0.65
		if left_leg != null:
			left_leg.rotation.x = swing
		if right_leg != null:
			right_leg.rotation.x = -swing
		if left_arm != null:
			left_arm.rotation.x = -swing * 0.8
	else:
		if left_leg != null:
			left_leg.rotation.x = lerp(left_leg.rotation.x, 0.25 if not is_on_floor() else 0.0, clampf(12.0 * delta, 0.0, 1.0))
		if right_leg != null:
			right_leg.rotation.x = lerp(right_leg.rotation.x, -0.2 if not is_on_floor() else 0.0, clampf(12.0 * delta, 0.0, 1.0))
		if left_arm != null:
			left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, clampf(12.0 * delta, 0.0, 1.0))

	if sword_arm != null:
		if attack_timer > 0.0:
			var prog: float = 1.0 - (attack_timer / 0.22)
			var start_y: float = -1.2 if combo_step == 0 else 1.2
			var end_y: float = 1.2 if combo_step == 0 else -1.2
			sword_arm.rotation.x = deg_to_rad(-45.0)
			sword_arm.rotation.y = lerpf(start_y, end_y, prog)
			if slash_arc != null:
				slash_arc.rotation.y = lerpf(start_y * 0.8, end_y * 0.8, prog)
		else:
			sword_arm.rotation.x = lerp(sword_arm.rotation.x, deg_to_rad(10.0), clampf(14.0 * delta, 0.0, 1.0))
			sword_arm.rotation.y = lerp(sword_arm.rotation.y, 0.0, clampf(14.0 * delta, 0.0, 1.0))
