class_name BoardFrame
extends Control
## 棋盘视口的外框：盖在 SubViewport 之上，只负责画边和内侧压暗，不参与交互。

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Art.round_rect(self, r.grow(-1.0), 16.0, Color(0, 0, 0, 0), Color(0, 0, 0, 0.45), 14.0)
	Art.round_rect(self, r.grow(-0.5), 16.0, Color(0, 0, 0, 0), Color(Art.PANEL_EDGE, 0.95), 2.0)
