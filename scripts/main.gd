extends Control
## 《战旗》回合制战棋 Demo 主控：
## 负责搭场景、接输入、编排演出，规则本身在 battle.gd。
## 战场放在 SubViewport 里，由 CameraRig 跟随行动单位并支持滚轮缩放；HUD 独立于摄像机。

const Fade := preload("res://scripts/fade.gd")   # 场景切换的淡出 / 淡入
const BOARD_VIEW := Rect2(18, 100, 1564, 782)   # 顶部两栏（46 + 54）下面放棋盘
const TOP_BAR_H := 46.0
const TREASURE_BAR_H := 54.0
const TOP_BAR_ALPHA := 0.50
const TREASURE_ICON := 40.0
const FOOT_OFFSET := Vector2(0, 18)

## 战斗音效：全部来自 D:\gameMaker\音效\战斗音效包（96 kHz / 24-bit，统一 2.5 秒，实际有声 0.5～0.8 秒）。
## key → assets/sfx/ 里的文件；每个文件在原包里的名字见 README「战斗音效」一节。
const SFX := {
	"hit": "res://assets/sfx/hit.wav",
	"spell_hit": "res://assets/sfx/spell_hit.wav",
	"crit": "res://assets/sfx/crit.wav",
	"dodge": "res://assets/sfx/dodge.wav",
	"swish": "res://assets/sfx/swish.wav",
	"buff": "res://assets/sfx/buff.wav",
	"debuff": "res://assets/sfx/debuff.wav",
	"heal": "res://assets/sfx/heal.wav",
	"slam": "res://assets/sfx/slam.wav",
	"boom": "res://assets/sfx/boom.wav",
	"levelup": "res://assets/sfx/levelup.wav",
	"coin": "res://assets/sfx/coin.wav",
}
const SFX_DB := -6.0    # 包里的素材都是满刻度，压一点免得叠起来太吵
const SFX_GAP := 0.08   # 同一个音效 0.08 秒内不重复播（多个单位同时触发时）
## 用掉一件物品后，这名角色的回合是否结束（false = 还能继续行动）。
const ITEM_USE_ENDS_TURN := true
var _crit_popup_shown := false   # 这一击是否已经弹过暴击数字

var battle: Battle
var board: Board
var overlay: Overlay
var loot: LootPanel
var viewport: SubViewport
var world: Node2D
var camera: CameraRig
var views: Dictionary = {}

var player_turn := false
var busy := false

var _battle_over := false
var _battle_won := false
var _leaving := false
var _loot_shown := false   # 胜利后弹了战利品清单（金币由玩家点第一行才入账）

# ---- 全屏战场自绘 UI ----
var _logs: Array = []                 # 最近几条战报 {text, color}
var _menu_unit: Battle.UnitData = null  # 行动菜单挂在哪个单位上
var _ui: Control = null                # 画在棋盘之上的自绘 UI 层
var _menu: ActionMenu = null           # 单位旁的行动菜单
var _item_popup: ItemPopup = null       # 【物品】弹窗（竖排、可滚轮滚动）
var _item_target := ""                  # 正在选目标的物品 id（"" = 不在选目标）
var _bars_alpha := 1.0                 # 红蓝条的整体透明度（镜头一动就收起来）
var _any_moving := false               # 是否有单位正在走位
var _menu_rects: Array = []           # [{rect, action}]

var _gold_tex: Texture2D = null
var _treasure_tex: Dictionary = {}
var _sfx_players: Dictionary = {}   # key → AudioStreamPlayer（第一次播时才建）
var _sfx_last: Dictionary = {}      # key → 上次播的时间（秒）

var _bg: ImageTexture
var _glow: ImageTexture
var _vignette: ImageTexture


## 行动菜单：一块共用的石碑底板 + 上面每项一块独立石碑按钮。
## 底板与按钮都是四角切角（上下左右对称），灰色石料、刻字（暗字 + 右下浅高光）。
class ActionMenu extends Node2D:
	const BW := 108.0                  # 单个石碑按钮的宽
	const BH := 34.0                   # 单个石碑按钮的高
	const GAP := 7.0                   # 按钮之间的空隙
	const PAD := 9.0                   # 底板四周留出的边
	const CHAMFER := 6.0               # 按钮切角
	const FRAME_CHAMFER := 11.0        # 底板切角
	const EDGE := 2.4

	var unit: Battle.UnitData
	var items: Array = []
	var _rects: Array = []
	var _details: Array = []           # 每个按钮的裂纹 / 石粒 / 青苔
	var _frame_details: Dictionary = {}
	var _t := 0.0

	func setup(p_unit: Battle.UnitData, can_attack: bool, has_skill: bool,
			has_item := false) -> void:
		unit = p_unit
		items = [["攻击", "attack", can_attack], ["技能", "skill", has_skill],
			["物品", "item", has_item], ["休息", "rest", true]]
		_make_details()

	## 整个菜单盒子的尺寸（放在单位旁边时要拿它夹边界）。
	func box_size() -> Vector2:
		var n := items.size()
		return Vector2(BW + PAD * 2.0,
			n * BH + maxi(0, n - 1) * GAP + PAD * 2.0)

	func _make_details() -> void:
		_details.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7319
		for i in items.size():
			# 裂纹放在左右两侧的空白区，不压到文字
			var crack: Array = []
			var left_side := i % 2 == 0
			var cx := rng.randf_range(8.0, 20.0) if left_side \
				else rng.randf_range(BW - 22.0, BW - 10.0)
			var cy := rng.randf_range(8.0, 13.0)
			crack.append(Vector2(cx, cy))
			for j in 2:
				cx += rng.randf_range(-4.0, 4.0)
				cy += rng.randf_range(5.0, 8.0)
				crack.append(Vector2(clampf(cx, 6.0, 28.0) if left_side
					else clampf(cx, BW - 28.0, BW - 6.0), minf(cy, BH - 7.0)))
			var grains: Array = []
			for g in 8:
				grains.append({
					"p": Vector2(rng.randf_range(CHAMFER + 3.0, BW - CHAMFER - 3.0),
						rng.randf_range(CHAMFER + 2.0, BH - CHAMFER - 2.0)),
					"r": rng.randf_range(0.6, 1.3),
					"light": rng.randf() < 0.45,
					"a": rng.randf_range(0.10, 0.20),
				})
			var moss: Array = []
			for m in 2:
				moss.append({
					"p": Vector2(rng.randf_range(7.0, BW * 0.35) if m == 0
						else rng.randf_range(BW * 0.65, BW - 7.0),
						BH - rng.randf_range(3.0, 6.0)),
					"r": rng.randf_range(2.0, 3.6),
				})
			_details.append({"crack": crack, "grains": grains, "moss": moss})

		# 底板自己的石粒 / 裂纹 / 青苔
		var total := box_size()
		var f_grains: Array = []
		for i in 26:
			f_grains.append({
				"p": Vector2(rng.randf_range(FRAME_CHAMFER + 2.0, total.x - FRAME_CHAMFER - 2.0),
					rng.randf_range(FRAME_CHAMFER + 2.0, total.y - FRAME_CHAMFER - 2.0)),
				"r": rng.randf_range(0.7, 1.6),
				"light": rng.randf() < 0.45,
				"a": rng.randf_range(0.08, 0.18),
			})
		var f_cracks: Array = []
		for i in 2:
			var pts: Array = []
			var x := rng.randf_range(total.x * 0.1, total.x * 0.9)
			var y := 5.0 if i == 0 else total.y - 6.0
			pts.append(Vector2(x, y))
			for j in 3:
				x += rng.randf_range(-8.0, 8.0)
				y += rng.randf_range(-6.0, 6.0) if i == 0 else rng.randf_range(-6.0, 6.0)
				pts.append(Vector2(clampf(x, 5.0, total.x - 5.0),
					clampf(y, 4.0, total.y - 4.0)))
			f_cracks.append(pts)
		var f_moss: Array = []
		for i in 4:
			f_moss.append({
				"p": Vector2(rng.randf_range(8.0, total.x - 8.0),
					total.y - rng.randf_range(4.0, 9.0)),
				"r": rng.randf_range(2.0, 4.0),
			})
		_frame_details = {"grains": f_grains, "cracks": f_cracks, "moss": f_moss}

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()          # 悬停高亮要跟着鼠标走

	## 切角矩形（上下左右完全对称）。
	func _chamfer_points(r: Rect2, c: float) -> PackedVector2Array:
		var x0 := r.position.x
		var y0 := r.position.y
		var x1 := r.end.x
		var y1 := r.end.y
		return PackedVector2Array([
			Vector2(x0 + c, y0), Vector2(x1 - c, y0), Vector2(x1, y0 + c),
			Vector2(x1, y1 - c), Vector2(x1 - c, y1), Vector2(x0 + c, y1),
			Vector2(x0, y1 - c), Vector2(x0, y0 + c),
		])

	func _draw_frame(ci: CanvasItem, r: Rect2) -> void:
		var pts := _chamfer_points(r, FRAME_CHAMFER)

		# 落影
		var shadow := PackedVector2Array()
		for v in pts:
			shadow.append(v + Vector2(0.0, 4.0))
		ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.34))

		# 底板石料（比按钮深一档）
		ci.draw_colored_polygon(pts, Color("5a6069"))
		Art.gradient(ci, Rect2(r.position.x + FRAME_CHAMFER - 1.0,
			r.position.y + FRAME_CHAMFER - 1.0,
			r.size.x - FRAME_CHAMFER * 2.0 + 2.0, r.size.y - FRAME_CHAMFER * 2.0 + 2.0),
			Color(1, 1, 1, 0.16), Color(0, 0, 0, 0.30), 22)

		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, Color("14171b"), 3.0, true)
		ci.draw_polyline(PackedVector2Array([
			Vector2(r.position.x + 2.0, r.end.y - FRAME_CHAMFER - 1.2),
			Vector2(r.position.x + 2.0, r.position.y + FRAME_CHAMFER + 1.2),
			Vector2(r.position.x + FRAME_CHAMFER + 1.2, r.position.y + 2.0),
			Vector2(r.end.x - FRAME_CHAMFER - 1.2, r.position.y + 2.0),
		]), Color(1, 1, 1, 0.34), 1.7, true)
		ci.draw_polyline(PackedVector2Array([
			Vector2(r.end.x - 2.0, r.position.y + FRAME_CHAMFER + 1.2),
			Vector2(r.end.x - 2.0, r.end.y - FRAME_CHAMFER - 1.2),
			Vector2(r.end.x - FRAME_CHAMFER - 1.2, r.end.y - 2.0),
			Vector2(r.position.x + FRAME_CHAMFER + 1.2, r.end.y - 2.0),
		]), Color(0.05, 0.06, 0.08, 0.5), 1.8, true)

		if not _frame_details.is_empty():
			for g in _frame_details["grains"]:
				var gc := Color(1, 1, 1, float(g["a"])) if bool(g["light"]) \
					else Color(0.05, 0.06, 0.08, float(g["a"]))
				Art.circle(ci, g["p"], float(g["r"]), gc, 0.0)
			for crack in _frame_details["cracks"]:
				var cp := PackedVector2Array(crack)
				ci.draw_polyline(cp, Color(0.08, 0.09, 0.11, 0.40), 1.0, true)
				var shifted := PackedVector2Array()
				for v in cp:
					shifted.append(v + Vector2(1.0, 1.0))
				ci.draw_polyline(shifted, Color(1, 1, 1, 0.15), 0.8, true)
			for m in _frame_details["moss"]:
				Art.circle(ci, m["p"], float(m["r"]), Color(0.34, 0.48, 0.24, 0.22), 0.0)

	func _draw_button(ci: CanvasItem, r: Rect2, index: int, enabled: bool,
			hovered: bool) -> void:
		var c := CHAMFER
		var pts := _chamfer_points(r, c)

		# 按钮自身的落影（贴在底板上）
		var shadow := PackedVector2Array()
		for v in pts:
			shadow.append(v + Vector2(0.0, 2.0))
		ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.30))

		# 按钮石料：比底板亮一档，上亮下暗
		ci.draw_colored_polygon(pts, Color("8b9199") if enabled else Color("767c85"))
		Art.gradient(ci, Rect2(r.position.x + c - 1.0, r.position.y + c - 1.0,
			r.size.x - c * 2.0 + 2.0, r.size.y - c * 2.0 + 2.0),
			Color(1, 1, 1, 0.22 if enabled else 0.12), Color(0, 0, 0, 0.26), 16)

		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, Color("14171b"), EDGE, true)
		ci.draw_polyline(PackedVector2Array([
			Vector2(r.position.x + 1.5, r.end.y - c - 1.0),
			Vector2(r.position.x + 1.5, r.position.y + c + 1.0),
			Vector2(r.position.x + c + 1.0, r.position.y + 1.5),
			Vector2(r.end.x - c - 1.0, r.position.y + 1.5),
		]), Color(1, 1, 1, 0.42), 1.4, true)
		ci.draw_polyline(PackedVector2Array([
			Vector2(r.end.x - 1.5, r.position.y + c + 1.0),
			Vector2(r.end.x - 1.5, r.end.y - c - 1.0),
			Vector2(r.end.x - c - 1.0, r.end.y - 1.5),
			Vector2(r.position.x + c + 1.0, r.end.y - 1.5),
		]), Color(0.05, 0.06, 0.08, 0.45), 1.5, true)

		# 石粒 / 裂纹 / 青苔（相对按钮局部坐标 → 加到按钮位置）
		if index >= 0 and index < _details.size():
			var d: Dictionary = _details[index]
			for g in d["grains"]:
				var gc := Color(1, 1, 1, float(g["a"])) if bool(g["light"]) \
					else Color(0.05, 0.06, 0.08, float(g["a"]))
				Art.circle(ci, r.position + g["p"], float(g["r"]), gc, 0.0)
			var cp := PackedVector2Array()
			for v in d["crack"]:
				cp.append(r.position + v)
			ci.draw_polyline(cp, Color(0.08, 0.09, 0.11, 0.38), 1.0, true)
			var shifted := PackedVector2Array()
			for v in cp:
				shifted.append(v + Vector2(1.0, 1.0))
			ci.draw_polyline(shifted, Color(1, 1, 1, 0.15), 0.8, true)
			if enabled:
				for m in d["moss"]:
					Art.circle(ci, r.position + m["p"], float(m["r"]),
						Color(0.34, 0.48, 0.24, 0.22), 0.0)

		if hovered:
			ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.12))

		# ---- 刻字 ----
		var label := String(items[index][0])
		var tw := Art.measure(label, 15, true)
		var tx := r.position.x + (r.size.x - tw) * 0.5
		var ty := r.position.y + 6.0
		var main_col := Color("171a1e") if enabled else Color("5f6570")
		if hovered:
			main_col = Color("f4dc9c")
		var hi_a := 0.60 if enabled else 0.20
		if hovered:
			hi_a = 0.28
		Art.text(ci, Vector2(tx + 1.2, ty + 1.2), label, 15,
			Color(0.96, 0.98, 1.0, hi_a), true)
		Art.text(ci, Vector2(tx, ty), label, 15, main_col, true)

	func _draw() -> void:
		_rects.clear()
		var total := box_size()
		_draw_frame(self, Rect2(Vector2.ZERO, total))

		var mouse := get_local_mouse_position()
		for i in items.size():
			var r := Rect2(PAD, PAD + BH * i + GAP * i, BW, BH)
			_rects.append({"rect": r, "action": String(items[i][1])})
			var enabled := bool(items[i][2])
			var hovered := r.has_point(mouse) and enabled
			_draw_button(self, r, i, enabled, hovered)

	## 命中测试：p 是棋盘坐标系里的点
	func hit_test(p: Vector2) -> String:
		for item in _rects:
			if (item["rect"] as Rect2).has_point(p - position):
				return String(item["action"])
		return ""

	func contains(p: Vector2) -> bool:
		return Rect2(position, box_size()).has_point(p)


