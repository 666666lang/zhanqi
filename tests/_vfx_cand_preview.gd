extends SceneTree
## 临时：白虎「飞走」候选特效对比渲染，用完可删。

class Item extends Node2D:
	var tex: Texture2D
	var fw := 64
	var fh := 64
	var frames := 1
	var ms := 66.7
	var cols := 1
	var sc := 1.0
	var rot := 0.0
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var f := int(t * 1000.0 / ms) % frames
		var cx := float((f % cols) * fw)
		var cy := float((f / cols) * fh)
		draw_set_transform(Vector2.ZERO, rot, Vector2(sc, sc))
		draw_texture_rect_region(tex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh),
			Rect2(cx, cy, fw, fh))


const CAND := [
	["absorb", "res://tests/_vfx_cand/cand_absorb.png", 128, 128, 31, 66.7, 1.0, 0.0],
	["sparkling", "res://tests/_vfx_cand/cand_sparkling.png", 96, 96, 24, 66.7, 1.3, 0.0],
	["dirsmoke (as-is)", "res://tests/_vfx_cand/cand_dirsmoke.png", 64, 64, 21, 66.7, 2.0, 0.0],
	["dirsmoke rot -90", "res://tests/_vfx_cand/cand_dirsmoke.png", 64, 64, 21, 66.7, 2.0, -PI / 2.0],
	["loopsmoke1", "res://tests/_vfx_cand/cand_loopsmoke1.png", 96, 96, 15, 66.7, 1.3, 0.0],
	["loopsmoke2", "res://tests/_vfx_cand/cand_loopsmoke2.png", 64, 64, 16, 66.7, 2.0, 0.0],
	["symsmoke", "res://tests/_vfx_cand/cand_symsmoke.png", 64, 64, 10, 66.7, 2.0, 0.0],
	["warp1", "res://tests/_vfx_cand/cand_warp1.png", 128, 128, 10, 66.7, 1.0, 0.0],
	["warp3", "res://tests/_vfx_cand/cand_warp3.png", 128, 128, 12, 66.7, 1.0, 0.0],
	["aura", "res://tests/_vfx_cand/cand_aura.png", 96, 96, 16, 66.7, 1.3, 0.0],
	["sparkle", "res://tests/_vfx_cand/cand_sparkle.png", 64, 64, 14, 66.7, 2.0, 0.0],
	["dirsmoke rot +90", "res://tests/_vfx_cand/cand_dirsmoke.png", 64, 64, 21, 66.7, 2.0, PI / 2.0],
]

const COLS := 4
const CELL := Vector2(400, 300)
const SHOTS := [0.25, 0.60, 1.00, 1.50]
const OUT := "res://tests/_vfx_cand_%d.png"
const TILE := 48.0

var _t := 0.0
var _idx := 0
var _items: Array = []


func _initialize() -> void:
	var bg := Node2D.new()
	root.add_child(bg)
	bg.draw.connect(_draw_bg.bind(bg))
	for i in CAND.size():
		var c := Vector2(200.0 + float(i % COLS) * CELL.x, 150.0 + float(i / COLS) * CELL.y)
		var e: Array = CAND[i]
		var it := Item.new()
		it.tex = load(String(e[1]))
		it.fw = int(e[2])
		it.fh = int(e[3])
		it.frames = int(e[4])
		it.ms = float(e[5])
		it.sc = float(e[6])
		it.rot = float(e[7])
		it.cols = maxi(1, int(it.tex.get_width() / it.fw))
		it.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		it.position = c
		root.add_child(it)
		_items.append([String(e[0]), c])


func _draw_bg(node: Node2D) -> void:
	node.draw_rect(Rect2(Vector2.ZERO, Vector2(1600, 900)), Color(0.10, 0.12, 0.16))
	var font := ThemeDB.fallback_font
	for it in _items:
		var c: Vector2 = it[1]
		# 白虎占 3x3：画 3x3 格的参考框
		for gx in 3:
			for gy in 3:
				var p := c + Vector2(float(gx - 1) * TILE, float(gy - 1) * TILE)
				node.draw_rect(Rect2(p - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
					Color(0.22, 0.30, 0.24), true)
				node.draw_rect(Rect2(p - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
					Color(0.45, 0.60, 0.48), false, 1.0)
		node.draw_string(font, Vector2(c.x - 180.0, c.y - 110.0), String(it[0]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.9, 0.9))


func _process(delta: float) -> bool:
	_t += delta
	if _idx < SHOTS.size() and _t >= float(SHOTS[_idx]):
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png(OUT % (_idx + 1))
			print("shot %d saved" % (_idx + 1))
		_idx += 1
	return _t > 2.0
