class_name Art
extends RefCounted
## 共享调色板与绘制工具。
## 视觉方向参考 Slotbound：深紫夜色底、暖色卡通角色、粗描边、发光紫色 UI。

# ---- 基础色 ----
const INK := Color("0e0a18")        # 统一描边色
const BG_TOP := Color("14261d")
const BG_BOTTOM := Color("050a08")
const PANEL := Color("1b1629")
const PANEL_HI := Color("241d38")
const PANEL_EDGE := Color("3b3157")
const CREAM := Color("f4e7cd")
const MUTED := Color("9a8fb8")
const PURPLE := Color("a855f7")
const PURPLE_SOFT := Color("c99bff")
const PURPLE_DEEP := Color("5b2e91")
const GOLD := Color("e9c46a")
const CRIMSON := Color("e0553f")
const TILE_A := Color("1b2c23")
const TILE_B := Color("17251e")
const TEAM_ALLY := Color("f0c15c")
const TEAM_ENEMY := Color("e0553f")

# ---- 字体：优先系统中文字体，保证《剑士》《哥布林》能正常显示 ----
const FONT_NAMES := [
	"Microsoft YaHei UI",
	"Microsoft YaHei",
	"PingFang SC",
	"Noto Sans CJK SC",
	"Source Han Sans SC",
	"SimHei",
]

static var _font_cache: Dictionary = {}


static func font(bold: bool) -> Font:
	var key := 1 if bold else 0
	if _font_cache.has(key):
		return _font_cache[key]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(FONT_NAMES)
	f.font_weight = 700 if bold else 400
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_font_cache[key] = f
	return f


# ---- 文字 ----
## pos 是文字左上角；画的时候自动补上基线偏移。
static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, color: Color,
		bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if s.is_empty() or color.a <= 0.002:
		return
	var f := font(bold)
	ci.draw_string(f, pos + Vector2(0, f.get_ascent(size)), s, align, width, size, color)


static func measure(s: String, size: int, bold := false) -> float:
	return font(bold).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


# ---- 多边形 / 圆 ----
static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color) -> void:
	if pts.size() >= 3:
		ci.draw_colored_polygon(pts, fill)


## 宝物图标：一个底座 + 一颗宝石，26×26。
static var _treasure_tex := {}


## 宝物图标：底座 + 图标（TREASURES[id]["icon"] 的 PNG；没有就退回矢量宝石），26×26。
static func treasure_icon(ci: CanvasItem, center: Vector2, tint: Color,
		icon_path := "") -> void:
	round_rect(ci, Rect2(center - Vector2(13, 13), Vector2(26, 26)), 8.0,
		Color(PANEL, 0.88), Color(GOLD, 0.5), 1.2)
	if icon_path != "":
		if not _treasure_tex.has(icon_path):
			_treasure_tex[icon_path] = load(icon_path) if ResourceLoader.exists(icon_path) else null
		var tex: Texture2D = _treasure_tex[icon_path]
		if tex != null:
			var side := 26.0
			ci.draw_texture_rect(tex, Rect2(center - Vector2(side, side) * 0.5,
				Vector2(side, side)), false)
			return
	var gem := PackedVector2Array([
		center + Vector2(0, -8.5), center + Vector2(6.5, -2.5),
		center + Vector2(0, 8.5), center + Vector2(-6.5, -2.5),
	])
	poly(ci, gem, tint)
	var closed := gem.duplicate()
	closed.append(gem[0])
	ci.draw_polyline(closed, INK, 1.6, true)
	circle(ci, center + Vector2(-2.2, -3.5), 1.4, Color(1, 1, 1, 0.6), 0.0)


## 只画宝物图标贴图（不画底座边框），可按任意边长缩放。
## modulate 用来把已买到的宝物画灰。返回是否画成功。
static func treasure_glyph(ci: CanvasItem, center: Vector2, size: float, icon_path: String,
		modulate := Color(1, 1, 1, 1)) -> bool:
	if icon_path == "" or not ResourceLoader.exists(icon_path):
		return false
	if not _treasure_tex.has(icon_path):
		_treasure_tex[icon_path] = load(icon_path)
	var tex: Texture2D = _treasure_tex[icon_path]
	if tex == null:
		return false
	ci.draw_texture_rect(tex, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)),
		false, modulate)
	return true


static func blob(ci: CanvasItem, pts: PackedVector2Array, fill: Color,
		outline := INK, ow := 3.0) -> void:
	poly(ci, pts, fill)
	if ow > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, outline, ow, true)


static func circle(ci: CanvasItem, center: Vector2, radius: float, fill: Color,
		ow := 0.0, outline := INK, seg := 22) -> void:
	var pts := PackedVector2Array()
	for i in seg:
		pts.append(center + Vector2(cos(TAU * i / seg), sin(TAU * i / seg)) * radius)
	poly(ci, pts, fill)
	if ow > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, outline, ow, true)


static func ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color,
		ow := 0.0, outline := INK, seg := 22) -> void:
	var pts := PackedVector2Array()
	for i in seg:
		pts.append(center + Vector2(cos(TAU * i / seg) * rx, sin(TAU * i / seg) * ry))
	poly(ci, pts, fill)
	if ow > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, outline, ow, true)


static func limb(ci: CanvasItem, a: Vector2, b: Vector2, width: float, fill: Color, ow := 3.0) -> void:
	if ow > 0.0:
		ci.draw_line(a, b, INK, width + ow * 2.0, true)
	ci.draw_line(a, b, fill, width, true)


# ---- 圆角矩形 ----
static func gradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color, bands := 48) -> void:
	var bh := rect.size.y / float(bands)
	for i in bands:
		var t := float(i) / float(maxi(1, bands - 1))
		ci.draw_rect(Rect2(rect.position + Vector2(0, i * bh), Vector2(rect.size.x, bh + 1.0)),
			top.lerp(bottom, pow(t, 0.85)))


static func round_rect_points(rect: Rect2, radius: float, seg := 5) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [
		[rect.position + Vector2(r, r), PI, PI * 1.5],
		[rect.position + Vector2(rect.size.x - r, r), PI * 1.5, TAU],
		[rect.position + Vector2(rect.size.x - r, rect.size.y - r), 0.0, PI * 0.5],
		[rect.position + Vector2(r, rect.size.y - r), PI * 0.5, PI],
	]
	for c in corners:
		var center: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		for i in range(seg + 1):
			var a := lerpf(a0, a1, float(i) / float(seg))
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


static func round_rect(ci: CanvasItem, rect: Rect2, radius: float,
		fill := Color(0, 0, 0, 0), edge := Color(0, 0, 0, 0), ew := 0.0, seg := 5) -> void:
	var pts := round_rect_points(rect, radius, seg)
	if fill.a > 0.0:
		ci.draw_colored_polygon(pts, fill)
	if ew > 0.0 and edge.a > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, edge, ew, true)


# ---- 血条 ----
static func hp_bar(ci: CanvasItem, rect: Rect2, ratio: float, col: Color) -> void:
	round_rect(ci, rect, rect.size.y * 0.5, Color(0.04, 0.03, 0.07, 0.88), Color(0, 0, 0, 0.55), 1.0)
	var inner_h := rect.size.y - 4.0
	var w := maxf(0.0, (rect.size.x - 4.0) * clampf(ratio, 0.0, 1.0))
	if w > 1.0:
		round_rect(ci, Rect2(rect.position + Vector2(2, 2), Vector2(w, inner_h)),
			inner_h * 0.5, col)