## 物品弹窗：竖排列出背包里的消耗品（图标 + 名称 + 说明 + 数量），
## 鼠标滚轮滚动，点一行选中。画在棋盘坐标系里。
class ItemPopup extends Node2D:
	const BW := 214.0
	const ROW_H := 44.0
	const VISIBLE := 4          # 一次最多露出几行
	const HEAD_H := 30.0
	var rows: Array = []        # [{id, name, desc, icon, count}]
	var scroll := 0.0
	var _rects: Array = []

	func setup(p_rows: Array) -> void:
		rows = p_rows
		scroll = 0.0

	func _process(_delta: float) -> void:
		queue_redraw()          # 悬停高亮要跟着鼠标走

	func _max_scroll() -> float:
		return maxf(0.0, float(rows.size()) * ROW_H - float(VISIBLE) * ROW_H)

	func box_size() -> Vector2:
		var shown := minf(float(rows.size()), float(VISIBLE))
		return Vector2(BW, HEAD_H + shown * ROW_H + 8.0)

	func _draw() -> void:
		_rects.clear()
		var box := Rect2(Vector2.ZERO, box_size())
		Art.round_rect(self, box, 12.0, Color(Art.INK, 0.95), Color(Art.GOLD, 0.6), 1.6)
		Art.text(self, Vector2(12, 8), "物品", 13, Art.GOLD, true)
		var mouse := get_local_mouse_position()
		for i in rows.size():
			var y := HEAD_H + float(i) * ROW_H - scroll
			if y < HEAD_H - 0.5 or y + ROW_H > HEAD_H + float(VISIBLE) * ROW_H + 0.5:
				continue          # 滚出可视区的行不画
			var r := Rect2(Vector2(6, y), Vector2(BW - 12.0, ROW_H - 4.0))
			_rects.append({"rect": r, "id": String(rows[i]["id"])})
			var hot := r.has_point(mouse)
			Art.round_rect(self, r, 8.0,
				Color(Art.PANEL_HI, 0.98) if hot else Color(Art.PANEL, 0.9),
				Color(Art.GOLD, 0.75 if hot else 0.25), 1.0)
			if not Art.treasure_glyph(self, r.position + Vector2(22, 20), 32.0,
					String(rows[i]["icon"])):
				Art.treasure_icon(self, r.position + Vector2(22, 20), Art.GOLD, "")
			Art.text(self, r.position + Vector2(46, 5), String(rows[i]["name"]), 14, Art.CREAM, true)
			Art.text(self, r.position + Vector2(46, 24), String(rows[i]["desc"]), 10, Art.MUTED)
			Art.text(self, Vector2(r.end.x - 46.0, r.position.y + 12),
				"×%d" % int(rows[i]["count"]), 14, Art.GOLD, true,
				HORIZONTAL_ALIGNMENT_RIGHT, 40.0)
		if _max_scroll() > 0.0:
			var track := Rect2(Vector2(BW - 9.0, HEAD_H + 2.0),
				Vector2(3.0, float(VISIBLE) * ROW_H - 4.0))
			Art.round_rect(self, track, 1.5, Color(Art.MUTED, 0.25))
			var knob_h := track.size.y * (float(VISIBLE) * ROW_H) / (float(rows.size()) * ROW_H)
			var ky := track.position.y + (track.size.y - knob_h) * (scroll / _max_scroll())
			Art.round_rect(self, Rect2(Vector2(track.position.x, ky), Vector2(3.0, knob_h)),
				1.5, Color(Art.GOLD, 0.85))

	## 命中测试：p 是棋盘坐标系里的点，返回选中的物品 id（没点中返回 ""）
	func hit_test(p: Vector2) -> String:
		var lp := p - position
		for item in _rects:
			if (item["rect"] as Rect2).has_point(lp):
				return String(item["id"])
		return ""

	func contains(p: Vector2) -> bool:
		return Rect2(position, box_size()).has_point(p)

	func scroll_by(dy: float) -> void:
		scroll = clampf(scroll + dy, 0.0, _max_scroll())
		queue_redraw()


