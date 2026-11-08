extends CanvasLayer
class_name ClanBomberTouchOverlay

## ClanBomberTouchOverlay: On-Screen Touch-Steuerung für Tablets & WebGL2
## Bietet ein 4-Wege-Steuerkreuz (D-Pad links), Bomben-Button (rechts) und Pause-Taste.

signal bomb_pressed
signal pause_pressed

@export var force_visible: bool = false
@export var dpad_radius: float = 75.0

var is_touch_active: bool = false
var is_gameplay_active: bool = false
var current_direction: Vector2i = Vector2i.ZERO

var _dpad_touch_id: int = -1
var _bomb_touch_id: int = -1

var _dpad_center: Vector2 = Vector2.ZERO
var _dpad_default_pos: Vector2 = Vector2(130.0, 580.0)

var root_control: Control
var dpad_base: Panel
var dpad_knob: Panel
var bomb_btn: Button
var pause_btn: Button

func _ready() -> void:
	layer = 20
	_detect_touch_device()
	if not is_instance_valid(root_control):
		_build_ui()
	_update_visibility()
	var vp = get_viewport()
	if vp and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)

func _detect_touch_device() -> void:
	if force_visible:
		is_touch_active = true
		return
	
	# 1. Native Mobile (Android / iOS)
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		is_touch_active = true
		return
	
	# 2. Web Export (WASM im Browser)
	if OS.has_feature("web"):
		if OS.has_feature("web_android") or OS.has_feature("web_ios"):
			is_touch_active = true
			return
		# In Browsern prüfen, ob ein echter Touchscreen vorhanden ist (z. B. iPadOS)
		if Engine.has_singleton("JavaScriptBridge"):
			var js = Engine.get_singleton("JavaScriptBridge")
			var touch_points = js.eval("('maxTouchPoints' in navigator) ? navigator.maxTouchPoints : 0")
			if touch_points != null and int(touch_points) > 0:
				is_touch_active = true
				return
		is_touch_active = false
		return

	# 3. Desktop Native -> standardmäßig aus
	is_touch_active = false

func toggle_touch_overlay() -> bool:
	is_touch_active = !is_touch_active
	_update_visibility()
	return is_touch_active

func _get_viewport_size() -> Vector2:
	var vp = get_viewport()
	if vp:
		return vp.get_visible_rect().size
	return Vector2(1024.0, 720.0)

func set_gameplay_active(active: bool) -> void:
	is_gameplay_active = active
	_reset_dpad()
	_update_visibility()

func _update_visibility() -> void:
	if not is_instance_valid(root_control):
		return
	root_control.visible = is_touch_active
	var active = is_touch_active and is_gameplay_active
	if is_instance_valid(dpad_base):
		dpad_base.visible = active
	if is_instance_valid(bomb_btn):
		bomb_btn.visible = active
	if is_instance_valid(pause_btn):
		pause_btn.visible = active

