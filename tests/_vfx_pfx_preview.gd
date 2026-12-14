extends SceneTree
## 临时：粒子库（pixelfx）里带风/腾空感的候选，用完可删。

const Pxfx = preload("res://scripts/pfx.gd")

const CANDS := [
	["ice/blizzard-vortex", 1.0],
	["ice/frost-breath", 1.0],
	["spawn/poof", 1.0],
	["spawn/disintegrate", 1.0],
]

const COLS := 4
const CELL := Vector2(400, 300)
const SHOTS := [0.40, 0.90, 1.50]
const OUT := "res://tests/_vfx_pfx_%d.png"
const TILE := 48.0

var _t := 0.0
var _idx := 0
var _items: Array = []


func _initialize() -> void:
	var bg := Node2D.new()
	root.add_child(bg)
	bg.draw.connect(_draw_bg.bind(bg))
	for i in CANDS.size():
		var c := Vector2(200.0 + float(i % COLS) * CELL.x, 150.0 + float(i / COLS) * CELL.y)
		var node := Pxfx.spawn(root, String(CANDS[i][0]), c, {"scale": float(CANDS[i][1])})
		_items.append([String(CANDS[i][0]), c, node != null])


func _draw_bg(node: Node2D) -> void:
	node.draw_rect(Rect2(Vector2.ZERO, Vector2(1600, 900)), Color(0.10, 0.12, 0.16))
	var font := ThemeDB.fallback_font
	for it in _items:
		var c: Vector2 = it[1]
		for gx in 3:
			for gy in 3:
				var p := c + Vector2(float(gx - 1) * TILE, float(gy - 1) * TILE)
				node.draw_rect(Rect2(p - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
					Color(0.22, 0.30, 0.24), true)
				node.draw_rect(Rect2(p - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
					Color(0.45, 0.60, 0.48), false, 1.0)
		node.draw_string(font, Vector2(c.x - 180.0, c.y - 110.0),
			"%s%s" % [String(it[0]), "" if bool(it[2]) else "  (SPAWN FAILED)"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.9, 0.9))


func _process(delta: float) -> bool:
	_t += delta
	if _idx < SHOTS.size() and _t >= float(SHOTS[_idx]):
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png(OUT % (_idx + 1))
			print("shot %d saved" % (_idx + 1))
		_idx += 1
	return _t > 2.2