## 盖在棋盘上面的自绘 UI（子类只是把 _draw 转给主控）。
class UiLayer extends Control:
	var host: Node

	func _draw() -> void:
		if host != null:
			host.draw_battle_ui(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 从地图切进来：从黑淡入
	Fade.fade_in(self)
	_make_textures()
	_make_world()
	if ResourceLoader.exists(RunState.GOLD_ICON):
		_gold_tex = load(RunState.GOLD_ICON)
	_refresh_treasure_texs()

	battle = Battle.new()
	add_child(battle)
	battle.setup(RunState.party_units(), RunState.current_node())
	battle.elite_hp_ratio = RunState.elite_start_hp_ratio()
	board.set_obstacles(battle.obstacles, battle.rocks)
	_make_views()

	camera = CameraRig.new()
	world.add_child(camera)
	var lead := battle.team_units(0)[0]
	camera.setup(board.span(), BOARD_VIEW.size,
		board.cell_center(lead.cell) + FOOT_OFFSET)

	overlay = Overlay.new()
	add_child(overlay)
	overlay.continue_pressed.connect(_on_continue_pressed)

	_ui = UiLayer.new()
	_ui.host = self
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.size = size
	add_child(_ui)

	# 战利品弹窗盖在所有东西上面
	loot = LootPanel.new()
	loot.gold_tex = _gold_tex
	add_child(loot)
	loot.row_claimed.connect(_on_loot_row_claimed)
	loot.continue_pressed.connect(_on_continue_pressed)
	# 冒险日志：精英战一开场就生效
	if bool(RunState.current_node().get("elite", false)) and RunState.has_treasure("portfolio"):
		_pulse_treasure("portfolio")

	battle.round_started.connect(_on_round_started)
	battle.turn_started.connect(_on_turn_started)
	battle.moved.connect(_on_moved)
	battle.pushed.connect(_on_pushed)
	battle.attacked.connect(_on_attacked)
	battle.crit_hit.connect(_on_crit_hit)
	battle.shield_gained.connect(_on_shield_gained)
	battle.skill_atk_gained.connect(_on_skill_atk_gained)
	battle.round_strike.connect(_on_round_strike)
	battle.burned.connect(_on_burned)
	battle.slowed.connect(_on_slowed)
	battle.warcry_cast.connect(_on_warcry_cast)
	battle.leap_cast.connect(_on_leap_cast)
	battle.dodged.connect(_on_dodged)
	battle.treasure_fx.connect(_on_treasure_fx)
	battle.died.connect(_on_died)
	battle.talent_gained.connect(_on_talent_gained)
	battle.splashed.connect(_on_splashed)
	battle.roar_cast.connect(_on_roar_cast)
	battle.roar_hit.connect(_on_roar_hit)
	battle.quake_cast.connect(_on_quake_cast)
	battle.fossil_cast.connect(_on_fossil_cast)
	battle.moss_cast.connect(_on_moss_cast)
	battle.flee_cast.connect(_on_flee_cast)
	battle.tiger_roar_cast.connect(_on_tiger_roar_cast)
	battle.claw_cast.connect(_on_claw_cast)
	battle.obstacles_changed.connect(_on_obstacles_changed)
	battle.slash_cast.connect(_on_slash_cast)
	battle.bled.connect(_on_bled)
	battle.heavy_cleave_cast.connect(_on_heavy_cleave_cast)
	battle.howl_cast.connect(_on_howl_cast)
	battle.berserk_cast.connect(_on_berserk_cast)
	battle.defend_cast.connect(_on_defend_cast)
	battle.axe_throw_cast.connect(_on_axe_throw_cast)
	battle.rend_cast.connect(_on_rend_cast)
	battle.charge_cast.connect(_on_charge_cast)
	battle.stun_cast.connect(_on_stun_cast)
	battle.stun_skipped.connect(_on_stun_skipped)
	battle.fortify_cast.connect(_on_fortify_cast)
	battle.whirlwind_cast.connect(_on_whirlwind_cast)
	battle.rapid_cast.connect(_on_rapid_cast)
	battle.aim_cast.connect(_on_aim_cast)
	battle.finished.connect(_on_finished)

	var node := RunState.current_node()
	var label := String(node["name"])
	if node.has("units"):
		var parts: Array = []
		for sp in node["units"]:
			var nm := String(sp["name"])
			var c := int(sp.get("count", 1))
			parts.append(nm + (" ×%d" % c if c > 1 else ""))
		label = " + ".join(parts)
	elif int(node.get("count", 1)) > 1:
		label += " ×%d" % int(node["count"])
	if int(RunState.chapter) > 1:
		_log("第 %d 关 · 第 %d 站 · %s" % [int(RunState.chapter), RunState.progress + 1, label],
			Art.GOLD)
	else:
		_log("第 %d 站 · %s" % [RunState.progress + 1, label], Art.GOLD)
	var names: Array = []
	for m in RunState.party_units():
		names.append("%s %d/%d" % [m["name"], m["hp"], m["max_hp"]])
	_log("队伍 " + "  ".join(names), Art.CREAM)
	_log("敌方 %s 速度 %d" % [label, node["spd"]], Art.MUTED)
	battle.begin()


func _process(delta: float) -> void:
	# 别的场景里生效的宝物机制（比如蛋糕、西瓜）：到这一屏补播特效
	for fx_id in RunState.take_fx():
		_pulse_treasure(String(fx_id))
	# 有单位还在走位 → 它自己的红蓝条先不画（等落地再出现）
	var moving := false
	if battle != null and board != null:
		for u in battle.units:
			if not views.has(u):
				continue
			var v: UnitView = views[u]
			if v == null or not is_instance_valid(v):
				continue
			if v.position.distance_to(_view_pos(u)) > 3.0:
				moving = true
				break
	if moving != _any_moving:
		_any_moving = moving
		_refresh_hud()

	# 镜头移动 / 缩放期间把红蓝条收起来，停稳后再露出来
	var target_a := 1.0 if (camera == null or camera.is_settled()) else 0.0
	if not is_equal_approx(_bars_alpha, target_a):
		_bars_alpha = move_toward(_bars_alpha, target_a, delta * 6.0)
		_refresh_hud()


func _make_world() -> void:
	var container := SubViewportContainer.new()
	container.position = BOARD_VIEW.position
	container.size = BOARD_VIEW.size
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(container)

	viewport = SubViewport.new()
	viewport.size = Vector2i(BOARD_VIEW.size)
	viewport.transparent_bg = true
	viewport.handle_input_locally = true
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	world = Node2D.new()
	viewport.add_child(world)

	board = Board.new()
	world.add_child(board)
	board.cell_clicked.connect(_on_cell_clicked)


func _make_textures() -> void:
	# 背景竖直渐变
	var grad := Image.create_empty(2, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		var t := float(y) / 255.0
		grad.set_pixel(0, y, Art.BG_TOP.lerp(Art.BG_BOTTOM, pow(t, 0.85)))
		grad.set_pixel(1, y, Art.BG_TOP.lerp(Art.BG_BOTTOM, pow(t, 0.85)))
	_bg = ImageTexture.create_from_image(grad)

	# 棋盘背后的紫色辉光
	var g := 192
	var glow := Image.create_empty(g, g, false, Image.FORMAT_RGBA8)
	for y in g:
		for x in g:
			var d := Vector2(x - g * 0.5, y - g * 0.5).length() / (g * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			glow.set_pixel(x, y, Color(0.10, 0.28, 0.18, a * a * 0.75))
	_glow = ImageTexture.create_from_image(glow)

	# 暗角
	var v := 192
	var vig := Image.create_empty(v, v, false, Image.FORMAT_RGBA8)
	for y in v:
		for x in v:
			var d := Vector2(x - v * 0.5, y - v * 0.5).length() / (v * 0.5)
			vig.set_pixel(x, y, Color(0.01, 0.03, 0.02, smoothstep(0.55, 1.15, d) * 0.8))
	_vignette = ImageTexture.create_from_image(vig)


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	draw_texture_rect(_bg, full, false)
	var c := BOARD_VIEW.get_center()
	draw_texture_rect(_glow, Rect2(c - Vector2(380, 380), Vector2(760, 760)), false,
		Color(1, 1, 1, 0.75))
	draw_texture_rect(_vignette, full, false)
	if _ui != null:
		_ui.queue_redraw()


## 世界坐标 → 屏幕坐标（棋盘 SubViewport 是 1:1 铺在 BOARD_VIEW 上）。
func _world_to_screen(pos: Vector2) -> Vector2:
	if camera == null:
		return pos
	var zoom := camera.zoom.x if camera.zoom.x > 0.0 else 1.0
	var center := camera.get_screen_center_position()
	return BOARD_VIEW.position + (pos - center) * zoom + BOARD_VIEW.size * 0.5


## 缓存宝物图标贴图（无边框直接画）。
func _refresh_treasure_texs() -> void:
	for id in RunState.treasures:
		var key := String(id)
		if _treasure_tex.has(key):
			continue
		var path := String(RunState.TREASURES.get(key, {}).get("icon", ""))
		if path != "" and ResourceLoader.exists(path):
			_treasure_tex[key] = load(path)


## 宝物栏里第 i 件宝物的格子（和 _draw_top_bars 的排法是同一套）。
func _treasure_slot_rect(i: int) -> Rect2:
	var y := TOP_BAR_H + (TREASURE_BAR_H - TREASURE_ICON) * 0.5
	return Rect2(22.0 + float(i) * (TREASURE_ICON + 10.0), y, TREASURE_ICON, TREASURE_ICON)


## 顶部两栏：左金币 + 回合信息；下面半透明宝物栏（大图标、无边框）。
func _draw_top_bars(ci: CanvasItem) -> void:
	# 第一栏：柔和的蓝底
	ci.draw_rect(Rect2(0, 0, size.x, TOP_BAR_H), Color("37566e"), true)
	ci.draw_line(Vector2(0, TOP_BAR_H - 1.0), Vector2(size.x, TOP_BAR_H - 1.0),
		Color("5b7f99"), 1.5)

	var gy := (TOP_BAR_H - 30.0) * 0.5
	if _gold_tex != null:
		ci.draw_texture_rect(_gold_tex, Rect2(22, gy, 30, 30), false)
	Art.text(ci, Vector2(60, gy + 3.0), "%d" % RunState.gold, 20, Art.GOLD, true)

	var head := "第 %d 回合" % maxi(1, battle.round_no)
	if battle.current != null:
		var cu := battle.current
		# 顺序：血 → 气 → 攻
		var who := "%s　血 %d/%d" % [cu.display, cu.hp, cu.max_hp]
		if cu.team == 0 and cu.mana_max > 0:
			who += "　气 %d/%d" % [cu.mana, cu.mana_max]
		who += "　攻 %d" % cu.atk_now()
		head += "　·　" + who
	Art.text(ci, Vector2(160, gy + 6.0), head, 15, Color(Art.CREAM, 0.92), true)

	var y0 := TOP_BAR_H
	# 纯遮罩：没有底色，只是 50% 的压暗层
	ci.draw_rect(Rect2(0, y0, size.x, TREASURE_BAR_H),
		Color(0, 0, 0, TOP_BAR_ALPHA), true)


	_refresh_treasure_texs()
	var slot := 0
	for id in RunState.treasures:
		var key := String(id)
		if _treasure_tex.has(key):
			ci.draw_texture_rect(_treasure_tex[key], _treasure_slot_rect(slot), false)
		slot += 1


func draw_battle_ui(ci: CanvasItem) -> void:
	_draw_top_bars(ci)

	# 每个角色头顶：红条=血，蓝条=气
	for u in battle.units:
		if not u.alive:
			continue
		if _bars_alpha <= 0.02:
			continue
		if not views.has(u):
			continue
		var vw: UnitView = views[u]
		if vw == null or not is_instance_valid(vw):
			continue
		# 还在走位（离目标格还有距离）→ 先不画条，等落地
		if vw.position.distance_to(board.cell_center(u.cell) + FOOT_OFFSET) > 3.0:
			continue
		var sp := _world_to_screen(vw.position)
		var w := 42.0
		var hp_rect := Rect2(sp + Vector2(-w * 0.5, -52), Vector2(w, 6))
		_draw_bar(ci, hp_rect, u.hp_ratio(),
			Color(Color("e05a5a") if u.team == 0 else Color("d04040"), _bars_alpha))
		if u.mana_max > 0:
			var mp_rect := Rect2(sp + Vector2(-w * 0.5, -44), Vector2(w, 4))
			_draw_bar(ci, mp_rect, float(u.mana) / float(u.mana_max),
				Color("6fa8ff", _bars_alpha))

	# 左下：最近战报
	var y := size.y - 96.0 - 18.0 * float(maxi(0, mini(_logs.size(), 4) - 1))
	for i in mini(_logs.size(), 4):
		var e: Dictionary = _logs[_logs.size() - mini(_logs.size(), 4) + i]
		Art.text(ci, Vector2(52, y), String(e["text"]), 11, e["color"])
		y += 18.0



func _draw_bar(ci: CanvasItem, rect: Rect2, ratio: float, col: Color) -> void:
	Art.round_rect(ci, rect, rect.size.y * 0.5, Color(0.04, 0.03, 0.07, 0.9),
		Color(0, 0, 0, 0.6), 1.0)
	var inner := rect.size.y - 2.0
	var w := maxf(0.0, (rect.size.x - 2.0) * clampf(ratio, 0.0, 1.0))
	if w > 1.0:
		Art.round_rect(ci, Rect2(rect.position + Vector2(1, 1), Vector2(w, inner)),
			inner * 0.5, col)


func _log(text: String, color: Color = Art.CREAM) -> void:
	_logs.append({"text": text, "color": color})
	while _logs.size() > 12:
		_logs.pop_front()
	_refresh_hud()


func _refresh_hud() -> void:
	for u in views:
		var uv: UnitView = views[u]
		uv.set_mana(u.mana, u.mana_max)
	if _ui != null:
		_ui.queue_redraw()
	else:
		queue_redraw()


func _show_menu(unit: Battle.UnitData) -> void:
	if unit == null or not unit.alive:
		return
	_hide_menu()
	_menu_unit = unit
	_menu = ActionMenu.new()
	_menu.setup(unit, battle.best_target(unit, true) != null, unit.skill != "",
		not _item_rows().is_empty())
	# 菜单放在单位右下方，别贴着身上（免得点单位时误触「休息」）
	var menu_size := _menu.box_size()
	var mp := board.cell_center(unit.cell) + Vector2(40, 6)
	mp.x = clampf(mp.x, 8.0, board.span().x - menu_size.x - 8.0)
	mp.y = clampf(mp.y, 8.0, board.span().y - menu_size.y - 8.0)
	_menu.position = mp
	board.add_child(_menu)
	_refresh_hud()


func _hide_menu() -> void:
	_close_item_popup()
	_clear_item_target()
	_menu_unit = null
	_menu_rects.clear()
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null
	_refresh_hud()


func _menu_action(action: String) -> void:
	var unit := _menu_unit
	if unit == null or not player_turn or busy or battle.is_over:
		return
	if battle.current != unit:
		return
	match action:
		"attack":
			var t := battle.best_target(unit, true)
			if t == null:
				_log("射程内没有敌人", Art.MUTED)
				return
			_hide_menu()
			_do_player_attack(unit, t)
		"skill":
			if unit.skill == "":
				_log("这个角色还没有主动技能", Art.MUTED)
				return
			_hide_menu()
			_on_skill_pressed()
		"item":
			if _item_rows().is_empty():
				_log("背包里没有物品", Art.MUTED)
				return
			_open_item_popup()
		"rest":
			_hide_menu()
			_do_rest(unit)


## 休息：回复 20% 的气（没有气就只是结束回合）。
func _do_rest(unit: Battle.UnitData) -> void:
	if unit.mana_max > 0:
		var add := maxi(1, roundi(float(unit.mana_max) * 0.20))
		var before := unit.mana
		unit.mana = mini(unit.mana_max, unit.mana + add)
		var gain := unit.mana - before
		if views.has(unit):
			_spawn_popup(views[unit].position + Vector2(0, -70), "气 +%d" % gain,
				Color("8ad8ff"))
		_log("%s 休息：气 %d → %d" % [unit.display, before, unit.mana], Color("8ad8ff"))
	else:
		_log("%s 按兵不动" % unit.display, Art.MUTED)
	_end_player_turn()


## 背包里还有的消耗品：[{id, name, desc, icon, count}]
func _item_rows() -> Array:
	var rows: Array = []
	for id in RunState.ITEMS:
		var n: int = RunState.item_count(String(id))
		if n <= 0:
			continue
		var info: Dictionary = RunState.ITEMS[id]
		rows.append({"id": String(id), "name": String(info.get("name", id)),
			"desc": String(info.get("desc", "")), "icon": String(info.get("icon", "")),
			"count": n})
	return rows


## 打开物品弹窗：贴在行动菜单右边（右边放不下就翻到左边）。
func _open_item_popup() -> void:
	_close_item_popup()
	_item_popup = ItemPopup.new()
	_item_popup.setup(_item_rows())
	var size := _item_popup.box_size()
	var mp := _menu.position + Vector2(_menu.box_size().x + 8.0, 4.0)
	if mp.x + size.x > board.span().x - 8.0:
		mp.x = _menu.position.x - size.x - 8.0
	mp.x = clampf(mp.x, 8.0, board.span().x - size.x - 8.0)
	mp.y = clampf(mp.y, 8.0, board.span().y - size.y - 8.0)
	_item_popup.position = mp
	board.add_child(_item_popup)


func _close_item_popup() -> void:
	if _item_popup != null and is_instance_valid(_item_popup):
		_item_popup.queue_free()
	_item_popup = null


## 弹窗里选中一件物品：关掉弹窗和菜单，进入「点一个我方角色」的目标选择。
func _on_item_picked(id: String) -> void:
	_close_item_popup()
	_hide_menu()
	_item_target = id
	var cells: Array[Vector2i] = []
	for u in battle.units:
		if u.team == 0 and u.alive:
			cells.append(u.cell)
	board.show_skill_area(cells, false)   # 金色 = 增益，和敌方增益技能同一套标注
	_log("选一个要用的角色（点别的格子、右键或 ESC 取消）", Art.MUTED)
	_refresh_hud()


func _clear_item_target() -> void:
	if _item_target == "":
		return
	_item_target = ""
	board.clear_skill_area()


func _cancel_item_target() -> void:
	_clear_item_target()
	if battle.current != null and battle.current.team == 0 and not battle.is_over:
		_show_menu(battle.current)


## 对 target 用掉一件物品（效果看 ITEMS 里的 effect / ratio；满血满气也照喝，不拦截）。
func _use_item_on(target: Battle.UnitData) -> void:
	var id := _item_target
	_clear_item_target()
	var info: Dictionary = RunState.ITEMS.get(id, {})
	var nm := String(info.get("name", "这件物品"))
	if not RunState.consume_item(id):
		_log("背包里已经没有%s了" % nm, Art.MUTED)
		_show_menu(battle.current)
		return
	var ratio := float(info.get("ratio", 0.0))
	if String(info.get("effect", "")) == "heal_mana":
		var gain := maxi(1, roundi(float(target.mana_max) * ratio))
		var m0 := target.mana
		target.mana = mini(target.mana_max, target.mana + gain)
		if views.has(target):
			_vfx("healing", target.cell, 1.0, -10.0)
			_spawn_popup(views[target].position + Vector2(0, -70), "气 +%d" % (target.mana - m0),
				Color("8ad8ff"))
		_log("%s 喝下%s：气 %d → %d" % [target.display, nm, m0, target.mana], Color("8ad8ff"))
	else:
		var heal := maxi(1, roundi(float(target.max_hp) * ratio))
		var before := target.hp
		target.hp = mini(target.max_hp, target.hp + heal)
		if views.has(target):
			views[target].set_hp(target.hp_ratio())
			_vfx("healing", target.cell, 1.0, -10.0)
			_spawn_popup(views[target].position + Vector2(0, -70), "生命 +%d" % (target.hp - before),
				Color("7ae08a"))
		_log("%s 喝下%s：生命 %d → %d" % [target.display, nm, before, target.hp], Color("7ae08a"))
	_refresh_hud()
	if ITEM_USE_ENDS_TURN:
		_end_player_turn()
	else:
		_show_menu(battle.current)


func _make_views() -> void:
	for u in battle.units:
		_add_view(u)


## 一个单位的落点（脚底）：大单位按整块占位的底边中点算。
func _foot_pos(cell: Vector2i, size := 1) -> Vector2:
	return board.cell_center(cell) + Vector2(size - 1, size - 1) * 0.5 * Board.TILE \
		+ FOOT_OFFSET


func _view_pos(u: Battle.UnitData) -> Vector2:
	return _foot_pos(u.cell, u.size)


## 占位中心（特效落点用）。
func _unit_center(u: Battle.UnitData) -> Vector2:
	return board.cell_center(u.cell) + Vector2(u.size - 1, u.size - 1) * 0.5 * Board.TILE


func _add_view(u: Battle.UnitData) -> UnitView:
	var v := UnitView.new()
	v.setup(String(u.kind), u.team, 1.0 if u.team == 0 else -1.0)
	v.promo = String(u.promo)
	v.set_hp(u.hp_ratio(), false)
	v.position = _view_pos(u)
	board.add_child(v)
	views[u] = v
	return v


func _sync_vulnerable() -> void:
	for u in battle.units:
		if views.has(u):
			views[u].vuln_turns = u.vulnerable
			views[u].bleed_turns = u.bleed_turns
			views[u].berserk_turns = u.berserk_turns


func _on_round_started(n: int) -> void:
	_log("—— 第 %d 回合 ——" % n, Art.MUTED)
	_sync_vulnerable()


## 剑士天赋「毅力」：每回合结束攻击 +10%，整场战斗累积。（特效同狼嚎的加攻：power）
func _on_talent_gained(unit: Battle.UnitData, atk: int) -> void:
	_log("%s 毅力：攻击力 +10%%（攻 %d）" % [unit.display, atk], Art.GOLD)
	_vfx("power", unit.cell, 1.0, -10.0, 1, 1.0, false)   # 每回合都触发，只播特效不出声


## 熊的「熊抱」：60% 伤害 + 自己 +3 攻。
## 熊的「咆哮」：下一次攻击 +30% 伤害、30% 几率眩晕。
func _on_roar_cast(unit: Battle.UnitData) -> void:
	if views.has(unit):
		views[unit].play_skill()
	_vfx("roar", unit.cell, 1.0, -10.0)
	_log("%s 咆哮：下一次攻击 +50%% 伤害，30%% 几率眩晕" % unit.display, Color("e06a3a"))
	_shake_board(5.0)
	_refresh_hud()


## 敌方范围技能的格子标注：伤害红、增益金；施法者回合结束（下一个单位开始行动）时清掉。
func _mark_skill_area(unit: Battle.UnitData, cells: Array[Vector2i], harmful: bool) -> void:
	if unit == null or unit.team == 0 or cells.is_empty():
		return
	board.show_skill_area(cells, harmful)


## 石头人「震撼」的演出：脚下地裂（pixelfx 的 nature/quake），周围八格每人受击飘字。
func _on_quake_cast(unit: Battle.UnitData, hits: Array) -> void:
	_mark_skill_area(unit, battle.ring_cells(unit), true)
	if views.has(unit):
		views[unit].play_skill()
	_vfx("quake", unit.cell, 1.0, 8.0, unit.size, 1.0 if unit.size <= 1 else 1.8)
	var total := 0
	for h in hits:
		var u: Battle.UnitData = h["unit"]
		total += int(h["damage"])
		if not views.has(u):
			continue
		var v: UnitView = views[u]
		v.set_hp(u.hp_ratio())
		v.play_hurt()
		_spawn_popup(v.position + Vector2(0, -60), "-%d" % int(h["damage"]), Art.CRIMSON)
	_shake_board(11.0)
	_log("%s 震撼：周围 %d 名敌人共受到 %d 伤害" % [unit.display, hits.size(), total],
		Color("f0a04a"))
	_refresh_hud()


## 森林石头人「化石」：最近的一块石头变成一只石头人（障碍要重画，召唤出来的单位要有视图）。
func _on_fossil_cast(unit: Battle.UnitData, spawned: Battle.UnitData, rock: Vector2i) -> void:
	if views.has(unit):
		views[unit].play_skill()
	var v := _add_view(spawned)
	v.modulate.a = 0.0
	create_tween().tween_property(v, "modulate:a", 1.0, 0.35)
	_vfx("earthspike", spawned.cell, 1.0, 8.0, spawned.size)
	_spawn_popup(v.position + Vector2(0, -72), "化石", Color("8fe07a"))
	_shake_board(8.0)
	_log("%s 化石：%s 的石头变成了一只%s" % [unit.display, battle.coord_name(rock),
		spawned.display], Color("8fe07a"))
	_refresh_hud()


## 森林石头人「苔藓」：周围一圈的石头人回血。
func _on_moss_cast(unit: Battle.UnitData, targets: Array, heals: Array) -> void:
	_mark_skill_area(unit, battle.ring_cells(unit), false)
	if views.has(unit):
		views[unit].play_skill()
	for i in targets.size():
		var u: Battle.UnitData = targets[i]
		if not views.has(u):
			continue
		var v: UnitView = views[u]
		v.set_hp(u.hp_ratio())
		_spawn_popup(v.position + Vector2(0, -66), "+%d" % int(heals[i]), Color("7ae08a"))
		_vfx("healing", u.cell, 1.0, 6.0, u.size)
	_shake_board(3.0)
	_log("%s 苔藓：%d 只石头人回复 %d%% 生命" % [unit.display, targets.size(), unit.moss_pct],
		Color("7ae08a"))
	_refresh_hud()


## 白虎「虎啸」：朝最近的敌人吼出音爆（朴素特效包的 wind/sonic-boom），接下来 4 回合攻击 +4、暴击 +15%。
func _on_tiger_roar_cast(unit: Battle.UnitData) -> void:
	if views.has(unit):
		views[unit].play_skill()
	var foe := _enemy_of(unit)
	var face := 1.0
	if foe != null:
		face = 1.0 if foe.cell.x >= unit.cell.x else -1.0
	_vfx("sonicboom", unit.cell, face, -40.0, unit.size)
	_spawn_popup(_view_pos(unit) + Vector2(0, -110), "虎啸", Color("f0a04a"))
	_shake_board(7.0)
	_log("%s 虎啸：接下来 %d 回合攻击 +%d、暴击 +%d%%" % [unit.display, unit.tiger_roar_turns,
		unit.tiger_roar_atk, unit.tiger_roar_crit], Color("f0a04a"))
	_refresh_hud()


## 白虎「飞走」：脚下卷起旋风，接下来 4 回合闪避 +15%、移动 +2。
func _on_flee_cast(unit: Battle.UnitData) -> void:
	if views.has(unit):
		views[unit].play_skill()
	_flee_vfx(unit)
	_spawn_popup(_view_pos(unit) + Vector2(0, -110), "飞走", Color("9ad0ff"))
	_shake_board(4.0)
	_log("%s 飞走：接下来 %d 回合闪避 +%d%%、移动 +%d" % [unit.display, unit.flee_turns,
		unit.flee_dodge, unit.flee_move], Color("9ad0ff"))
	_refresh_hud()


## 白虎「飞走」的旋风：粒子库的 ice/blizzard-vortex。它是循环特效，播 0.9 秒后 stop() 淡出。
## sprite-sheet 包里没有风系特效，所以这一处仍然用粒子库（scripts/pfx.gd）。
func _flee_vfx(unit: Battle.UnitData) -> void:
	var fx := Pxfx.spawn(board, "ice/blizzard-vortex", _foot_pos(unit.cell, unit.size),
		{"scale": 1.3, "z": 58})
	if fx == null:
		return
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if is_instance_valid(fx):
			fx.call("stop"))


## 白虎「飞爪」：朝一个方向挥爪，贴着它那一侧的 3×3 区域里每个敌人各挨一爪（特效 `attack_claw.png`）。
func _on_claw_cast(unit: Battle.UnitData, dir: Vector2i, hits: Array) -> void:
	_mark_skill_area(unit, battle.claw_cells(unit, dir), true)
	if views.has(unit):
		var uv: UnitView = views[unit]
		uv.face_toward(dir)
		uv.play_skill()
	var bled := 0
	for h in hits:
		var u: Battle.UnitData = h["unit"]
		if not views.has(u):
			continue
		var v: UnitView = views[u]
		v.set_hp(u.hp_ratio())
		v.play_hurt()
		_spawn_popup(v.position + Vector2(0, -60), "-%d" % int(h["damage"]), Art.CRIMSON)
		_vfx("claw", u.cell, -1.0 if dir.x < 0 else 1.0, -6.0, u.size)
		if bool(h["bleeding"]):
			bled += 1
			v.bleed_turns = u.bleed_turns
			_vfx("bleed", u.cell, 1.0, -8.0)
			_spawn_popup(v.position + Vector2(0, -84), "流血", Color("d84040"))
	_shake_board(7.0)
	var tail := "，其中 %d 人流血" % bled if bled > 0 else ""
	_log("%s 飞爪：%d 名敌人各受到 %d%% 伤害%s" % [unit.display, hits.size(),
		Battle.CLAW_PCT, tail], Color("d84040"))
	_refresh_hud()


## 障碍变了（石头被「化石」变成石头人）：重画棋盘上的树 / 石头。
func _on_obstacles_changed() -> void:
	board.set_obstacles(battle.obstacles, battle.rocks)


## 咆哮加强的那一击命中。
func _on_roar_hit(attacker: Battle.UnitData, target: Battle.UnitData, dmg: int,
		stunned: bool) -> void:
	if stunned:
		_vfx("stun", target.cell, 1.0, -46.0)
		_spawn_popup(views[target].position + Vector2(0, -84), "眩晕", Color("9ad0ff"))
		_log("%s 的咆哮震慑了 %s：眩晕一回合" % [attacker.display, target.display],
			Color("9ad0ff"))
	else:
		_log("%s 的咆哮加强了这一击（+50%%）" % attacker.display, Color("e06a3a"))
	_refresh_hud()

func _on_rend_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int) -> void:
	if views.has(unit):
		views[unit].face_toward(target.cell - unit.cell)
		views[unit].play_attack(Vector2(target.cell - unit.cell).normalized())
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		tv.vuln_turns = target.vulnerable
		_spawn_popup(tv.position + Vector2(0, -60), "-%d" % dmg, Art.CRIMSON)
		_vfx("debuff", target.cell, 1.0, -18.0)
	_log("%s 撕开 %s 的护甲：%d 伤害，目标易伤 %d 回合（受到伤害 +20%%）" % [
		unit.display, target.display, dmg, target.vulnerable], Color("c060a0"))
	_shake_board(4.0)
	_refresh_hud()


## 哥布林刀手的「劈砍」：120% 伤害，50% 几率流血。
func _on_slash_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int,
		bleeding: bool) -> void:
	if views.has(unit):
		var uv: UnitView = views[unit]
		uv.face_toward(target.cell - unit.cell)
		uv.play_skill()
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -60), "-%d" % dmg, Art.CRIMSON)
		if bleeding:
			tv.bleed_turns = target.bleed_turns
			_vfx("bleed", target.cell, 1.0, -8.0)
			_spawn_popup(tv.position + Vector2(0, -84), "流血", Color("d84040"))
	_shake_board(6.0)
	if bleeding:
		_log("刀手 劈砍：%d 伤害，%s 流血 3 回合（每回合 -3%% 生命）" % [dmg, target.display],
			Color("d84040"))
	else:
		_log("刀手 劈砍：%d 伤害" % dmg, Art.CRIMSON)
	_refresh_hud()


