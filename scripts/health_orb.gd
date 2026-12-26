extends Area3D

@export var heal_amount: int = 22
@export var lifetime: float = 18.0

var _time: float = 0.0
var _base_y: float = 0.75

@onready var mesh: MeshInstance3D = get_node_or_null("MeshInstance3D")


func _ready() -> void:
	_base_y = position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if mesh != null:
		mesh.rotation.y += delta * 2.4
		mesh.position.y = sin(_time * 3.2) * 0.14
	if _time >= lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("heal"):
		body.heal(heal_amount)
		queue_free()
