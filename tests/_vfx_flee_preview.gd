extends SceneTree
## 临时：按 main.gd → _flee_vfx() 的实际参数，把白虎立绘和旋风一起渲染出来验证，用完可删。

const Pxfx = preload("res://scripts/pfx.gd")

const TILE := 48.0
const FOOT := Vector2(0, 18)
const SHOTS := [0.30, 0.80, 1.20, 1.70]
const OUT := "res://tests/_vfx_flee_%d.png"

var _t := 0.0
var _idx := 0
var _fx: Node = null
var _c := Vector2(800, 470)


func _initialize() -> void:
	var bg := Node2D.new()
	root.add_child(bg)
	bg.draw.connect(_draw_bg.bind(bg))

	var tex: Texture2D = load("res://assets/mini/white_tiger.png")
	if tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(0, 0, 48, 32)
		var spr := Sprite2D.new()
		spr.texture = atlas
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(5.4, 5.4)
		spr.position = _c + FOOT + Vector2(-48.0 * 0.5 * 5.4, -(32.0 - 1.0) * 5.4)
		root.add_child(spr)

	_fx = Pxfx.spawn(root, "ice/blizzard-vortex", _c + FOOT, {"scale": 1.3, "z": 58})
	print("spawned=%s" % (_fx != null))
	if _fx != null:
		create_timer(0.9).timeout.connect(func() -> void:
			if is_instance_valid(_fx):
				_fx.call("stop"))


func _draw_bg(node: Node2D) -> void:
	node.draw_rect(Rect2(Vector2.ZERO, Vector2(1600, 900)), Color(0.10, 0.12, 0.16))
	for gx in 3:
		for gy in 3:
			var p := _c + Vector2(float(gx - 1) * TILE, float(gy - 1) * TILE)
			node.draw_rect(Rect2(p - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
				Color(0.22, 0.30, 0.24), true)
			node.draw_rect(Rect2(p - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
				Color(0.45, 0.60, 0.48), false, 1.0)
	node.draw_string(ThemeDB.fallback_font, Vector2(60, 60),
		"flee vfx: white_tiger + ice/blizzard-vortex (scale 1.3, stop at 0.9s)",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.9, 0.9))


func _process(delta: float) -> bool:
	_t += delta
	if _idx < SHOTS.size() and _t >= float(SHOTS[_idx]):
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png(OUT % (_idx + 1))
			print("shot %d saved, fx_valid=%s" % [_idx + 1, is_instance_valid(_fx)])
		_idx += 1
	return _t > 2.4