## 流血结算：行动结束时掉 3% 最大生命。
func _on_bled(unit: Battle.UnitData, dmg: int) -> void:
	if views.has(unit):
		var v: UnitView = views[unit]
		v.set_hp(unit.hp_ratio())
		v.bleed_turns = unit.bleed_turns
		_spawn_popup(v.position + Vector2(0, -56), "-%d" % dmg, Color("d84040"))
	_log("%s 流血：-%d 生命" % [unit.display, dmg], Color("d84040"))
	_refresh_hud()


## 哥布林斧兵的「力劈」：130% 伤害，30% 几率眩晕。
func _on_heavy_cleave_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int,
		stunned: bool) -> void:
	if views.has(unit):
		var uv: UnitView = views[unit]
		uv.face_toward(target.cell - unit.cell)
		uv.play_skill()
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -60), "-%d" % dmg, Art.CRIMSON)
		if stunned:
			_vfx("stun", target.cell, 1.0, -46.0)
			_spawn_popup(tv.position + Vector2(0, -84), "眩晕", Color("9ad0ff"))
	_vfx("smash", target.cell, 1.0, -14.0)
	_shake_board(7.0)
	if stunned:
		_log("斧兵 力劈：%d 伤害，%s 被劈晕了（跳过一回合）" % [dmg, target.display],
			Color("9ad0ff"))
	else:
		_log("斧兵 力劈：%d 伤害" % dmg, Art.CRIMSON)
	_refresh_hud()


