extends Node2D
## 升级特效：金色光环扩散 + 上升光点 + 「升级！Lv.N」飘字。约 1.2 秒后自毁。

var title := "升级！"
var level_text := ""
var _t := 0.0
var _dur := 1.25
var _sparks: Array = []


func _ready() -> void:
	z_index = 40
	var rng := RandomNumberGenerator.new()
	rng.seed = 20240117
	for i in 14:
		_sparks.append({
			"x": rng.randf_range(-26.0, 26.0),
			"delay": rng.randf_range(0.0, 0.45),
			"rise": rng.randf_range(46.0, 86.0),
			"r": rng.randf_range(1.2, 2.6),
		})


func _process(delta: float) -> void:
	_t += delta
	if _t >= _dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / _dur, 0.0, 1.0)
	# 战场镜头是拉远的，整体放大一点才看得清
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.8, 1.8))

	# 底部光斑
	var glow_a := clampf(1.0 - k * 1.4, 0.0, 1.0)
	Art.ellipse(self, Vector2(0, 2), 30.0 + k * 18.0, (30.0 + k * 18.0) * 0.36,
		Color(1.0, 0.83, 0.35, 0.18 * glow_a))

	# 两道扩散光环
	for i in 2:
		var p := clampf((_t - float(i) * 0.14) / 0.6, 0.0, 1.0)
		if p <= 0.0:
			continue
		var rr := 12.0 + p * 42.0
		Art.ellipse(self, Vector2(0, 2), rr, rr * 0.40, Color(0, 0, 0, 0.0), 2.6,
			Color(1.0, 0.85, 0.40, (1.0 - p) * 0.95))

	# 上升光点
	for s in _sparks:
		var st := _t - float(s["delay"])
		if st <= 0.0:
			continue
		var life := clampf(st / 0.75, 0.0, 1.0)
		if life >= 1.0:
			continue
		var pos := Vector2(float(s["x"]) * (1.0 - life * 0.35), -8.0 - float(s["rise"]) * life)
		Art.circle(self, pos, float(s["r"]) * (1.0 - life * 0.55),
			Color(1.0, 0.90, 0.55, (1.0 - life) * 0.95))

	# 光柱
	var beam := clampf((_t - 0.05) / 0.45, 0.0, 1.0)
	if beam > 0.0 and beam < 1.0:
		var bh := 120.0 * beam
		Art.round_rect(self, Rect2(-13.0, -bh, 26.0, bh), 10.0,
			Color(1.0, 0.86, 0.42, 0.16 * (1.0 - beam)))

	# 文字
	var tk := clampf((_t - 0.10) / 1.0, 0.0, 1.0)
	var ty := -74.0 - tk * 22.0
	var ta := 1.0 - clampf((tk - 0.55) / 0.45, 0.0, 1.0)
	Art.text(self, Vector2(-70, ty), title, 20, Color(1.0, 0.86, 0.42, ta), true,
		HORIZONTAL_ALIGNMENT_CENTER, 140)
	if level_text != "":
		Art.text(self, Vector2(-70, ty + 24.0), level_text, 15,
			Color(1.0, 0.96, 0.82, ta), true, HORIZONTAL_ALIGNMENT_CENTER, 140)
