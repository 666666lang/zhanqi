class_name LootPanel
extends Control
## 战斗结束的战利品弹窗：每一行都要玩家点一下才入账，点完这一行就消失；
## 底部按钮返回地图。

signal row_claimed(kind: String, at: Vector2)   # 玩家点了哪一行（"gold" / "treasure"）和那一行图标的屏幕位置
signal continue_pressed

const PANEL_W := 460.0
const ROW_H := 56.0
const ROW_GAP := 8.0
const HEAD_H := 60.0
const FOOT_H := 104.0
const BTN_W := 200.0
const BTN_H := 46.0
const ICON := 34.0

var gold_tex: Texture2D = null   # 金币图标（由战斗场景传进来）

var _shown := false
var _rows: Array = []             # [{kind, name, text, note, icon, color}]
var _halo: ImageTexture
var _panel := Rect2()
var _row_rects: Array = []
var _btn_rect := Rect2()
var _hover_row := -1              # 鼠标停在哪一行（-1 = 没有）
var _hover_btn := false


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


## rows: [{kind, name, text, note, icon, color}] —— 每行点一下就领取并消失。
func show_loot(rows: Array) -> void:
	_rows = rows.duplicate()
	_hover_row = -1
	_hover_btn = false
	_shown = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_layout()
	queue_redraw()
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


func _layout() -> void:
	var center := size * 0.5
	var n := _rows.size()
	var rows_h := ROW_H * n + ROW_GAP * maxi(0, n - 1)
	var ph := HEAD_H + rows_h + FOOT_H
	_panel = Rect2(center - Vector2(PANEL_W, ph) * 0.5, Vector2(PANEL_W, ph))
	_row_rects.clear()
	var y := _panel.position.y + HEAD_H
	for i in n:
		_row_rects.append(Rect2(_panel.position.x + 22.0, y, PANEL_W - 44.0, ROW_H))
		y += ROW_H + ROW_GAP
	_btn_rect = Rect2(center.x - BTN_W * 0.5, _panel.end.y - FOOT_H + 36.0, BTN_W, BTN_H)


func _row_at(p: Vector2) -> int:
	for i in _rows.size():
		if (_row_rects[i] as Rect2).has_point(p):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not _shown:
		return
	_layout()
	if event is InputEventMouseMotion:
		var h := _row_at(event.position)
		var hb := _btn_rect.has_point(event.position)
		if h != _hover_row or hb != _hover_btn:
			_hover_row = h
			_hover_btn = hb
			queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _row_at(event.position)
		if i >= 0:
			var row: Dictionary = _rows[i]
			var r := _row_rects[i] as Rect2
			_rows.remove_at(i)   # 领到后这一行就消失
			_hover_row = -1
			row_claimed.emit(String(row.get("kind", "")), r.position + Vector2(32.0, r.size.y * 0.5))
			queue_redraw()
		elif _btn_rect.has_point(event.position):
			continue_pressed.emit()
		accept_event()


func _draw() -> void:
	if not _shown:
		return
	_layout()
	var center := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.05, 0.55), true)
	draw_texture_rect(_halo, Rect2(center - Vector2(320, 250), Vector2(640, 500)), false,
		Color(Art.GOLD, 0.6))
	Art.round_rect(self, _panel.grow(9.0), 27.0, Color(Art.GOLD, 0.10))
	Art.round_rect(self, _panel, 20.0, Color(Art.PANEL_HI, 0.98))
	Art.round_rect(self, _panel.grow(-1.0), 19.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.85), 2.0)
	Art.round_rect(self, _panel.grow(-8.0), 14.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.16), 1.0)

	var px := _panel.position.x
	Art.text(self, Vector2(px, _panel.position.y + 20.0), "战斗胜利，敌人已击倒", 18, Art.CREAM, true,
		HORIZONTAL_ALIGNMENT_CENTER, PANEL_W)

	for i in _rows.size():
		_draw_row(i, _row_rects[i])

	var hint := "已全部领取" if _rows.is_empty() else "不点就返回地图，就拿不到"
	Art.text(self, Vector2(px, _panel.end.y - FOOT_H + 8.0), hint, 12, Color(Art.MUTED, 0.9), false,
		HORIZONTAL_ALIGNMENT_CENTER, PANEL_W)
	var hot := _hover_btn
	Art.round_rect(self, _btn_rect, 14.0,
		Color(Art.PURPLE_DEEP, 0.85) if hot else Color(Art.PANEL, 0.92),
		Color(Art.PURPLE_SOFT, 1.0 if hot else 0.75), 1.6)
	var lab := "返回地图"
	var lw := Art.measure(lab, 16, true)
	Art.text(self, _btn_rect.position + Vector2((BTN_W - lw) * 0.5, 13.0), lab, 16, Art.CREAM, true)


func _draw_row(i: int, r: Rect2) -> void:
	var row: Dictionary = _rows[i]
	var kind := String(row.get("kind", ""))
	var hot := i == _hover_row
	# 可领取的一行：金色描边，鼠标压上去更亮
	Art.round_rect(self, r, 12.0, Color(Art.GOLD, 0.20 if hot else 0.10),
		Color(Art.GOLD, 1.0 if hot else 0.7), 2.0)

	var ic := r.position + Vector2(32.0, r.size.y * 0.5)
	if kind == "gold":
		if gold_tex != null:
			draw_texture_rect(gold_tex, Rect2(ic - Vector2(ICON, ICON) * 0.5, Vector2(ICON, ICON)), false)
		else:
			Art.treasure_icon(self, ic, Art.GOLD)
	elif kind == "treasure":
		var accent := Color(String(row.get("color", "f06a80")))
		Art.round_rect(self, Rect2(ic - Vector2(18, 18), Vector2(36, 36)), 10.0,
			Color(accent, 0.13), Color(accent, 0.45), 1.2)
		if not Art.treasure_glyph(self, ic, 30.0, String(row.get("icon", ""))):
			Art.treasure_icon(self, ic, accent)
	else:
		Art.treasure_icon(self, ic, Art.PURPLE_SOFT)

	Art.text(self, r.position + Vector2(60.0, 9.0), String(row.get("name", "")), 17, Art.CREAM, true)
	Art.text(self, r.position + Vector2(60.0, 33.0), String(row.get("note", "")), 12, Color(Art.MUTED, 0.95))
	var val := String(row.get("text", ""))
	if val != "":
		Art.text(self, r.position + Vector2(60.0, 15.0), val, 21, Art.GOLD, true,
			HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 76.0)