## 狼骑兵的「嚎叫」：5 格内的狼 +3 攻击，持续 5 回合。
func _on_howl_cast(unit: Battle.UnitData, buffed: Array) -> void:
	_mark_skill_area(unit, battle.radius_cells(unit, Battle.HOWL_RANGE), false)
	if views.has(unit):
		views[unit].play_skill()
	for u in buffed:
		if views.has(u):
			var v: UnitView = views[u]
			v.play_hurt()
			_spawn_popup(v.position + Vector2(0, -64), "攻 +%d" % Battle.HOWL_ATK, Art.GOLD)
			_vfx("power", u.cell, 1.0, -10.0)
	_log("%s 嚎叫：%d 条狼攻击 +%d（持续 %d 回合）" % [unit.display, buffed.size(), Battle.HOWL_ATK, Battle.HOWL_TURNS], Art.GOLD)
	_shake_board(5.0)
	_refresh_hud()


## 狂战士的「狂暴」：3 回合内伤害 +40%、速度 +3。
func _on_berserk_cast(unit: Battle.UnitData) -> void:
	if views.has(unit):
		var v: UnitView = views[unit]
		v.play_skill()
		v.berserk_turns = unit.berserk_turns
		_spawn_popup(v.position + Vector2(0, -64), "狂暴", Color("e0503a"))
	_vfx("rageaura", unit.cell, 1.0, -10.0)
	_log("%s 狂暴：3 回合内伤害 +40%%、速度 +3" % unit.display, Color("e0503a"))
	_shake_board(6.0)
	_refresh_hud()


## 哥布林盾兵的「防御」：100% 伤害 + 8 点护甲。
func _on_defend_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int,
		shield: int) -> void:
	if views.has(unit):
		var uv: UnitView = views[unit]
		uv.face_toward(target.cell - unit.cell)
		uv.play_skill()
		_spawn_popup(uv.position + Vector2(0, -64), "护甲 +%d" % shield, Color("6fa8ff"))
		_vfx("power", unit.cell, 1.0, -10.0)
	_armor_vfx(unit)
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -60), "-%d" % dmg, Art.CRIMSON)
	_shake_board(5.0)
	_log("%s 防御：%d 伤害，自身获得 %d 点护甲" % [unit.display, dmg, shield],
		Color("6fa8ff"))
	_refresh_hud()


## 哥布林飞斧手的「飞斧」：4 格内最近两个敌人各吃 80% 伤害。
func _on_axe_throw_cast(unit: Battle.UnitData, targets: Array, damages: Array) -> void:
	if views.has(unit):
		views[unit].play_skill()
	var from := board.cell_center(unit.cell) + Vector2(0, -26)
	for i in targets.size():
		var target: Battle.UnitData = targets[i]
		if not views.has(target):
			continue
		var tv: UnitView = views[target]
		var to := board.cell_center(target.cell) + Vector2(0, -22)
		Projectile.spawn_axe(board, from, to, func() -> void:
			pass)
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -60), "-%d" % int(damages[i]), Art.CRIMSON)
	_shake_board(5.0)
	var parts: Array = []
	for i in targets.size():
		parts.append("%s -%d" % [targets[i].display, int(damages[i])])
	_log("飞斧手 掷出飞斧：%s" % "、".join(parts), Art.CRIMSON)
	_refresh_hud()


## 黄金头冠：回合结束获得护甲。
func _on_shield_gained(unit: Battle.UnitData, amount: int) -> void:
	if views.has(unit):
		var v: UnitView = views[unit]
		_spawn_popup(v.position + Vector2(0, -56), "护甲 +%d" % amount, Color("6fa8ff"))
	_armor_vfx(unit)
	_log("%s 黄金头冠：获得 %d 点护甲" % [unit.display, amount], Color("6fa8ff"))
	_refresh_hud()


## 黄金巨斧：技能伤害后攻击提升。
func _on_skill_atk_gained(unit: Battle.UnitData, atk: int) -> void:
	if views.has(unit):
		var v: UnitView = views[unit]
		_spawn_popup(v.position + Vector2(0, -78), "攻 +10%%", Art.GOLD)
		_vfx("buff", unit.cell, 1.0, -14.0)
	_log("%s 黄金巨斧：攻击 +10%%（攻 %d）" % [unit.display, atk], Art.GOLD)
	_refresh_hud()


## 闪避：往远离攻击者的方向挪一格，原地留下残影。
func _on_dodged(attacker: Battle.UnitData, defender: Battle.UnitData,
		from_cell: Vector2i, to_cell: Vector2i) -> void:
	_sfx("dodge")
	if views.has(defender):
		var v: UnitView = views[defender]
		# 残影留在原位
		var ghost := v.make_ghost()
		ghost.position = _foot_pos(from_cell, defender.size)
		ghost.z_index = 3
		ghost.modulate = Color(0.72, 0.92, 1.0, 0.72)
		board.add_child(ghost)
		var tw := create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.36)
		tw.tween_callback(ghost.queue_free)
		# 自己往后闪一格
		if to_cell != from_cell:
			v.play_move(_foot_pos(to_cell, defender.size), 0.16)
		_spawn_popup(_foot_pos(to_cell, defender.size) + Vector2(0, -74), "闪避",
			Color("8ad8ff"))
	_log("%s 闪开了 %s 的攻击" % [defender.display, attacker.display], Color("8ad8ff"))
	_refresh_hud()

## 将军「战吼」：范围内的哥布林攻击 +25%。
func _on_warcry_cast(unit: Battle.UnitData, buffed: Array) -> void:
	_mark_skill_area(unit, battle.radius_cells(unit, Battle.WARCRY_RANGE), false)
	if views.has(unit):
		views[unit].play_skill()
	_vfx("buff", unit.cell, 1.0)
	for u in buffed:
		if views.has(u):
			var bv: UnitView = views[u]
			_vfx("buff", u.cell, 1.0)
			_spawn_popup(bv.position + Vector2(0, -78), "攻 +25%", Art.GOLD, 1.05)
	_log("%s 战吼：%d 个哥布林攻击 +25%%（3 回合）" % [unit.display, buffed.size()],
		Color("e06a3a"))
	_shake_board(4.0)
	_refresh_hud()


## 将军「跳劈」：跳到目标身边再砸一刀。
func _on_leap_cast(unit: Battle.UnitData, target: Battle.UnitData, from_cell: Vector2i,
		to_cell: Vector2i, dmg: int) -> void:
	if views.has(unit):
		var uv: UnitView = views[unit]
		var from := _foot_pos(from_cell, unit.size)
		var to := _foot_pos(to_cell, unit.size)
		uv.position = from
		uv.face_toward(Vector2(to_cell.x - from_cell.x, to_cell.y - from_cell.y))
		# 抛物线跳过去
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void:
			var p := from.lerp(to, k)
			p.y -= sin(k * PI) * 46.0
			uv.position = p, 0.0, 1.0, 0.26)
		uv.play_attack(Vector2(to_cell.x - from_cell.x, to_cell.y - from_cell.y))
	_focus_on(unit)
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -64), "-%d" % dmg, Art.CRIMSON, 1.2)
	_vfx("smash", target.cell, 1.0)
	_shake_board(10.0)
	_log("%s 跳劈：%s 受到 %d 伤害（150%%）" % [unit.display, target.display, dmg], Art.CRIMSON)
	_refresh_hud()


## 寒冰宝石：轮末减速。
func _on_slowed(unit: Battle.UnitData, target: Battle.UnitData, turns: int) -> void:
	if views.has(target):
		var tv: UnitView = views[target]
		tv.slow_turns = target.slow_turns
		tv.queue_redraw()
		_spawn_popup(tv.position + Vector2(0, -78), "减速 %d" % turns, Color("7ad0e8"))
		_vfx("debuff", target.cell, 1.0, -14.0, target.size)
	_log("%s 寒冰宝石：%s 减速 %d 回合（速度 -%d%%）" %
		[unit.display, target.display, turns, target.slow_pct], Color("7ad0e8"))
	_refresh_hud()


