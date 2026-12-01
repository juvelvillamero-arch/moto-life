class_name TouchScrollHelper
extends Node
## Enables comfortable finger-swipe and mouse-drag scrolling anywhere inside a
## ScrollContainer or RichTextLabel (even over buttons/cards), with smooth
## inertia, accidental-tap prevention, and oversized touch-friendly scrollbars.

const DRAG_THRESHOLD_PX: float = 10.0

var _target: Control
var _pressing: bool = false
var _dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _accum_x: float = 0.0
var _accum_y: float = 0.0
var _velocity: Vector2 = Vector2.ZERO
var _last_drag_msec: int = 0
var _block_release_until_msec: int = 0


static func attach(target: Control) -> TouchScrollHelper:
	if target == null:
		return null
	for c in target.get_children():
		if c is TouchScrollHelper:
			return c as TouchScrollHelper
	if target is ScrollContainer:
		var sc := target as ScrollContainer
		sc.scroll_deadzone = maxi(sc.scroll_deadzone, 12)
	apply_scrollbar_style(target)
	var helper := TouchScrollHelper.new()
	helper.name = "TouchScrollHelper"
	helper._target = target
	target.add_child(helper)
	return helper


static func apply_scrollbar_style(target: Control) -> void:
	if target == null:
		return
	var th := build_touch_scrollbar_theme()
	if target is ScrollContainer:
		var sc := target as ScrollContainer
		var hb := sc.get_h_scroll_bar()
		if hb:
			hb.theme = th
			hb.custom_minimum_size.y = maxf(hb.custom_minimum_size.y, 16.0)
		var vb := sc.get_v_scroll_bar()
		if vb:
			vb.theme = th
			vb.custom_minimum_size.x = maxf(vb.custom_minimum_size.x, 16.0)
	elif target is RichTextLabel:
		var rtl := target as RichTextLabel
		var rvb := rtl.get_v_scroll_bar()
		if rvb:
			rvb.theme = th
			rvb.custom_minimum_size.x = maxf(rvb.custom_minimum_size.x, 16.0)


