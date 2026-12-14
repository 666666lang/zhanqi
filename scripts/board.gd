class_name Board
extends Node2D
## 31×25 棋盘：负责画格子、高亮、处理悬停与点击（位于 SubViewport + Camera2D 中）。
## 地面 / 外框 / 树 / 石头是静态层（TileLayer），只在换关时画一次；
## 每帧重画的只有可移动格、攻击范围和悬停这些高亮。

signal cell_clicked(cell: Vector2i)

const COLS := 31
const ROWS := 25
const TILE := 48.0
const INSET := 1.2

var hover := Vector2i(-1, -1)
var reachable: Array[Vector2i] = []
var targets: Array[Vector2i] = []
var attack_cells: Array[Vector2i] = []
var danger_cells: Array[Vector2i] = []   # 敌方范围伤害技能盖住的格子（红）
var buff_cells: Array[Vector2i] = []     # 敌方范围增益技能盖住的格子（金）
var interactive := false
var obstacles: Array[Vector2i] = []
var rocks: Array[Vector2i] = []

var _t := 0.0
var _tiles: TileLayer


func _ready() -> void:
	_tiles = TileLayer.new()
	_tiles.show_behind_parent = true
	add_child(_tiles)
	_tiles.set_data(obstacles, rocks)


## 换关时调用：把树 / 石头交给静态层，只重画一次。
func set_obstacles(ob: Array[Vector2i], rk: Array[Vector2i]) -> void:
	obstacles = ob
	rocks = rk
	if _tiles != null:
		_tiles.set_data(ob, rk)


func _process(delta: float) -> void:
	_t += delta
	if interactive and (not reachable.is_empty() or not targets.is_empty()):
		queue_redraw()
	elif not danger_cells.is_empty() or not buff_cells.is_empty():
		queue_redraw()


func span() -> Vector2:
	return Vector2(COLS, ROWS) * TILE


func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE


func pos_to_cell(p: Vector2) -> Vector2i:
	var c := Vector2i(floori(p.x / TILE), floori(p.y / TILE))
	if c.x < 0 or c.y < 0 or c.x >= COLS or c.y >= ROWS:
		return Vector2i(-1, -1)
	return c


func clear_highlights() -> void:
	reachable.clear()
	targets.clear()
	attack_cells.clear()
	hover = Vector2i(-1, -1)
	queue_redraw()


## 敌方技能的范围标注：harmful = true 画红色（伤害），false 画金色（增益）。
## 不走 clear_highlights()，由演出层在施法者回合结束时单独清掉。
func show_skill_area(cells: Array[Vector2i], harmful: bool) -> void:
	danger_cells = cells if harmful else []
	buff_cells = [] if harmful else cells
	queue_redraw()


func clear_skill_area() -> void:
	if danger_cells.is_empty() and buff_cells.is_empty():
		return
	danger_cells = []
	buff_cells = []
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not interactive:
		return
	# 棋盘在 SubViewport + Camera2D 里，用 make_input_local 把屏幕坐标换算到棋盘坐标。
	var local := make_input_local(event)
	if local is InputEventMouseMotion:
		var c := pos_to_cell(local.position)
		if c != hover:
			hover = c
			queue_redraw()
	elif local is InputEventMouseButton and local.pressed \
			and local.button_index == MOUSE_BUTTON_LEFT:
		var c := pos_to_cell(local.position)
		if c.x >= 0:
			cell_clicked.emit(c)


func _tile_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * TILE + Vector2(INSET, INSET),
		Vector2(TILE - INSET * 2.0, TILE - INSET * 2.0))


## 静态层：外框 + 25×25 地砖 + 树 / 石头。
class TileLayer:
	extends Node2D
	var obstacles: Array[Vector2i] = []
	var rocks: Array[Vector2i] = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func set_data(ob: Array[Vector2i], rk: Array[Vector2i]) -> void:
		obstacles = ob
		rocks = rk
		queue_redraw()

	func _tile_rect(cell: Vector2i) -> Rect2:
		return Rect2(Vector2(cell) * Board.TILE + Vector2(Board.INSET, Board.INSET),
			Vector2(Board.TILE - Board.INSET * 2.0, Board.TILE - Board.INSET * 2.0))

	func _center(cell: Vector2i) -> Vector2:
		return (Vector2(cell) + Vector2(0.5, 0.5)) * Board.TILE

	func _draw() -> void:
		var sp := Vector2(Board.COLS, Board.ROWS) * Board.TILE
		# 外框 + 内板（林地色）
		Art.round_rect(self, Rect2(Vector2(-16, -16), sp + Vector2(32, 32)), 20,
			Color(0.02, 0.05, 0.035, 0.78), Color(0.20, 0.32, 0.24, 0.9), 2.0)
		Art.round_rect(self, Rect2(Vector2(-6, -6), sp + Vector2(12, 12)), 14,
			Color("101a14"))

		# 地砖
		for y in Board.ROWS:
			for x in Board.COLS:
				var r := _tile_rect(Vector2i(x, y))
				var base := Art.TILE_A if (x + y) % 2 == 0 else Art.TILE_B
				Art.round_rect(self, r, 6.0, base, Color(1, 1, 1, 0.035), 1.0)

		# 障碍：树 / 石头
		for c in obstacles:
			var pos := _center(c)
			if rocks.has(c):
				Board.draw_rock(self, pos)
			else:
				Board.draw_tree(self, pos)