## 地狱烈火：轮末灼烧。
func _on_burned(unit: Battle.UnitData, target: Battle.UnitData, dmg: int) -> void:
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -64), "灼烧 -%d" % dmg, Color("f08040"))
		_vfx("hit", target.cell, 1.0, -14.0, target.size)
	_log("%s 地狱烈火：%s 受到 %d 伤害" % [unit.display, target.display, dmg],
		Color("f08040"))
	_refresh_hud()


## 黄金牙齿：轮末补刀。
func _on_round_strike(unit: Battle.UnitData, target: Battle.UnitData) -> void:
	_log("%s 黄金牙齿：扑向 %s" % [unit.display, target.display], Art.GOLD)
	if views.has(unit):
		var uv: UnitView = views[unit]
		uv.face_toward(Vector2(target.cell.x - unit.cell.x, 0))
	_log("—— 第 %d 回合结束 ——" % battle.round_no, Art.MUTED)
	_refresh_hud()


func _on_turn_started(unit: Battle.UnitData) -> void:
	board.clear_skill_area()
	_crit_popup_shown = false
	_hide_menu()
	busy = false
	player_turn = false
	board.interactive = false
	board.clear_highlights()
	_face_towards_enemy(unit)
	_focus_on(unit)
	for u in battle.units:
		if views.has(u):
			views[u].is_active = (u == unit and u.alive)
	_refresh_hud()
	if battle.is_over:
		return
	if unit.team == 1:
		_run_enemy_turn(unit)
	else:
		player_turn = true
		board.interactive = true
		_refresh_highlights()


## 被撞退 / 被推走：把视图滑到新格子（保持原朝向，不跟着被推的方向转身）。
func _on_pushed(unit: Battle.UnitData, _from: Vector2i, to: Vector2i) -> void:
	if views.has(unit):
		var v: UnitView = views[unit]
		v.play_move(_foot_pos(to, unit.size), 0.2)
	_log("%s 被撞退到 %s" % [unit.display, battle.coord_name(to)], Art.CRIMSON)
	_refresh_hud()


func _on_moved(unit: Battle.UnitData, _from: Vector2i, to: Vector2i) -> void:
	_log("%s 移动到 %s" % [unit.display, battle.coord_name(to)], Art.MUTED)
	_focus_on(unit)
	_refresh_hud()


## 用到的特效：全部来自「超级奇幻特效包」（Super Pixel Effects Gigapack）的 spritesheet，
## grid 排布，pivot 一律取帧中心，scale 按「屏幕上的大小」定（原包建议 15 FPS = 66.7ms/帧）。
const VFX := {
	"levelup": {"sheet": "res://assets/vfx/symbol_level_up_text.png", "fw": 320, "fh": 128,
		"frames": 44, "ms": 45.0, "pivot": Vector2(160, 64), "scale": 0.55},
	"hit": {"sheet": "res://assets/vfx/symmetrical_impact_001.png", "fw": 96, "fh": 96,
		"frames": 7, "ms": 66.7, "pivot": Vector2(48, 48), "scale": 0.75},
	"buff": {"sheet": "res://assets/vfx/spell_attack_up.png", "fw": 128, "fh": 128,
		"frames": 18, "ms": 60.0, "pivot": Vector2(64, 64), "scale": 0.7},
	"debuff": {"sheet": "res://assets/vfx/spell_debuff.png", "fw": 128, "fh": 128,
		"frames": 33, "ms": 50.0, "pivot": Vector2(64, 64), "scale": 0.7},
	"charge": {"sheet": "res://assets/vfx/directional_impact_002.png", "fw": 140, "fh": 50,
		"frames": 7, "ms": 66.7, "pivot": Vector2(70, 25), "scale": 0.9},
	"roar": {"sheet": "res://assets/vfx/symbol_alert.png", "fw": 80, "fh": 80,
		"frames": 14, "ms": 66.7, "pivot": Vector2(40, 40), "scale": 1.0},
	"stun": {"sheet": "res://assets/vfx/status_confused.png", "fw": 48, "fh": 48,
		"frames": 16, "ms": 70.0, "pivot": Vector2(24, 24), "scale": 1.2},
	"bleed": {"sheet": "res://assets/vfx/burst_splatter.png", "fw": 64, "fh": 64,
		"frames": 10, "ms": 66.7, "pivot": Vector2(32, 32), "scale": 1.0},
	"smash": {"sheet": "res://assets/vfx/toon_impact_002.png", "fw": 128, "fh": 128,
		"frames": 16, "ms": 60.0, "pivot": Vector2(64, 64), "scale": 0.85},
	"power": {"sheet": "res://assets/vfx/spell_buff.png", "fw": 128, "fh": 128,
		"frames": 30, "ms": 50.0, "pivot": Vector2(64, 64), "scale": 0.7},
	"rageaura": {"sheet": "res://assets/vfx/fire_looping_003A.png", "fw": 80, "fh": 128,
		"frames": 5, "ms": 140.0, "pivot": Vector2(40, 64), "scale": 1.1},
	"shield": {"sheet": "res://assets/vfx/spell_defense_up.png", "fw": 128, "fh": 128,
		"frames": 18, "ms": 60.0, "pivot": Vector2(64, 64), "scale": 1.0},
	"sonicboom": {"sheet": "res://assets/vfx/round_light_burst.png", "fw": 256, "fh": 144,
		"frames": 9, "ms": 80.0, "pivot": Vector2(128, 72), "scale": 1.0},
	"quake": {"sheet": "res://assets/vfx/symmetrical_impact_006.png", "fw": 160, "fh": 160,
		"frames": 8, "ms": 80.0, "pivot": Vector2(80, 80), "scale": 1.0},
	"earthspike": {"sheet": "res://assets/vfx/stylized_impact_001.png", "fw": 128, "fh": 128,
		"frames": 9, "ms": 70.0, "pivot": Vector2(64, 64), "scale": 0.8},
	"healing": {"sheet": "res://assets/vfx/spell_heal.png", "fw": 128, "fh": 128,
		"frames": 16, "ms": 66.7, "pivot": Vector2(64, 64), "scale": 0.8},
	"claw": {"sheet": "res://assets/vfx/attack_claw.png", "fw": 64, "fh": 64,
		"frames": 7, "ms": 66.7, "pivot": Vector2(32, 32), "scale": 1.4},
	"crit": {"sheet": "res://assets/vfx/round_firework_burst.png", "fw": 96, "fh": 96,
		"frames": 15, "ms": 66.7, "pivot": Vector2(48, 48), "scale": 1.0},
	"spinslash": {"sheet": "res://assets/vfx/attack_multi_slash.png", "fw": 64, "fh": 64,
		"frames": 16, "ms": 66.7, "pivot": Vector2(32, 32), "scale": 1.8},
}


## 获得护甲时罩在单位身上的护甲特效（盾兵「叠甲」、黄金头冠、哥布林盾兵「防御」）。
func _armor_vfx(unit: Battle.UnitData) -> void:
	_vfx("shield", unit.cell, 1.0, -8.0, unit.size)


## 特效对应的音效：_vfx() 播特效时顺手播；没列出来的特效不出声。
## 普攻命中 / 暴击 / 闪避 / 领金币不走特效，直接在各自回调里 _sfx()。
const VFX_SFX := {
	"buff": "buff",
	"power": "buff",
	"shield": "buff",
	"roar": "buff",
	"rageaura": "buff",
	"debuff": "debuff",
	"stun": "debuff",
	"smash": "swish",
	"spinslash": "swish",
	"claw": "swish",
	"charge": "slam",
	"quake": "slam",
	"earthspike": "slam",
	"healing": "heal",
	"sonicboom": "boom",
	"levelup": "levelup",
}


## mul：再乘一个缩放（大体型单位用），其余参数见 VFX 表。
## snd：false 时只播特效、不出声（剑士「毅力」每回合都触发，太频繁不出声）。
func _vfx(name: String, cell: Vector2i, facing := 1.0, y_off := -14.0, size := 1,
		mul := 1.0, snd := true) -> void:
	var d: Dictionary = VFX.get(name, {})
	if d.is_empty():
		return
	Vfx.spawn(board, String(d["sheet"]), int(d["fw"]), int(d["fh"]), int(d["frames"]),
		float(d["ms"]), d["pivot"],
		board.cell_center(cell) + Vector2(size - 1, size - 1) * 0.5 * Board.TILE
			+ Vector2(0, y_off), float(d["scale"]) * mul, facing)
	if not snd:
		return
	var key := String(VFX_SFX.get(name, ""))
	if key != "":
		_sfx(key)


## 播一个音效（素材没导入时安静跳过）。
func _sfx(key: String) -> void:
	var path := String(SFX.get(key, ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_sfx_last.get(key, -1.0)) < SFX_GAP:
		return
	_sfx_last[key] = now
	var p: AudioStreamPlayer = _sfx_players.get(key, null)
	if p == null:
		p = AudioStreamPlayer.new()
		p.stream = load(path)
		p.volume_db = SFX_DB
		add_child(p)
		_sfx_players[key] = p
	p.play()


## 暴击：伤害 ×1.5，飘字金色 + 爆裂特效。
func _on_crit_hit(attacker: Battle.UnitData, defender: Battle.UnitData, dmg: int) -> void:
	_sfx("crit")
	if views.has(defender):
		var v: UnitView = views[defender]
		_spawn_popup(v.position + Vector2(0, -92), "暴击 -%d" % dmg, Art.GOLD, 1.35)
		_crit_popup_shown = true
	_vfx("crit", defender.cell, 1.0, -6.0, defender.size)
	_shake_board(9.0)
	_log("%s 暴击！%s 受到 %d 伤害" % [attacker.display, defender.display, dmg],
		Art.GOLD)


func _on_attacked(attacker: Battle.UnitData, defender: Battle.UnitData, dmg: int) -> void:
	var dv: UnitView = views[defender]
	dv.set_hp(defender.hp_ratio())
	dv.play_hurt()
	# 暴击时 _on_crit_hit 已经弹过「暴击 -N」（并播过暴击音效），这里就不再弹第二个数字、第二个声音
	if not _crit_popup_shown:
		var pop_col := Art.GOLD if defender.team == 1 else Art.CRIMSON
		_spawn_popup(dv.position + Vector2(0, -64), "-%d" % dmg, pop_col)
		_sfx("spell_hit" if attacker.kind == "mage" else "hit")
	_crit_popup_shown = false
	var face := 1.0 if defender.cell.x >= attacker.cell.x else -1.0
	# 我方单位挨打：火花
	if defender.team == 0:
		_vfx("hit", defender.cell, -face)
	var is_mage := attacker.kind == "mage"
	var ranged := is_mage or attacker.kind == "archer" \
		or attacker.promo == "hunter" or attacker.promo == "crossbow"
	if ranged:
		# 远程：飞出箭 / 法球
		var from := _unit_center(attacker) + Vector2(0, -26)
		var to := _unit_center(defender) + Vector2(0, -22)
		Projectile.spawn(board, from, to, is_mage, func() -> void:
			pass)
	_shake_board(5.0)
	var extra := ""
	if attacker.talent == "longshot" and battle.has_unit_between(attacker, defender):
		extra = "（远射·必暴）"
	if battle.has_last_one_bonus(attacker):
		extra += "（河豚 +%d%%）" % attacker.last_one_dmg
	var rp := battle.range_bonus_pct(attacker, defender)
	if rp > 0:
		extra += "（金箭 +%d%%）" % rp
	_log("%s 命中 %s，造成 %d 伤害%s" % [attacker.display, defender.display, dmg, extra],
		Art.CREAM)
	_refresh_hud()


## 法师天赋「溅射」：目标旁边的敌人吃 25% 伤害。
## 哥布林将军「眩晕斩」：50% 伤害 + 眩晕。
func _on_stun_cast(attacker: Battle.UnitData, target: Battle.UnitData, dmg: int) -> void:
	if views.has(attacker):
		views[attacker].face_toward(target.cell - attacker.cell)
		views[attacker].play_attack(Vector2(target.cell - attacker.cell).normalized())
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -56), "-%d" % dmg, Art.CRIMSON)
	_log("%s 眩晕斩：%s 受到 %d 伤害并被眩晕" % [attacker.display, target.display, dmg],
		Art.CRIMSON)
	_refresh_hud()


