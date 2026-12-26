extends Control

var player: Node = null

var _joy_finger_id: int = -1
var _look_finger_id: int = -1
var _attack_finger_id: int = -1
var _jump_finger_id: int = -1
var _dash_finger_id: int = -1

var _joy_origin: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_vector: Vector2 = Vector2.ZERO
var _joy_radius: float = 88.0

var _dash_ratio: float = 0.0
var _is_mobile_ui: bool = false


func _ready() -> void:
	_is_mobile_ui = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_default_joy_origin()
	resized.connect(_reset_default_joy_origin)


func set_player(p: Node) -> void:
	player = p


func set_dash_cooldown(remaining: float, total: float) -> void:
	if total <= 0.0:
		_dash_ratio = 0.0
	else:
		_dash_ratio = clampf(remaining / total, 0.0, 1.0)
	queue_redraw()


func _reset_default_joy_origin() -> void:
	_joy_origin = Vector2(150.0, maxf(180.0, size.y - 145.0))
	_joy_knob = _joy_origin
	queue_redraw()


func _get_attack_center() -> Vector2:
	return Vector2(size.x - 145.0, size.y - 135.0)


func _get_jump_center() -> Vector2:
	return Vector2(size.x - 285.0, size.y - 105.0)


func _get_dash_center() -> Vector2:
	return Vector2(size.x - 110.0, size.y - 275.0)


func _input(event: InputEvent) -> void:
	if player == null or not is_instance_valid(player) or get_tree().paused:
		_clear_all_touches()
		return
	if bool(player.get("is_dead")):
		_clear_all_touches()
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_handle_screen_touch(touch)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_screen_drag(drag)


func _handle_screen_touch(touch: InputEventScreenTouch) -> void:
	var pos: Vector2 = touch.position
	if touch.pressed:
		if pos.y < 105.0 and (pos.x > size.x - 180.0 or pos.x < 280.0):
			return

		if pos.distance_to(_get_attack_center()) <= 72.0 and _attack_finger_id == -1:
			_attack_finger_id = touch.index
			if player.has_method("trigger_attack"):
				player.trigger_attack()
			queue_redraw()
			return

		if pos.distance_to(_get_jump_center()) <= 54.0 and _jump_finger_id == -1:
			_jump_finger_id = touch.index
			if player.has_method("trigger_jump"):
				player.trigger_jump()
			queue_redraw()
			return

		if pos.distance_to(_get_dash_center()) <= 54.0 and _dash_finger_id == -1:
			_dash_finger_id = touch.index
			if player.has_method("trigger_dash"):
				player.trigger_dash()
			queue_redraw()
			return

		if pos.x < size.x * 0.45 and pos.y >= 105.0 and _joy_finger_id == -1:
			_joy_finger_id = touch.index
			_joy_origin = Vector2(
				clampf(pos.x, _joy_radius + 24.0, size.x * 0.42),
				clampf(pos.y, 180.0, size.y - (_joy_radius + 24.0))
			)
			_update_joystick(pos)
			return

		if pos.x >= size.x * 0.45 and pos.y >= 105.0 and _look_finger_id == -1:
			_look_finger_id = touch.index
			return
	else:
		if touch.index == _joy_finger_id:
			_joy_finger_id = -1
			_joy_vector = Vector2.ZERO
			_reset_default_joy_origin()
			if player.has_method("set_touch_move"):
				player.set_touch_move(Vector2.ZERO, false)
		elif touch.index == _look_finger_id:
			_look_finger_id = -1
		elif touch.index == _attack_finger_id:
			_attack_finger_id = -1
			queue_redraw()
		elif touch.index == _jump_finger_id:
			_jump_finger_id = -1
			queue_redraw()
		elif touch.index == _dash_finger_id:
			_dash_finger_id = -1
			queue_redraw()


func _handle_screen_drag(drag: InputEventScreenDrag) -> void:
	if drag.index == _joy_finger_id:
		_update_joystick(drag.position)
	elif drag.index == _look_finger_id:
		if player.has_method("add_camera_look"):
			player.add_camera_look(Vector2(-drag.relative.x * 0.0055, -drag.relative.y * 0.0055))


func _update_joystick(pos: Vector2) -> void:
	var offset: Vector2 = pos - _joy_origin
	if offset.length() > _joy_radius:
		offset = offset.normalized() * _joy_radius
	_joy_knob = _joy_origin + offset
	_joy_vector = offset / _joy_radius
	if player != null and player.has_method("set_touch_move"):
		player.set_touch_move(_joy_vector, _joy_vector.length() > 0.85)
	queue_redraw()


func _clear_all_touches() -> void:
	if _joy_finger_id != -1 or _attack_finger_id != -1 or _jump_finger_id != -1 or _dash_finger_id != -1 or _look_finger_id != -1:
		_joy_finger_id = -1
		_look_finger_id = -1
		_attack_finger_id = -1
		_jump_finger_id = -1
		_dash_finger_id = -1
		_joy_vector = Vector2.ZERO
		_reset_default_joy_origin()
		if player != null and is_instance_valid(player) and player.has_method("set_touch_move"):
			player.set_touch_move(Vector2.ZERO, false)


func _draw() -> void:
	if size.x < 100.0 or size.y < 100.0:
		return

	var base_alpha: float = 0.82 if _is_mobile_ui else 0.42

	# Virtual Joystick
	draw_circle(_joy_origin, _joy_radius, Color(0.08, 0.1, 0.18, 0.42 * base_alpha))
	draw_arc(_joy_origin, _joy_radius, 0.0, TAU, 48, Color(0.25, 0.85, 1.0, 0.65 * base_alpha), 3.0)
	draw_circle(_joy_knob, 34.0, Color(0.25, 0.88, 1.0, 0.78 * base_alpha))
	draw_arc(_joy_knob, 34.0, 0.0, TAU, 32, Color(0.85, 0.98, 1.0, 0.9 * base_alpha), 2.0)

	# Action buttons
	_draw_action_button(_get_attack_center(), 64.0, "SLASH", Color(0.95, 0.24, 0.36), _attack_finger_id != -1, base_alpha)
	_draw_action_button(_get_jump_center(), 46.0, "JUMP", Color(0.22, 0.85, 0.95), _jump_finger_id != -1, base_alpha)

	var dash_col: Color = Color(0.68, 0.38, 1.0) if _dash_ratio <= 0.01 else Color(0.35, 0.35, 0.45)
	_draw_action_button(_get_dash_center(), 46.0, "DASH", dash_col, _dash_finger_id != -1, base_alpha)
	if _dash_ratio > 0.01:
		draw_arc(_get_dash_center(), 46.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _dash_ratio), 32, Color(0.85, 0.7, 1.0, 0.9), 4.0)


func _draw_action_button(center: Vector2, radius: float, label_text: String, col: Color, pressed: bool, alpha: float) -> void:
	var fill_alpha: float = (0.68 if pressed else 0.38) * alpha
	var border_alpha: float = (1.0 if pressed else 0.8) * alpha
	draw_circle(center, radius, Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, fill_alpha))
	draw_arc(center, radius, 0.0, TAU, 40, Color(col.r, col.g, col.b, border_alpha), 3.0)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 18 if radius > 55.0 else 15
	var text_size: Vector2 = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var text_pos: Vector2 = center - Vector2(text_size.x * 0.5, -text_size.y * 0.3)
	draw_string(font, text_pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 1.0, 1.0, border_alpha))
