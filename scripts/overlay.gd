class_name Overlay
extends Control
## 全屏覆盖层：战斗结束面板，显示后可点击继续。

signal continue_pressed

var _shown := false
var _won := false
var _hint := "点击继续"
var _halo: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modulate.a = 0.0
	_make_halo()


func _make_halo() -> void:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5).length() * 2.0
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.4)))
	_halo = ImageTexture.create_from_image(img)


func show_result(won: bool, hint := "点击继续") -> void:
	_won = won
	_hint = hint
	_shown = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


func _gui_input(event: InputEvent) -> void:
	if not _shown:
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		continue_pressed.emit()
		accept_event()


func _draw() -> void:
	if not _shown:
		return

	var center := size * 0.5
	var accent := Art.GOLD if _won else Art.CRIMSON
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.05, 0.55), true)

	var rect := Rect2(center - Vector2(206, 82), Vector2(412, 164))
	draw_texture_rect(_halo, Rect2(center - Vector2(300, 230), Vector2(600, 460)), false,
		Color(accent, 0.6))
	Art.round_rect(self, rect.grow(9.0), 27.0, Color(accent, 0.10))
	Art.round_rect(self, rect, 20.0, Color(Art.PANEL_HI, 0.98))
	Art.round_rect(self, rect.grow(-1.0), 19.0, Color(0, 0, 0, 0), Color(accent, 0.85), 2.0)
	Art.round_rect(self, rect.grow(-8.0), 14.0, Color(0, 0, 0, 0), Color(accent, 0.16), 1.0)

	var title := "胜  利" if _won else "失  败"
	Art.text(self, Vector2(rect.position.x + 2.0, rect.position.y + 27.0), title, 40,
		Color(0, 0, 0, 0.45), true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	Art.text(self, Vector2(rect.position.x, rect.position.y + 25.0), title, 40,
		accent, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	Art.round_rect(self, Rect2(center.x - 42.0, rect.position.y + 84.0, 84.0, 1.5), 0.75,
		Color(accent, 0.45))
	Art.text(self, Vector2(rect.position.x, rect.position.y + 94.0),
		"敌人 已被击倒" if _won else "剑士 倒下了", 15, Art.CREAM, false,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	Art.text(self, Vector2(rect.position.x, rect.position.y + 124.0),
		_hint, 12, Color(Art.MUTED, 0.9), false, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
