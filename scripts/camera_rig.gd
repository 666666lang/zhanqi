class_name CameraRig
extends Camera2D
## 战术摄像机：自动平滑跟随行动单位，滚轮以镜头中心缩放，并把视野夹在棋盘范围内。

const ZOOM_MIN := 0.7
const ZOOM_MAX := 1.8
const ZOOM_STEP := 0.12
const FOLLOW_SPEED := 5.0
const ZOOM_SPEED := 14.0

var board_size := Vector2(1200, 1200)
var view_size := Vector2(920, 840)
var target := Vector2.ZERO

var _zoom_now := 1.0
var _zoom_target := 1.0


func setup(p_board: Vector2, p_view: Vector2, start: Vector2, initial_zoom := 1.0) -> void:
	board_size = p_board
	view_size = p_view
	_zoom_now = initial_zoom
	_zoom_target = initial_zoom
	target = _clamped(start)
	position = target
	zoom = Vector2(_zoom_now, _zoom_now)
	make_current()


## 把镜头对准某个世界坐标（会自动夹在棋盘内）。
func follow(world_pos: Vector2) -> void:
	target = _clamped(world_pos)


func zoom_by(steps: float) -> void:
	_zoom_target = clampf(_zoom_target + steps, ZOOM_MIN, ZOOM_MAX)
	target = _clamped(target)


func zoom_level() -> float:
	return _zoom_now


## 镜头是否已经停稳（移动 / 缩放都到位了）。
func is_settled() -> bool:
	return position.distance_to(target) < 0.8 \
		and absf(_zoom_now - _zoom_target) < 0.002


func _process(delta: float) -> void:
	position = position.lerp(target, 1.0 - exp(-FOLLOW_SPEED * delta))
	_zoom_now = lerpf(_zoom_now, _zoom_target, 1.0 - exp(-ZOOM_SPEED * delta))
	zoom = Vector2(_zoom_now, _zoom_now)


func _clamped(p: Vector2) -> Vector2:
	var half := view_size * 0.5 / _zoom_target
	var lo := half
	var hi := board_size - half
	var out := p
	out.x = board_size.x * 0.5 if hi.x <= lo.x else clampf(p.x, lo.x, hi.x)
	out.y = board_size.y * 0.5 if hi.y <= lo.y else clampf(p.y, lo.y, hi.y)
	return out
