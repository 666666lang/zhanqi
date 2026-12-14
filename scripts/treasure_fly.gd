class_name TreasureFly
extends Control
## 获得宝物时的特效：宝物的虚影从大变小，最后落到宝物栏里它自己的位置。
## 用法：TreasureFly.play(铺满全屏的 Control, 宝物图标路径, 起点中心, 宝物栏里那一格)

const START_SIZE := 150.0   # 起点边长（像素）
const TIME := 0.7           # 飞行时间（秒）
const TRAIL := 2            # 拖几道残影
const TRAIL_GAP := 0.08     # 残影之间隔多少进度
const FADE_IN := 0.1        # 开头这一段淡入
const FADE_FROM := 0.82     # 最后这一段淡掉，融进宝物栏里的真图标
const ALPHA := 0.62         # 虚影的透明度
const PULSE_SIZE := 150.0   # 机制生效：虚影最后放大到多大
const PULSE_TIME := 3.0     # 机制生效：播多久（秒）
const PULSE_ALPHA := 0.85   # 机制生效：起点透明度，之后越来越透明

var _icon := ""
var _from := Vector2.ZERO
var _to := Rect2()
var _k := 0.0
var _grow := false


static func play(host: Node, icon_path: String, from: Vector2, to: Rect2) -> void:
	if host == null or icon_path == "" or not ResourceLoader.exists(icon_path):
		return
	var fx := TreasureFly.new()
	fx._icon = icon_path
	fx._from = from
	fx._to = to
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := fx.create_tween()
	tw.tween_method(fx._set_k, 0.0, 1.0, TIME)
	tw.tween_callback(fx.queue_free)


## 宝物的机制生效：虚影在宝物栏那一格由小变大、越来越透明，最后消失。
static func pulse(host: Node, icon_path: String, slot: Rect2) -> void:
	if host == null or icon_path == "" or not ResourceLoader.exists(icon_path):
		return
	var fx := TreasureFly.new()
	fx._icon = icon_path
	fx._from = slot.get_center()
	fx._to = slot
	fx._grow = true
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := fx.create_tween()
	tw.tween_method(fx._set_k, 0.0, 1.0, PULSE_TIME)
	tw.tween_callback(fx.queue_free)


func _set_k(k: float) -> void:
	_k = k
	queue_redraw()


func _draw() -> void:
	if _grow:
		# 机制生效：停在宝物栏那一格不动，由小变大、越来越透明
		var side2 := lerpf(_to.size.x, PULSE_SIZE, _k)
		var a2 := PULSE_ALPHA * (1.0 - _k)
		if a2 > 0.004:
			Art.treasure_glyph(self, _from, side2, _icon, Color(1, 1, 1, a2))
		return
	for i in range(TRAIL, -1, -1):
		var k := clampf(_k - float(i) * TRAIL_GAP, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)   # 先快后慢，像被吸进宝物栏
		var side := lerpf(START_SIZE, _to.size.x, e)
		var c := _from.lerp(_to.get_center(), e)
		var a := ALPHA if i == 0 else ALPHA * 0.42 / float(i)
		if k < FADE_IN:
			a *= k / FADE_IN
		if k > FADE_FROM:
			a *= 1.0 - (k - FADE_FROM) / (1.0 - FADE_FROM)
		if a <= 0.004:
			continue
		Art.treasure_glyph(self, c, side, _icon, Color(1, 1, 1, a))