## 被眩晕的单位跳过一回合。
func _on_stun_skipped(unit: Battle.UnitData) -> void:
	_log("%s 被眩晕，跳过一回合" % unit.display, Art.MUTED)
	if views.has(unit):
		_spawn_popup(views[unit].position + Vector2(0, -56), "眩晕", Art.MUTED)
	_refresh_hud()


## 野猪技能「愤怒」：攻击 +3，当回合不能攻击。
## 野猪的「冲撞」：120% 伤害 + 击退一格。
func _on_charge_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int,
		pushed: bool) -> void:
	if views.has(unit):
		var uv: UnitView = views[unit]
		uv.face_toward(target.cell - unit.cell)
		uv.play_skill()
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -60), "-%d" % dmg, Art.CRIMSON)
	_vfx("charge", target.cell, 1.0, 4.0)
	_shake_board(7.0)
	if pushed:
		_log("%s 冲撞：%d 伤害，把 %s 撞退一格" % [unit.display, dmg, target.display],
			Art.CRIMSON)
	else:
		_log("%s 冲撞：%d 伤害，%s 被挡住没退" % [unit.display, dmg, target.display],
			Art.CRIMSON)
	_refresh_hud()

func _on_splashed(attacker: Battle.UnitData, target: Battle.UnitData, dmg: int) -> void:
	if not views.has(target):
		return
	var tv: UnitView = views[target]
	tv.set_hp(target.hp_ratio())
	tv.play_hurt()
	_spawn_popup(tv.position + Vector2(0, -56), "溅射 -%d" % dmg, Art.PURPLE_SOFT)
	_log("溅射：%s 受到 %d 伤害" % [target.display, dmg], Art.PURPLE_SOFT)
	_refresh_hud()


func _on_died(unit: Battle.UnitData) -> void:
	_log("%s 被击倒" % unit.display, Art.CRIMSON)
	if views.has(unit):
		var v: UnitView = views[unit]
		v.is_active = false
		v.play_death()
	_refresh_hud()


func _on_finished(won: bool) -> void:
	board.clear_skill_area()
	_battle_over = true
	_battle_won = won
	player_turn = false
	board.interactive = false
	board.clear_highlights()
	for u in battle.units:
		if views.has(u):
			views[u].is_active = false
	_log("战斗胜利！" if won else "剑士倒下了……", Art.GOLD if won else Art.CRIMSON)
	_refresh_hud()

	var recs: Array = []
	for u in battle.units:
		if u.team == 0:
			recs.append({"index": u.party_index, "alive": u.alive})

	# 有角色升级 → 先播升级特效，再弹结算面板
	if won:
		var ups: Array = RunState.preview_level_ups(recs)
		if not ups.is_empty():
			await _play_level_ups(ups)

	await get_tree().create_timer(0.5).timeout
	if won:
		# 胜利：弹战利品清单 —— 点哪一行才领哪一行，按钮返回地图
		_loot_shown = true
		loot.show_loot(RunState.preview_loot())
	else:
		overlay.show_result(false, "点击返回路线 · 本次远征结束")


## 逐个播放升级特效（角色头顶金色光环 + 光点 + 「升级！Lv.N」）。
func _play_level_ups(ups: Array) -> void:
	for i in ups.size():
		var up: Dictionary = ups[i]
		var target: Battle.UnitData = null
		for u in battle.units:
			if u.team == 0 and u.party_index == int(up["index"]):
				target = u
				break
		if target != null and views.has(target):
			_play_level_up(views[target], target.cell, int(up["to"]))
		_log("%s 升到 %d 级！" % [String(up["name"]), int(up["to"])], Art.GOLD)
		_refresh_hud()
		await get_tree().create_timer(1.0).timeout
	# 全部播完再停一下，让最后一个特效放完
	await get_tree().create_timer(0.45).timeout


func _play_level_up(view: UnitView, cell: Vector2i, new_level: int) -> void:
	view.queue_redraw()
	_vfx("levelup", cell, 1.0, -46.0)


func _on_continue_pressed() -> void:
	_leave_battle()


## 玩家在战利品弹窗里点了哪一行，那一行现在才入账。at 是那一行图标的屏幕位置。
func _on_loot_row_claimed(kind: String, at: Vector2) -> void:
	if kind == "gold":
		var got := RunState.claim_battle_gold()
		if got > 0:
			_log("领取金币 +%d" % got, Art.GOLD)
			_sfx("coin")
	elif kind == "treasure":
		var tid := RunState.claim_battle_treasure()
		if tid != "":
			_sfx("coin")
			var info: Dictionary = RunState.TREASURES.get(tid, {})
			_log("获得宝物：%s" % String(info.get("name", tid)), Art.GOLD)
			_fly_treasure(tid, at)
	_refresh_treasure_texs()
	_refresh_hud()


## 宝物入账的特效：虚影从 at 飞到宝物栏里它自己的那一格。
func _fly_treasure(id: String, at: Vector2) -> void:
	var slot := RunState.treasures.find(id)
	if slot < 0:
		return
	var icon := String(RunState.TREASURES.get(id, {}).get("icon", ""))
	TreasureFly.play(self, icon, at, _treasure_slot_rect(slot))


## 宝物的机制生效：在宝物栏那一格播一下虚影（由小变大、越来越透明）。
func _pulse_treasure(id: String) -> void:
	var slot := RunState.treasures.find(id)
	if slot < 0:
		return
	var icon := String(RunState.TREASURES.get(id, {}).get("icon", ""))
	TreasureFly.pulse(self, icon, _treasure_slot_rect(slot))


func _on_treasure_fx(id: String) -> void:
	_pulse_treasure(id)


func _leave_battle() -> void:
	if _leaving:
		return
	_leaving = true
	# 把这一场的残血 / 气写回队伍；阵亡的人下一场带 1 血、一半气回归。
	var records: Array = []
	for u in battle.units:
		if u.team == 0:
			records.append({"index": u.party_index, "hp": u.hp, "alive": u.alive,
				"mana": u.mana})
	# 弹过战利品清单：只有玩家点过的那一行才入账，这里不再自动发
	RunState.finish_battle(_battle_won, records, not _loot_shown)
	get_tree().change_scene_to_file("res://scenes/Map.tscn")


# ---- 玩家操作 ----

func _on_cell_clicked(cell: Vector2i) -> void:
	if not player_turn or busy or battle.is_over:
		return
	var unit := battle.current
	if unit == null or unit.team != 0:
		return

	# 正在给物品选目标：点我方角色就用，点别处取消
	if _item_target != "":
		var tt := battle.unit_at(cell)
		if tt != null and tt.team == 0 and tt.alive:
			_use_item_on(tt)
		else:
			_cancel_item_target()
		return

	var other := battle.unit_at(cell)
	if other == unit:
		_show_menu(unit)
		return
	if other != null and battle.can_attack(unit, other):
		_hide_menu()
		_do_player_attack(unit, other)
		return
	if not battle.moved_this_turn and board.reachable.has(cell):
		_do_player_move(unit, cell)
		return
	_nudge()


func _input(event: InputEvent) -> void:
	if camera == null:
		return
	if _battle_over:
		return   # 战斗结束后点击全交给结算面板 / 战利品弹窗
	# 正在给物品选目标：右键 / ESC 取消（右键平时是结束回合，这里先吃掉）
	if _item_target != "":
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			_cancel_item_target()
			return
		if event is InputEventKey and event.pressed and not event.echo \
				and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_cancel_item_target()
			return
	# 物品弹窗：先吃点击和滚轮（滚轮平时是缩放镜头）
	if _item_popup != null and is_instance_valid(_item_popup):
		var ip: Vector2 = board.get_global_mouse_position()
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var pick: String = _item_popup.hit_test(ip)
				get_viewport().set_input_as_handled()
				if pick != "":
					_on_item_picked(pick)
				elif not _item_popup.contains(ip):
					_close_item_popup()
				return
			if _item_popup.contains(ip) and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_item_popup.scroll_by(-ItemPopup.ROW_H)
				get_viewport().set_input_as_handled()
				return
			if _item_popup.contains(ip) and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_item_popup.scroll_by(ItemPopup.ROW_H)
				get_viewport().set_input_as_handled()
				return
	# 自绘的按钮先吃点击，别让棋盘容器抢走
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if _menu != null and is_instance_valid(_menu):
			var bp: Vector2 = board.get_global_mouse_position()
			var act: String = _menu.hit_test(bp)
			if act != "":
				get_viewport().set_input_as_handled()
				_menu_action(act)
				return
			if _menu.contains(bp):
				get_viewport().set_input_as_handled()
				return
			_hide_menu()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom_by(CameraRig.ZOOM_STEP)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom_by(-CameraRig.ZOOM_STEP)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _battle_over:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_R:
				get_tree().reload_current_scene()
			elif event.keycode == KEY_SPACE:
				_leave_battle()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			get_tree().reload_current_scene()
		elif event.keycode == KEY_SPACE:
			_on_end_turn_pressed()
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		_on_end_turn_pressed()


func _on_end_turn_pressed() -> void:
	if not player_turn or busy or battle.is_over:
		return
	_log("剑士 按兵不动", Art.MUTED)
	_end_player_turn()


func _do_player_move(unit: Battle.UnitData, cell: Vector2i) -> void:
	busy = true
	board.interactive = false
	board.clear_highlights()
	battle.perform_move(unit, cell)

	var v: UnitView = views[unit]
	await v.play_move(_view_pos(unit))
	_face_towards_enemy(unit)

	var targets := battle.attackable(unit)
	var cells: Array[Vector2i] = []
	for e in targets:
		cells.append_array(battle.cells_of(e))
	board.targets = cells
	board.attack_cells = battle.attack_cells(unit)
	board.interactive = true
	board.queue_redraw()
	busy = false

	# 移动完就弹出行动菜单：攻击 / 技能 / 休息
	if battle.current == unit and not battle.is_over:
		_show_menu(unit)


func _do_player_attack(unit: Battle.UnitData, target: Battle.UnitData) -> void:
	busy = true
	board.interactive = false
	board.clear_highlights()
	await _resolve_attack(unit, target)
	busy = false
	if battle.is_over:
		player_turn = false
	else:
		_end_player_turn()


## 转职技能：盾兵「叠甲」加护甲、斧兵「旋风斩」扫周围八格。
func _on_skill_pressed() -> void:
	if not player_turn or busy or battle.is_over:
		return
	var u := battle.current
	if u == null or u.team != 0:
		return
	if u.skill == "fortify":
		if battle.use_fortify(u):
			player_turn = false
			board.interactive = false
			board.clear_highlights()
			busy = true
			await get_tree().create_timer(0.5).timeout
			busy = false
			if battle.is_over:
				return
			battle.end_turn()
	elif u.skill == "rapid":
		var hits := battle.use_rapid(u)
		if hits.is_empty():
			_log("射程内没有敌人", Art.MUTED)
			return
		player_turn = false
		board.interactive = false
		board.clear_highlights()
		busy = true
		await get_tree().create_timer(0.5).timeout
		busy = false
		if battle.is_over:
			return
		battle.end_turn()
	elif u.skill == "aim":
		var aim_target := battle.first_attackable(u)
		if aim_target == null:
			_log("射程内没有敌人", Art.MUTED)
			return
		if battle.use_aim(u, aim_target):
			player_turn = false
			board.interactive = false
			board.clear_highlights()
			busy = true
			await get_tree().create_timer(0.5).timeout
			busy = false
			if battle.is_over:
				return
			battle.end_turn()
	elif u.skill == "whirlwind":
		if battle.use_whirlwind(u):
			player_turn = false
			board.interactive = false
			board.clear_highlights()
			busy = true
			await get_tree().create_timer(0.5).timeout
			busy = false
			if battle.is_over:
				return
			battle.end_turn()
		elif u.mana >= u.skill_cost:
			_log("身边八格没有敌人", Art.MUTED)