## 障碍素材：assets/props/<tree|rock>.png（没有素材就回退到矢量画法）。
const PROP_DIR := "res://assets/props/"
static var _prop_cache: Dictionary = {}


static func prop(kind: String) -> Texture2D:
	if _prop_cache.has(kind):
		return _prop_cache[kind]
	var path := PROP_DIR + kind + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_prop_cache[kind] = tex
	return tex


## 一棵松树：优先像素图，否则画「影子 + 树干 + 三层树冠」。
static func draw_tree(ci: CanvasItem, pos: Vector2) -> void:
	var tex := prop("tree")
	if tex != null:
		Art.ellipse(ci, pos + Vector2(0, 22), 16.0, 5.0, Color(0, 0, 0, 0.28))
		ci.draw_texture_rect(tex, Rect2(pos.x - 32.0, pos.y - 42.0, 64.0, 64.0), false)
		return
	Art.ellipse(ci, pos + Vector2(0, 17), 17.0, 6.0, Color(0, 0, 0, 0.32))
	Art.round_rect(ci, Rect2(pos.x - 3.0, pos.y + 2.0, 6.0, 15.0), 2.0,
		Color("3d2c1d"), Color(0.05, 0.09, 0.06, 0.9), 1.4)
	var cols := [Color("1e3d2b"), Color("254a33"), Color("2b5539")]
	for i in 3:
		var t := float(i) / 3.0
		var ty := lerpf(pos.y + 6.0, pos.y - 30.0, t)
		var tw := lerpf(34.0, 14.0, t)
		var th := 20.0
		Art.poly(ci, PackedVector2Array([
			Vector2(pos.x, ty - th), Vector2(pos.x + tw * 0.5, ty), Vector2(pos.x - tw * 0.5, ty),
		]), cols[i])


## 一块石头：优先像素图，否则画「影子 + 石身 + 高光 + 裂纹」。
static func draw_rock(ci: CanvasItem, pos: Vector2) -> void:
	var tex := prop("rock")
	if tex != null:
		Art.ellipse(ci, pos + Vector2(0, 19), 18.0, 5.5, Color(0, 0, 0, 0.28))
		ci.draw_texture_rect(tex, Rect2(pos.x - 32.0, pos.y - 38.0, 64.0, 64.0), false)
		return
	Art.ellipse(ci, pos + Vector2(0, 16), 18.0, 6.0, Color(0, 0, 0, 0.32))
	Art.blob(ci, PackedVector2Array([
		pos + Vector2(-17, 12), pos + Vector2(-19, -2), pos + Vector2(-8, -13),
		pos + Vector2(6, -15), pos + Vector2(18, -4), pos + Vector2(17, 11),
	]), Color("5b6470"), Color(0.05, 0.08, 0.06, 0.9), 2.2)
	Art.poly(ci, PackedVector2Array([
		pos + Vector2(-10, -7), pos + Vector2(-2, -12), pos + Vector2(4, -5),
		pos + Vector2(-4, -1),
	]), Color("7b8694"))
	Art.limb(ci, pos + Vector2(3, -13), pos + Vector2(10, -1), 1.4,
		Color(0.28, 0.34, 0.40), 0.0)
	Art.limb(ci, pos + Vector2(-16, 2), pos + Vector2(-6, 6), 1.2,
		Color(0.28, 0.34, 0.40), 0.0)
	Art.circle(ci, pos + Vector2(-6, -4), 1.6, Color(1, 1, 1, 0.12), 0.0)


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 3.2)

	# 敌方技能范围：增益金、伤害红（施法者回合结束时清掉）
	for c in buff_cells:
		var r := _tile_rect(c).grow(-1)
		Art.round_rect(self, r, 6.0, Color(0.95, 0.78, 0.30, 0.10 + 0.05 * pulse),
			Color(1.0, 0.85, 0.40, 0.45 + 0.2 * pulse), 1.4)
	for c in danger_cells:
		var r := _tile_rect(c).grow(-1)
		Art.round_rect(self, r, 6.0, Color(0.95, 0.22, 0.18, 0.13 + 0.07 * pulse),
			Color(1.0, 0.36, 0.30, 0.55 + 0.25 * pulse), 1.6)

	# 可移动格（金黄色）
	for c in reachable:
		var r := _tile_rect(c).grow(-1)
		Art.round_rect(self, r, 6.0, Color(0.91, 0.73, 0.30, 0.16 + 0.08 * pulse),
			Color(1.0, 0.86, 0.45, 0.55 + 0.25 * pulse), 1.6)

	# 攻击范围（移动结束后显示，浅红；实际能打到的敌人再加粗）
	for c in attack_cells:
		var r := _tile_rect(c).grow(-1)
		Art.round_rect(self, r, 6.0, Color(1.0, 0.30, 0.22, 0.075),
			Color(1.0, 0.42, 0.32, 0.30), 1.4)

	# 可攻击的敌人
	for c in targets:
		var r := _tile_rect(c).grow(-1)
		Art.round_rect(self, r, 6.0, Color(1.0, 0.30, 0.22, 0.17 + 0.08 * pulse),
			Color(1.0, 0.44, 0.34, 0.62 + 0.2 * pulse), 1.6)

	# 悬停
	if interactive and hover.x >= 0:
		var r := _tile_rect(hover)
		Art.round_rect(self, r, 6.0, Color(Art.CREAM, 0.045), Color(Art.CREAM, 0.55), 1.6)
