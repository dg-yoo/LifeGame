extends Control
class_name VJoystick
## 모바일용 가상 조이스틱. 드래그 방향을 dir_changed(Vector2)로 알린다.

signal dir_changed(dir: Vector2)

const BASE_R := 78.0
const KNOB_R := 36.0

var _center: Vector2
var _knob: Vector2
var _active := false
var _touch_index := -1

func _ready() -> void:
	custom_minimum_size = Vector2(BASE_R * 2 + 24, BASE_R * 2 + 24)
	_center = custom_minimum_size * 0.5
	_knob = _center
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	draw_circle(_center, BASE_R, Color(0.36, 0.30, 0.42, 0.28))
	draw_circle(_center, BASE_R, Color(1, 1, 1, 0.18))
	draw_arc(_center, BASE_R, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
	draw_circle(_knob, KNOB_R, Color(1, 0.56, 0.69, 0.85))
	draw_circle(_knob, KNOB_R, Color(1, 1, 1, 0.3))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_active = true; _touch_index = event.index
			_update(event.position)
		elif event.index == _touch_index:
			_release()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update(event.position)
	elif event is InputEventMouseButton:
		if event.pressed:
			_active = true; _update(event.position)
		else:
			_release()
	elif event is InputEventMouseMotion and _active:
		_update(event.position)

func _update(pos: Vector2) -> void:
	var off := pos - _center
	if off.length() > BASE_R:
		off = off.normalized() * BASE_R
	_knob = _center + off
	queue_redraw()
	dir_changed.emit(off / BASE_R)

func _release() -> void:
	_active = false; _touch_index = -1
	_knob = _center
	queue_redraw()
	dir_changed.emit(Vector2.ZERO)
