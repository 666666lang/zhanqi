class_name FloatText
extends Node2D
## 伤害飘字：上浮 + 淡出。

const LIFE := 0.85

var text := ""
var color := Art.CREAM
var size_mult := 1.0   # 字号倍率（暴击飘字会放大）
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	position.y -= 30.0 * delta * (1.0 - 0.6 * _t / LIFE)
	queue_redraw()
	if _t >= LIFE:
		queue_free()


func _draw() -> void:
	var k := clampf(_t / LIFE, 0.0, 1.0)
	var a := clampf(1.0 - pow(k, 2.4), 0.0, 1.0)
	var pop := 1.0 + 0.3 * clampf(1.0 - k * 6.0, 0.0, 1.0)
	var sz := int(round(22.0 * pop * size_mult))
	var f := Art.font(true)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var pos := Vector2(-w * 0.5, 8)
	for o in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.6)]:
		draw_string(f, pos + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(Art.INK, a * 0.9))
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(color, a))
