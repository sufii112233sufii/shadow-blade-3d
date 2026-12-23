extends CharacterBody3D

@export var detect_range := 15.0
@export var attack_range := 2.0
@export var attack_cooldown := 1.2
@export var damage := 15
@export var move_speed := 3.5

var player: Node3D = null
var gravity := ProjectSettings.get_setting("physics/3d/default_gravity")
var state := "patrol"
var last_attack := 0.0
var patrol_points: Array[Vector3] = []
var patrol_index := 0

func _ready():
    player = get_tree().get_first_node_in_group("player")

func _physics_process(delta):
    if not is_on_floor():
        velocity.y -= gravity * delta
    if not player:
        return

    var dist = global_position.distance_to(player.global_position)
    if dist <= attack_range:
        state = "attack"
    elif dist <= detect_range:
        state = "chase"
    else:
        state = "patrol"

    match state:
        "patrol":
            if patrol_points.size() > 0:
                var target = patrol_points[patrol_index]
                var dir = (target - global_position).normalized()
                velocity.x = dir.x * move_speed
                velocity.z = dir.z * move_speed
                if global_position.distance_to(target) < 1.0:
                    patrol_index = (patrol_index + 1) % patrol_points.size()
        "chase":
            var dir = (player.global_position - global_position).normalized()
            velocity.x = dir.x * move_speed
            velocity.z = dir.z * move_speed
            look_at(player.global_position, Vector3.UP)
        "attack":
            velocity.x = 0
            velocity.z = 0
            look_at(player.global_position, Vector3.UP)
            if Time.get_ticks_msec() / 1000.0 - last_attack >= attack_cooldown:
                last_attack = Time.get_ticks_msec() / 1000.0
                if player.has_method("take_damage"):
                    player.take_damage(damage)
    move_and_slide()