func _build_ui() -> void:
	root_control = Control.new()
	root_control.name = "ClanBomberTouchRoot"
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	var vp_size = _get_viewport_size()
	_dpad_default_pos = Vector2(130.0, maxf(vp_size.y - 130.0, 200.0))
	_dpad_center = _dpad_default_pos

	# --- 1. D-Pad Steuerkreuz Basis (Links) ---
	dpad_base = Panel.new()
	dpad_base.name = "DpadBase"
	dpad_base.custom_minimum_size = Vector2(dpad_radius * 2.0, dpad_radius * 2.0)
	dpad_base.size = dpad_base.custom_minimum_size
	dpad_base.position = _dpad_center - Vector2(dpad_radius, dpad_radius)
	dpad_base.mouse_filter = Control.MOUSE_FILTER_STOP
	dpad_base.gui_input.connect(_on_dpad_gui_input)
	
	var base_style = StyleBoxFlat.new()
	base_style.set_corner_radius_all(int(dpad_radius))
	base_style.bg_color = Color(0.08, 0.08, 0.12, 0.5)
	base_style.border_color = Color(0.8, 0.3, 0.1, 0.7)
	base_style.border_width_left = 3
	base_style.border_width_top = 3
	base_style.border_width_right = 3
	base_style.border_width_bottom = 3
	dpad_base.add_theme_stylebox_override("panel", base_style)
	root_control.add_child(dpad_base)

	dpad_knob = Panel.new()
	dpad_knob.name = "DpadKnob"
	var knob_rad = 30.0
	dpad_knob.custom_minimum_size = Vector2(knob_rad * 2.0, knob_rad * 2.0)
	dpad_knob.size = dpad_knob.custom_minimum_size
	dpad_knob.position = Vector2(dpad_radius - knob_rad, dpad_radius - knob_rad)
	dpad_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var knob_style = StyleBoxFlat.new()
	knob_style.set_corner_radius_all(int(knob_rad))
	knob_style.bg_color = Color(1.0, 0.45, 0.1, 0.85)
	knob_style.border_color = Color(1.0, 1.0, 1.0, 0.9)
	knob_style.border_width_left = 2
	knob_style.border_width_top = 2
	knob_style.border_width_right = 2
	knob_style.border_width_bottom = 2
	dpad_knob.add_theme_stylebox_override("panel", knob_style)
	dpad_base.add_child(dpad_knob)

	# --- 2. Bomben-Button (Rechts) ---
	bomb_btn = Button.new()
	bomb_btn.name = "TouchBombBtn"
	bomb_btn.text = "BOMB"
	bomb_btn.focus_mode = Control.FOCUS_NONE
	bomb_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	var b_radius = 48.0
	bomb_btn.custom_minimum_size = Vector2(b_radius * 2.0, b_radius * 2.0)
	bomb_btn.size = bomb_btn.custom_minimum_size
	
	var b_style = StyleBoxFlat.new()
	b_style.set_corner_radius_all(int(b_radius))
	b_style.bg_color = Color(0.2, 0.05, 0.05, 0.75)
	b_style.border_color = Color(1.0, 0.25, 0.2, 0.9)
	b_style.border_width_left = 3
	b_style.border_width_top = 3
	b_style.border_width_right = 3
	b_style.border_width_bottom = 3
	bomb_btn.add_theme_stylebox_override("normal", b_style)
	bomb_btn.add_theme_stylebox_override("pressed", b_style)
	bomb_btn.add_theme_color_override("font_color", Color.WHITE)
	bomb_btn.add_theme_font_size_override("font_size", 16)
	bomb_btn.button_down.connect(_on_bomb_button_down)
	bomb_btn.button_up.connect(_on_bomb_button_up)
	root_control.add_child(bomb_btn)

	# --- 3. Pause Button (Oben Rechts) ---
	pause_btn = Button.new()
	pause_btn.name = "TouchPauseBtn"
	pause_btn.text = "||"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	var p_style = StyleBoxFlat.new()
	p_style.set_corner_radius_all(14)
	p_style.bg_color = Color(0.1, 0.12, 0.18, 0.7)
	p_style.border_color = Color(0.5, 0.6, 0.8, 0.8)
	p_style.border_width_left = 2
	p_style.border_width_top = 2
	p_style.border_width_right = 2
	p_style.border_width_bottom = 2
	pause_btn.add_theme_stylebox_override("normal", p_style)
	pause_btn.add_theme_stylebox_override("pressed", p_style)
	pause_btn.add_theme_font_size_override("font_size", 20)
	pause_btn.pressed.connect(_on_pause_pressed)
	root_control.add_child(pause_btn)

	_layout_buttons(vp_size)

func _layout_buttons(vp_size: Vector2) -> void:
	_dpad_default_pos = Vector2(130.0, maxf(vp_size.y - 130.0, 200.0))
	_dpad_center = _dpad_default_pos
	if is_instance_valid(dpad_base):
		dpad_base.position = _dpad_center - Vector2(dpad_radius, dpad_radius)

	if is_instance_valid(bomb_btn):
		bomb_btn.position = Vector2(vp_size.x - 135.0, vp_size.y - 135.0)

	if is_instance_valid(pause_btn):
		pause_btn.size = Vector2(50.0, 44.0)
		pause_btn.position = Vector2(vp_size.x - 65.0, 16.0)

func _on_viewport_resized() -> void:
	_layout_buttons(_get_viewport_size())

func _on_pause_pressed() -> void:
	pause_pressed.emit()

func _on_bomb_button_down() -> void:
	bomb_pressed.emit()
	_pulse_button(bomb_btn, true)

func _on_bomb_button_up() -> void:
	_pulse_button(bomb_btn, false)

