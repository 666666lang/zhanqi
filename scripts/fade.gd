extends RefCounted
## 场景切换用的淡出 / 淡入：一块全屏黑幕挂在最上层，过渡期间顺便挡住鼠标。
## 不带 class_name，使用方各自 preload，免得依赖编辑器的全局类缓存。

const OUT_TIME := 0.24
const IN_TIME := 0.30
const COLOR := Color(0.02, 0.01, 0.05, 1.0)


static func _make(host: Node, alpha: float) -> ColorRect:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var rect := ColorRect.new()
	rect.color = Color(COLOR, alpha)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	host.add_child(layer)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect


## 淡出到黑 → 执行 mid（开面板或切场景）→ 再淡入。
## mid 里切了场景的话，黑幕跟着旧场景一起没，新场景自己调 fade_in()。
static func transition(host: Node, mid: Callable) -> void:
	var rect := _make(host, 0.0)
	var tw := host.create_tween()
	tw.tween_property(rect, "color:a", 1.0, OUT_TIME)
	tw.tween_callback(mid)
	tw.tween_property(rect, "color:a", 0.0, IN_TIME)
	tw.tween_callback(rect.queue_free)


## 场景开场：从全黑淡入。
static func fade_in(host: Node) -> void:
	var rect := _make(host, 1.0)
	var tw := host.create_tween()
	tw.tween_property(rect, "color:a", 0.0, IN_TIME)
	tw.tween_callback(rect.queue_free)