## 盾兵「叠甲」的演出。
func _on_fortify_cast(unit: Battle.UnitData, shield: int) -> void:
	if views.has(unit):
		views[unit].play_skill()
		_spawn_popup(views[unit].position + Vector2(0, -56), "护盾 +%d" % shield, Color("6fa8ff"))
	_armor_vfx(unit)
	_log("%s 叠甲：获得 %d 点护甲（攻击的 %d%%）" % [unit.display, shield,
		Battle.FORTIFY_PCT], Color("6fa8ff"))
	_refresh_hud()


## 弩兵「速射」的演出。
func _on_rapid_cast(unit: Battle.UnitData, hits: Array) -> void:
	for h in hits:
		var u: Battle.UnitData = h["unit"]
		if not views.has(u):
			continue
		var v: UnitView = views[u]
		if views.has(unit):
			views[unit].face_toward(u.cell - unit.cell)
		v.set_hp(u.hp_ratio())
		v.play_hurt()
		_spawn_popup(v.position + Vector2(0, -56), "-%d" % int(h["damage"]), Art.CRIMSON)
	if views.has(unit):
		views[unit].play_attack(Vector2(1, 0))
	_log("%s 速射：%d 个目标受伤" % [unit.display, hits.size()], Color("9ad0ff"))
	_refresh_hud()


## 猎人「瞄准」的演出。
func _on_aim_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int) -> void:
	if views.has(unit):
		views[unit].face_toward(target.cell - unit.cell)
		views[unit].play_attack(Vector2(target.cell - unit.cell).normalized())
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
		_spawn_popup(tv.position + Vector2(0, -56), "-%d" % dmg, Color("9ad0ff"))
	_log("%s 瞄准：%s 受到 %d 伤害" % [unit.display, target.display, dmg],
		Color("9ad0ff"))
	_refresh_hud()


## 斧兵「旋风斩」的演出：原地转一圈（pixelfx 的 melee/spin-slash），周围八格每个敌人飘字。
func _on_whirlwind_cast(unit: Battle.UnitData, hits: Array) -> void:
	if views.has(unit):
		views[unit].play_skill()
	_vfx("spinslash", unit.cell, 1.0, -6.0, unit.size)
	for h in hits:
		var u: Battle.UnitData = h["unit"]
		if not views.has(u):
			continue
		var v: UnitView = views[u]
		v.set_hp(u.hp_ratio())
		v.play_hurt()
		_spawn_popup(v.position + Vector2(0, -56), "-%d" % int(h["damage"]), Art.CRIMSON)
	_shake_board(6.0)
	_log("%s 旋风斩：周围八格 %d 名敌人受到伤害" % [unit.display, hits.size()], Color("f0a04a"))
	_refresh_hud()


func _end_player_turn() -> void:
	if battle.is_over or not player_turn or busy:
		return
	_hide_menu()
	player_turn = false
	board.interactive = false
	board.clear_highlights()
	_refresh_hud()
	battle.end_turn()


# ---- 敌方 AI ----

func _run_enemy_turn(unit: Battle.UnitData) -> void:
	await get_tree().create_timer(0.5).timeout
	if battle.is_over or battle.current != unit:
		return

	# 森林石头人：苔藓（一圈内有受伤的石头人）与化石（场上有石头）不用贴到敌人身上，先看有没有得放
	if unit.skill3 == "moss" and not battle.is_over and unit.can_skill3():
		if battle.cast_moss(unit):
			await get_tree().create_timer(0.7).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return
	if unit.skill2 == "fossil" and not battle.is_over and unit.can_skill2():
		if battle.cast_fossil(unit):
			await get_tree().create_timer(0.8).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 白虎：冷却好了就「飞走」（接下来 4 回合闪避 +15%、移动 +2），这回合不再普攻
	if unit.skill == "flee" and not battle.is_over and unit.can_skill() and unit.flee_turns <= 0:
		if battle.cast_flee(unit):
			await get_tree().create_timer(0.7).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 白虎：冷却好了就「虎啸」（接下来 4 回合攻击 +4、暴击 +15%），这回合不再普攻
	if unit.skill4 == "tiger_roar" and not battle.is_over and unit.can_skill4() \
		and unit.tiger_roar_turns <= 0:
		if battle.cast_tiger_roar(unit):
			await get_tree().create_timer(0.7).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	var target := _pick_attack_target(unit)
	if target == null:
		var step := _ai_step(unit)
		if step.x >= 0:
			battle.perform_move(unit, step)
			var v: UnitView = views[unit]
			await v.play_move(_view_pos(unit))
			_face_towards_enemy(unit)
			_refresh_hud()
			target = _pick_attack_target(unit)

	# 哥布林将军：跳劈（够得着就打最残的）> 战吼（有哥布林队友在范围内）> 普攻
	if unit.skill2 == "leap" and not battle.is_over:
		var leap_to := battle.leap_target(unit)
		if leap_to != null and battle.cast_leap(unit, leap_to):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return
	# 白虎：跳劈够不着时，朝敌人最多的那个方向「飞爪」（贴着占位的 3×3，60% 伤害 + 35% 流血，冷却 5 回合）
	if unit.skill3 == "claw" and not battle.is_over and unit.can_skill3():
		var claw_dir := battle.claw_best_dir(unit)
		if claw_dir != Vector2i.ZERO and battle.cast_claw(unit, claw_dir):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return
	if unit.skill == "warcry" and not battle.is_over and unit.can_skill():
		var allies_near := 0
		for u in battle.units:
			if u != unit and u.alive and u.team == unit.team \
					and u.kind.begins_with("goblin") \
					and battle.chebyshev(u.cell, unit.cell) <= Battle.WARCRY_RANGE:
				allies_near += 1
		if allies_near > 0 and battle.cast_warcry(unit):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 刺客：目标还没易伤就用「撕裂」（50% 伤害 + 易伤）
	if unit.skill == "rend" and target != null and not battle.is_over \
			and not target.vulnerable and unit.can_skill():
		if battle.cast_rend(unit, target):
			await get_tree().create_timer(0.5).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 熊：目标在射程内就「熊抱」（60% 伤害 + 3 攻），这回合不再普攻
	# 飞斧手：4 格内有敌人就「飞斧」（打最近两个，80% 伤害，冷却 3 回合）
	if unit.skill == "axe_throw" and not battle.is_over and unit.can_skill():
		if battle.cast_axe_throw(unit):
			await get_tree().create_timer(0.7).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 盾兵：够得着就「防御」（100% 伤害 + 8 护甲，冷却 3 回合）
	if unit.skill == "defend" and target != null and not battle.is_over and unit.can_skill():
		if battle.cast_defend(unit, target):
			await get_tree().create_timer(0.55).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 狂战士：够不着就「狂暴」（3 回合 +40% 伤害 / +3 速度，冷却 4 回合）
	if unit.skill == "berserk" and unit.can_skill() and not battle.is_over:
		if unit.berserk_turns <= 0 and battle.cast_berserk(unit):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 狼骑兵：5 格内还有没加攻的狼 → 先「嚎叫」（+3 攻 5 回合，冷却 4 回合）
	if unit.skill2 == "howl" and unit.can_skill2() and not battle.is_over:
		var need := false
		for u in battle.units:
			if u.alive and u.team == unit.team and u.kind == "wolf" \
					and u.atk_buff_turns <= 0 and battle.chebyshev(u.cell, unit.cell) <= Battle.HOWL_RANGE:
				need = true
		if need and battle.cast_howl(unit):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 石头人：身边八格有敌人就「震撼」（各 200% 伤害，冷却 5 回合），这回合不再普攻
	if unit.skill == "quake" and not battle.is_over and unit.can_skill():
		if battle.cast_quake(unit):
			await get_tree().create_timer(0.7).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 斧兵：够得着就「力劈」（130% 伤害 + 30% 眩晕，冷却 4 回合）
	if unit.skill == "heavy_cleave" and target != null and not battle.is_over \
			and unit.can_skill():
		if battle.cast_heavy_cleave(unit, target):
			await get_tree().create_timer(0.55).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 刀手：够得着就「劈砍」（120% 伤害 + 50% 流血，冷却 3 回合）
	if unit.skill == "slash" and target != null and not battle.is_over and unit.can_skill():
		if battle.cast_slash(unit, target):
			await get_tree().create_timer(0.55).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 熊：够不着就「咆哮」（下一次攻击 +30% / 30% 眩晕，冷却 3 回合）
	if unit.skill == "roar" and unit.can_skill() and not battle.is_over:
		if battle.use_roar(unit):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	# 野猪：够得着就「冲撞」（120% 伤害 + 击退一格，冷却 3 回合）
	if unit.skill == "charge" and target != null and not battle.is_over and unit.can_skill():
		if battle.use_charge(unit, target):
			await get_tree().create_timer(0.6).timeout
			if battle.is_over or battle.current != unit:
				return
			battle.end_turn()
			return

	if target != null and not battle.is_over:
		await _resolve_attack(unit, target)

	if battle.is_over or battle.current != unit:
		return
	await get_tree().create_timer(0.22).timeout
	if not battle.is_over and battle.current == unit:
		battle.end_turn()


func _ai_step(unit: Battle.UnitData) -> Vector2i:
	var foe := _enemy_of(unit)
	if foe == null:
		return Vector2i(-1, -1)
	var best := Vector2i(-1, -1)
	var reach := battle.reachable_cells(unit)
	# 远程（射程 > 1）：先找走完就能打到目标、且离目标最远的格子（站在射程边缘，别贴脸）
	if unit.attack_range > 1:
		var far := -1
		for c in reach:
			var d := battle.dist_to_unit(c, foe)
			if d <= unit.attack_range and d > far:
				far = d
				best = c
		if best.x >= 0:
			return best
	var best_cheb := 9999
	var best_manh := 9999
	for c in reach:
		var ch := battle.cheb_to_unit(c, foe)
		var mh := battle.dist_to_unit(c, foe)
		if ch < best_cheb or (ch == best_cheb and mh < best_manh):
			best_cheb = ch
			best_manh = mh
			best = c
	return best


# ---- 演出 ----

func _resolve_attack(attacker: Battle.UnitData, defender: Battle.UnitData) -> void:
	var av: UnitView = views[attacker]
	av.face_toward(defender.cell - attacker.cell)
	av.play_attack(Vector2(defender.cell - attacker.cell).normalized())
	await get_tree().create_timer(0.10).timeout
	battle.perform_attack(attacker, defender)
	await get_tree().create_timer(0.26).timeout


func _spawn_popup(at: Vector2, text: String, color: Color, size_mult := 1.0) -> void:
	var ft := FloatText.new()
	ft.text = text
	ft.color = color
	ft.size_mult = size_mult
	ft.position = at
	board.add_child(ft)


func _shake_board(strength := 5.0) -> void:
	var tw := create_tween()
	var dirs := [Vector2(strength, -0.8), Vector2(-strength, 0.8), Vector2(strength * 0.4, 0),
		Vector2(-strength * 0.3, 0), Vector2.ZERO]
	for d in dirs:
		tw.tween_property(board, "position", d, 0.035)


func _nudge() -> void:
	var tw := create_tween()
	tw.tween_property(board, "position", Vector2(4, 0), 0.04)
	tw.tween_property(board, "position", Vector2(-4, 0), 0.06)
	tw.tween_property(board, "position", Vector2.ZERO, 0.04)


func _focus_on(unit: Battle.UnitData) -> void:
	if unit == null or camera == null:
		return
	camera.follow(_view_pos(unit))


func _refresh_highlights() -> void:
	var unit := battle.current
	if unit == null:
		return
	board.reachable = battle.reachable_cells(unit)
	var cells: Array[Vector2i] = []
	for e in battle.attackable(unit):
		cells.append_array(battle.cells_of(e))
	board.targets = cells
	board.queue_redraw()


func _face_towards_enemy(unit: Battle.UnitData) -> void:
	var foe := _enemy_of(unit)
	if foe != null and views.has(unit):
		views[unit].face_toward(foe.cell - unit.cell)


func _pick_attack_target(unit: Battle.UnitData) -> Battle.UnitData:
	# 只能打范围内的目标，同样按「最近 → 血最少」
	return battle.best_target(unit, true)

func _enemy_of(unit: Battle.UnitData) -> Battle.UnitData:
	# 没有偏好：优先打最近的，距离相同则打血最少的
	return battle.best_target(unit, false)