func _on_dpad_gui_input(event: InputEvent) -> void:
	if not is_gameplay_active:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_dpad_touch_id = st.index
			_update_dpad_from_local(st.position)
		elif st.index == _dpad_touch_id:
			_dpad_touch_id = -1
			_reset_dpad()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _dpad_touch_id:
			_update_dpad_from_local(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dpad_touch_id = 999
				_update_dpad_from_local(mb.position)
			else:
				_dpad_touch_id = -1
				_reset_dpad()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and _dpad_touch_id == 999:
			_update_dpad_from_local(mm.position)

func _update_dpad_from_local(local_pos: Vector2) -> void:
	var center := Vector2(dpad_radius, dpad_radius)
	var diff := local_pos - center
	var dist := diff.length()
	if dist > dpad_radius:
		diff = diff.normalized() * dpad_radius

	var knob_rad = 30.0
	if is_instance_valid(dpad_knob):
		dpad_knob.position = (diff + center) - Vector2(knob_rad, knob_rad)

	if dist < 12.0:
		current_direction = Vector2i.ZERO
	else:
		if absf(diff.x) > absf(diff.y):
			current_direction = Vector2i(int(signf(diff.x)), 0)
		else:
			current_direction = Vector2i(0, int(signf(diff.y)))

func _input(event: InputEvent) -> void:
	if not is_touch_active:
		# Auf Desktop-PCs (macOS/Windows/Linux) niemals automatisch per Mausklick/Trackpad aktivieren.
		# Auf nativen Mobilgeräten (iOS/Android) ist is_touch_active bereits via _detect_touch_device() true.
		if not OS.has_feature("mobile") and not OS.has_feature("android") and not OS.has_feature("ios") and not OS.has_feature("web"):
			return
		if event is InputEventScreenTouch and event.pressed:
			is_touch_active = true
			_update_visibility()
		else:
			return

	if not is_gameplay_active:
		return

	# D-Pad Drag-Verfolgung auch wenn der Finger außerhalb der D-Pad-Basis rutscht
	if _dpad_touch_id != -1:
		if event is InputEventScreenDrag and event.index == _dpad_touch_id:
			if is_instance_valid(dpad_base):
				var local_pos = dpad_base.get_global_transform().affine_inverse() * event.position
				_update_dpad_from_local(local_pos)
		elif event is InputEventScreenTouch and event.index == _dpad_touch_id and not event.pressed:
			_dpad_touch_id = -1
			_reset_dpad()
		elif event is InputEventMouseMotion and _dpad_touch_id == 999:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				if is_instance_valid(dpad_base):
					var local_pos = dpad_base.get_global_transform().affine_inverse() * event.position
					_update_dpad_from_local(local_pos)
			else:
				_dpad_touch_id = -1
				_reset_dpad()
		elif event is InputEventMouseButton and _dpad_touch_id == 999 and not event.pressed:
			_dpad_touch_id = -1
			_reset_dpad()

func _unhandled_input(event: InputEvent) -> void:
	# Fallback für programmatische Events
	if not is_touch_active or not is_gameplay_active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_touch_drag(drag.index, drag.position)

func _handle_touch_down(index: int, pos: Vector2) -> void:
	# 1. Bomben-Button Hit-Test
	if is_instance_valid(bomb_btn) and bomb_btn.get_global_rect().has_point(pos):
		_bomb_touch_id = index
		_on_bomb_button_down()
		return

	# 2. D-Pad
	_dpad_touch_id = index
	_dpad_center = pos
	if is_instance_valid(dpad_base):
		dpad_base.position = _dpad_center - Vector2(dpad_radius, dpad_radius)
	_update_dpad(pos)

func _handle_touch_drag(index: int, pos: Vector2) -> void:
	if index == _dpad_touch_id:
		_update_dpad(pos)

func _handle_touch_up(index: int) -> void:
	if index == _dpad_touch_id:
		_dpad_touch_id = -1
		_reset_dpad()
	elif index == _bomb_touch_id:
		_bomb_touch_id = -1
		_on_bomb_button_up()

func _update_dpad(pos: Vector2) -> void:
	var diff = pos - _dpad_center
	var dist = diff.length()
	if dist > dpad_radius:
		diff = diff.normalized() * dpad_radius

	var knob_rad = 30.0
	if is_instance_valid(dpad_knob):
		dpad_knob.position = (diff + Vector2(dpad_radius, dpad_radius)) - Vector2(knob_rad, knob_rad)

	# 4-Wege-Richtung bestimmen
	if dist < 12.0:
		current_direction = Vector2i.ZERO
	else:
		if absf(diff.x) > absf(diff.y):
			current_direction = Vector2i(int(signf(diff.x)), 0)
		else:
			current_direction = Vector2i(0, int(signf(diff.y)))

func _reset_dpad() -> void:
	current_direction = Vector2i.ZERO
	var knob_rad = 30.0
	if is_instance_valid(dpad_knob):
		dpad_knob.position = Vector2(dpad_radius - knob_rad, dpad_radius - knob_rad)
	if is_instance_valid(dpad_base):
		_dpad_center = _dpad_default_pos
		dpad_base.position = _dpad_center - Vector2(dpad_radius, dpad_radius)

func _pulse_button(btn: Button, pressed: bool) -> void:
	if not is_instance_valid(btn):
		return
	var target_scale = Vector2(0.9, 0.9) if pressed else Vector2(1.0, 1.0)
	var tween = create_tween()
	tween.tween_property(btn, "scale", target_scale, 0.08).set_trans(Tween.TRANS_QUAD)