static func build_touch_scrollbar_theme() -> Theme:
	var th := Theme.new()

	var h_track := StyleBoxFlat.new()
	h_track.bg_color = Color(0.08, 0.11, 0.16, 0.90)
	h_track.border_color = Color(0.22, 0.30, 0.42, 0.65)
	h_track.set_border_width_all(1)
	h_track.set_corner_radius_all(8)
	h_track.content_margin_top = 7.0
	h_track.content_margin_bottom = 7.0
	h_track.content_margin_left = 4.0
	h_track.content_margin_right = 4.0

	var h_grab := StyleBoxFlat.new()
	h_grab.bg_color = Color(0.42, 0.56, 0.74, 0.92)
	h_grab.border_color = Color(0.72, 0.84, 0.98, 0.45)
	h_grab.set_border_width_all(1)
	h_grab.set_corner_radius_all(8)
	h_grab.content_margin_top = 7.0
	h_grab.content_margin_bottom = 7.0

	var h_hover := h_grab.duplicate() as StyleBoxFlat
	h_hover.bg_color = Color(0.32, 0.74, 0.98, 0.98)

	var h_press := h_grab.duplicate() as StyleBoxFlat
	h_press.bg_color = Color(0.98, 0.56, 0.16, 1.0)

	th.set_stylebox("scroll", "HScrollBar", h_track)
	th.set_stylebox("scroll_focus", "HScrollBar", h_track)
	th.set_stylebox("grabber", "HScrollBar", h_grab)
	th.set_stylebox("grabber_highlight", "HScrollBar", h_hover)
	th.set_stylebox("grabber_pressed", "HScrollBar", h_press)

	var v_track := h_track.duplicate() as StyleBoxFlat
	v_track.content_margin_top = 4.0
	v_track.content_margin_bottom = 4.0
	v_track.content_margin_left = 7.0
	v_track.content_margin_right = 7.0

	var v_grab := h_grab.duplicate() as StyleBoxFlat
	v_grab.content_margin_top = 0.0
	v_grab.content_margin_bottom = 0.0
	v_grab.content_margin_left = 7.0
	v_grab.content_margin_right = 7.0

	var v_hover := v_grab.duplicate() as StyleBoxFlat
	v_hover.bg_color = Color(0.32, 0.74, 0.98, 0.98)

	var v_press := v_grab.duplicate() as StyleBoxFlat
	v_press.bg_color = Color(0.98, 0.56, 0.16, 1.0)

	th.set_stylebox("scroll", "VScrollBar", v_track)
	th.set_stylebox("scroll_focus", "VScrollBar", v_track)
	th.set_stylebox("grabber", "VScrollBar", v_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", v_hover)
	th.set_stylebox("grabber_pressed", "VScrollBar", v_press)

	return th


func _ready() -> void:
	if _target == null:
		_target = get_parent() as Control
	set_process(true)
	set_process_input(true)


func _process(delta: float) -> void:
	if _target == null or not _target.is_visible_in_tree():
		_velocity = Vector2.ZERO
		return
	if _dragging or _pressing:
		return
	if _velocity.length_squared() < 16.0:
		_velocity = Vector2.ZERO
		return
	_apply_scroll_delta(_velocity * delta)
	_velocity = _velocity.lerp(Vector2.ZERO, clampf(delta * 8.5, 0.0, 1.0))


func _input(event: InputEvent) -> void:
	if _target == null or not _target.is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.index != 0:
			return
		if st.pressed:
			_begin_press(st.position)
		else:
			if _dragging:
				_block_release_until_msec = Time.get_ticks_msec() + 140
				_cancel_pressed_buttons(_target)
				_finish_drag()
				get_viewport().set_input_as_handled()
			else:
				_pressing = false
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != 0 or not _pressing:
			return
		_handle_drag(sd.position)
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			if _dragging or Time.get_ticks_msec() <= _block_release_until_msec:
				_cancel_pressed_buttons(_target)
				_finish_drag()
				get_viewport().set_input_as_handled()
			return
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _target is ScrollContainer and _can_scroll_x() and not _can_scroll_y():
				if _target.get_global_rect().has_point(mb.position) and not _is_blocked_by_overlay(mb.position):
					var step := -52.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 52.0
					_apply_scroll_delta(Vector2(-step, 0.0))
					get_viewport().set_input_as_handled()


func _begin_press(pos: Vector2) -> void:
	_pressing = false
	_dragging = false
	_velocity = Vector2.ZERO
	if not _target.get_global_rect().has_point(pos):
		return
	if _is_on_scrollbar(pos):
		return
	if _is_blocked_by_overlay(pos):
		return
	if not _can_scroll_x() and not _can_scroll_y():
		return
	_pressing = true
	_press_pos = pos
	_last_pos = pos
	_last_drag_msec = Time.get_ticks_msec()
	if _target is ScrollContainer:
		var sc := _target as ScrollContainer
		_accum_x = float(sc.scroll_horizontal)
		_accum_y = float(sc.scroll_vertical)
	elif _target is RichTextLabel:
		var rtl := _target as RichTextLabel
		var vb := rtl.get_v_scroll_bar()
		_accum_x = 0.0
		_accum_y = vb.value if vb else 0.0


func _handle_drag(pos: Vector2) -> void:
	var can_x := _can_scroll_x()
	var can_y := _can_scroll_y()
	if not can_x and not can_y:
		return

	if not _dragging:
		var dx := absf(pos.x - _press_pos.x)
		var dy := absf(pos.y - _press_pos.y)
		var triggered := false
		if can_x and not can_y:
			triggered = dx >= DRAG_THRESHOLD_PX
		elif can_y and not can_x:
			triggered = dy >= DRAG_THRESHOLD_PX
		else:
			triggered = Vector2(dx, dy).length() >= DRAG_THRESHOLD_PX
		if not triggered:
			return
		_dragging = true
		_last_pos = pos
		_last_drag_msec = Time.get_ticks_msec()
		_cancel_pressed_buttons(_target)
		get_viewport().set_input_as_handled()
		return

	var delta := pos - _last_pos
	var now_ms := Time.get_ticks_msec()
	var dt := maxf(float(now_ms - _last_drag_msec) / 1000.0, 0.008)
	_last_pos = pos
	_last_drag_msec = now_ms

	_apply_scroll_delta(delta)
	var inst_vel := Vector2(
		delta.x / dt if can_x else 0.0,
		delta.y / dt if can_y else 0.0
	)
	if inst_vel.length() > 2600.0:
		inst_vel = inst_vel.normalized() * 2600.0
	_velocity = _velocity.lerp(inst_vel, 0.45)
	get_viewport().set_input_as_handled()


func _finish_drag() -> void:
	_pressing = false
	_dragging = false
	if Time.get_ticks_msec() - _last_drag_msec > 90:
		_velocity = Vector2.ZERO


func _apply_scroll_delta(delta: Vector2) -> void:
	if _target is ScrollContainer:
		var sc := _target as ScrollContainer
		if _can_scroll_x():
			var hb := sc.get_h_scroll_bar()
			var max_x := maxf(0.0, hb.max_value - hb.page) if hb else 0.0
			_accum_x = clampf(_accum_x - delta.x, 0.0, max_x)
			sc.scroll_horizontal = int(round(_accum_x))
			if _accum_x <= 0.0 or _accum_x >= max_x:
				_velocity.x = 0.0
		if _can_scroll_y():
			var vb := sc.get_v_scroll_bar()
			var max_y := maxf(0.0, vb.max_value - vb.page) if vb else 0.0
			_accum_y = clampf(_accum_y - delta.y, 0.0, max_y)
			sc.scroll_vertical = int(round(_accum_y))
			if _accum_y <= 0.0 or _accum_y >= max_y:
				_velocity.y = 0.0
	elif _target is RichTextLabel:
		var rtl := _target as RichTextLabel
		var rvb := rtl.get_v_scroll_bar()
		if rvb and rvb.max_value > rvb.page:
			var max_ry := maxf(0.0, rvb.max_value - rvb.page)
			_accum_y = clampf(_accum_y - delta.y, 0.0, max_ry)
			rvb.value = _accum_y
			if _accum_y <= 0.0 or _accum_y >= max_ry:
				_velocity.y = 0.0


func _can_scroll_x() -> bool:
	if not (_target is ScrollContainer):
		return false
	var sc := _target as ScrollContainer
	if sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		return false
	var hb := sc.get_h_scroll_bar()
	return hb != null and hb.max_value > hb.page + 1.0


func _can_scroll_y() -> bool:
	if _target is ScrollContainer:
		var sc := _target as ScrollContainer
		if sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
			return false
		var vb := sc.get_v_scroll_bar()
		return vb != null and vb.max_value > vb.page + 1.0
	if _target is RichTextLabel:
		var rtl := _target as RichTextLabel
		var rvb := rtl.get_v_scroll_bar()
		return rtl.scroll_active and rvb != null and rvb.max_value > rvb.page + 1.0
	return false


func _is_on_scrollbar(pos: Vector2) -> bool:
	if _target is ScrollContainer:
		var sc := _target as ScrollContainer
		var hb := sc.get_h_scroll_bar()
		if hb and hb.visible and hb.get_global_rect().grow(4.0).has_point(pos):
			return true
		var vb := sc.get_v_scroll_bar()
		if vb and vb.visible and vb.get_global_rect().grow(4.0).has_point(pos):
			return true
	elif _target is RichTextLabel:
		var rtl := _target as RichTextLabel
		var rvb := rtl.get_v_scroll_bar()
		if rvb and rvb.visible and rvb.get_global_rect().grow(4.0).has_point(pos):
			return true
	return false


func _is_blocked_by_overlay(pos: Vector2) -> bool:
	var my_win := _target.get_window()
	if my_win == null or not my_win.visible:
		return true
	if _has_visible_child_window(my_win):
		return true
	var cur: Node = _target
	while cur != null and cur != my_win:
		var par := cur.get_parent()
		if par == null:
			break
		var my_idx := cur.get_index()
		for i in range(my_idx + 1, par.get_child_count()):
			var sib := par.get_child(i)
			if sib is Control:
				var sc := sib as Control
				if sc.visible and sc.mouse_filter == Control.MOUSE_FILTER_STOP and sc.get_global_rect().has_point(pos):
					return true
		cur = par
	return false


func _has_visible_child_window(node: Node) -> bool:
	for c in node.get_children():
		if c is Window:
			var w := c as Window
			if w.visible:
				return true
		if _has_visible_child_window(c):
			return true
	return false


func _cancel_pressed_buttons(node: Node) -> void:
	for c in node.get_children():
		if c is BaseButton:
			var btn := c as BaseButton
			if not btn.disabled:
				btn.disabled = true
				btn.disabled = false
				if btn.has_focus():
					btn.release_focus()
		_cancel_pressed_buttons(c)
