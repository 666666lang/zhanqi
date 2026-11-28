class_name Projectile
extends Node2D
## 远程攻击的飞行物：箭 / 法球，飞到位后回调（用来放命中特效）。
## 素材：gameMaker/素材/mini/HumansProjectiles.png（16×16 一格）。

const SHEET := "res://assets/mini/projectiles.png"
const AXE_SHEET := "res://assets/mini/throwing_axe.png"
static var _tex: Texture2D
static var _axe_tex: Texture2D

var _tex_override: Texture2D
var _src := Rect2(0, 0, 16, 16)
var _scale := 2.0
var _on_done: Callable
var _spin := false
var _spin_f := 0
var _spin_t := 0.0


static func spawn(parent: Node, from: Vector2, to: Vector2, is_mage: bool,
		on_done: Callable) -> void:
	if parent == null:
		return
	if _tex == null and ResourceLoader.exists(SHEET):
		_tex = load(SHEET)
	if _tex == null:
		on_done.call()
		return
	var proj := Projectile.new()
	proj.position = from
	# 箭：第一帧；法球：第三行的光环帧
	proj._src = Rect2(32, 32, 16, 16) if is_mage else Rect2(0, 0, 16, 16)
	proj._scale = 2.6 if is_mage else 1.8
	proj._on_done = on_done
	var dir := to - from
	if not is_mage:
		proj.rotation = dir.angle()
	parent.add_child(proj)
	var dur := clampf(dir.length() / 900.0, 0.10, 0.30)
	var tw := proj.create_tween()
	tw.tween_property(proj, "position", to, dur) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(proj._finish)


## 飞斧：4 帧旋转的斧头，从 from 飞到 to。
static func spawn_axe(parent: Node, from: Vector2, to: Vector2, on_done: Callable) -> void:
	if parent == null:
		return
	if _axe_tex == null and ResourceLoader.exists(AXE_SHEET):
		_axe_tex = load(AXE_SHEET)
	if _axe_tex == null:
		on_done.call()
		return
	var proj := Projectile.new()
	proj._tex_override = _axe_tex
	proj.position = from
	proj._src = Rect2(0, 0, 16, 16)
	proj._scale = 2.2
	proj._spin = true
	proj._on_done = on_done
	parent.add_child(proj)
	var dur := clampf((to - from).length() / 700.0, 0.14, 0.34)
	var tw := proj.create_tween()
	tw.tween_property(proj, "position", to, dur) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(proj._finish)


func _process(delta: float) -> void:
	if not _spin:
		return
	_spin_t += delta
	if _spin_t >= 0.045:
		_spin_t = 0.0
		_spin_f = (_spin_f + 1) % 4
		_src = Rect2(_spin_f * 16, 0, 16, 16)
		queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 55
	queue_redraw()


func _draw() -> void:
	var tex: Texture2D = _tex_override if _tex_override != null else _tex
	if tex == null:
		return
	var w := _src.size.x * _scale
	draw_texture_rect_region(tex, Rect2(-w * 0.5, -w * 0.5, w, w), _src)


func _finish() -> void:
	if _on_done.is_valid():
		_on_done.call()
	queue_free()
