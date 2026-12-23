extends CharacterBody3D

@export var speed := 5.0
@export var sprint_speed := 8.0
@export var jump_velocity := 6.0
@export var turn_speed := 120.0

var gravity := ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var anim: AnimationPlayer = null

func _ready():
    if has_node("AnimationPlayer"):
        anim = $AnimationPlayer

func _physics_process(delta):
    if not is_on_floor():
        velocity.y -= gravity * delta

    var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var sprinting = Input.is_key_pressed(KEY_SHIFT)
    var cur_speed = sprint_speed if sprinting else speed

    var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    if direction:
        velocity.x = direction.x * cur_speed
        velocity.z = direction.z * cur_speed
        var target_rot = atan2(direction.x, direction.z)
        rotation.y = lerp_angle(rotation.y, target_rot, turn_speed * delta / 100.0)
    else:
        velocity.x = move_toward(velocity.x, 0, cur_speed)
        velocity.z = move_toward(velocity.z, 0, cur_speed)

    if Input.is_action_just_pressed("jump") and is_on_floor():
        velocity.y = jump_velocity

    move_and_slide()

    if anim:
        anim.speed_scale = 1.0 + (1.0 if sprinting else 0.0)
        if velocity.length() > 0.1:
            anim.play("run")
        else:
            anim.play("idle")
