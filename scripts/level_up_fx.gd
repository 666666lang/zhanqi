extends Node2D
## 升级飘字：只有「升级！Lv.N」（画面特效由 PVFX 的 ui/level-up 播）。约 1.5 秒后自毁。

var title := "升级！"
var level_text := ""
var _t := 0.0
var _dur := 1.5


func _ready() -> void:
	z_index = 60


func _process(delta: float) -> void:
	_t += delta
	if _t >= _dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var tk := clampf(_t / _dur, 0.0, 1.0)
	# 战场镜头拉远，放大一点才看得清
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.8, 1.8))
	var rise := -96.0 - tk * 26.0
	var a := 1.0 - clampf((tk - 0.55) / 0.45, 0.0, 1.0)
	# 描边让字在深色战场上也清楚
	for off in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1)]:
		Art.text(self, Vector2(-70, rise) + off, title, 20, Color(0.08, 0.05, 0.02, a * 0.75),
			true, HORIZONTAL_ALIGNMENT_CENTER, 140)
	Art.text(self, Vector2(-70, rise), title, 20, Color(1.0, 0.86, 0.42, a), true,
		HORIZONTAL_ALIGNMENT_CENTER, 140)
	if level_text != "":
		Art.text(self, Vector2(-70, rise + 24.0), level_text, 15,
			Color(1.0, 0.96, 0.82, a), true, HORIZONTAL_ALIGNMENT_CENTER, 140)
