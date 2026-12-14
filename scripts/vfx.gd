class_name Vfx
extends Node2D
## 特效播放器：读 grid 排布的 sprite-sheet，按帧矩形播放一次就自毁。
## 素材：D:\gameMaker\特效\超级奇幻特效包（Super Pixel Effects Gigapack）的 spritesheet，只拷了用到的几张。

static var _cache: Dictionary = {}

var _tex: Texture2D
var _fw := 64
var _fh := 64
var _cols := 1
var _frames := 1
var _ms := 80.0
var _pivot := Vector2(32, 32)
var _scale := 1.0
var _facing := 1.0
var _t := 0.0
var _frame := 0


## 在 parent 坐标系里 pos 处播一次特效（pivot 对齐到 pos）。
static func spawn(parent: Node, sheet: String, fw: int, fh: int, frames: int,
		ms: float, pivot: Vector2, pos: Vector2, px := 1.0, facing := 1.0) -> void:
	if parent == null or not ResourceLoader.exists(sheet):
		return
	var tex: Texture2D = _cache.get(sheet, null)
	if tex == null:
		tex = load(sheet)
		_cache[sheet] = tex
	var v := Vfx.new()
	v._tex = tex
	v._fw = fw
	v._fh = fh
	v._cols = maxi(1, int(tex.get_width() / fw))
	v._frames = maxi(1, frames)
	v._ms = maxf(10.0, ms)
	v._pivot = pivot
	v._scale = px
	v._facing = facing
	v.position = pos
	parent.add_child(v)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 58
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 1000.0 / _ms)
	if f >= _frames:
		queue_free()
		return
	if f != _frame:
		_frame = f
		queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	var i := clampi(_frame, 0, _frames - 1)
	var cx := float((i % _cols) * _fw)
	var cy := float((i / _cols) * _fh)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing * _scale, _scale))
	draw_texture_rect_region(_tex, Rect2(-_pivot.x, -_pivot.y, float(_fw), float(_fh)),
		Rect2(cx, cy, float(_fw), float(_fh)))
