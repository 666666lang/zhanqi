extends Control
## 《战旗》回合制战棋 Demo 主控：
## 负责搭场景、接输入、编排演出，规则本身在 battle.gd。
## 战场放在 SubViewport 里，由 CameraRig 跟随行动单位并支持滚轮缩放；HUD 独立于摄像机。

const BOARD_VIEW := Rect2(18, 100, 1564, 782)   # 顶部两栏（46 + 54）下面放棋盘
const TOP_BAR_H := 46.0
const TREASURE_BAR_H := 54.0
const TOP_BAR_ALPHA := 0.50
const TREASURE_ICON := 40.0
const FOOT_OFFSET := Vector2(0, 18)
var _crit_popup_shown := false   # 这一击是否已经弹过暴击数字

var battle: Battle
var board: Board
var overlay: Overlay
var viewport: SubViewport
var world: Node2D
var camera: CameraRig
var views: Dictionary = {}

var player_turn := false
var busy := false

var _battle_over := false
var _battle_won := false
var _leaving := false

# ---- 全屏战场自绘 UI ----
var _logs: Array = []                 # 最近几条战报 {text, color}
var _menu_unit: Battle.UnitData = null  # 行动菜单挂在哪个单位上
var _ui: Control = null                # 画在棋盘之上的自绘 UI 层
var _menu: ActionMenu = null           # 单位旁的行动菜单
var _bars_alpha := 1.0                 # 红蓝条的整体透明度（镜头一动就收起来）
var _any_moving := false               # 是否有单位正在走位
var _menu_rects: Array = []           # [{rect, action}]
var _end_rect := Rect2()              # 结束回合按钮

var _gold_tex: Texture2D = null
var _treasure_tex: Dictionary = {}

var _bg: ImageTexture
var _glow: ImageTexture
var _vignette: ImageTexture


## 行动菜单：贴在单位旁边的竖排按钮（攻击 / 技能 / 休息），画在棋盘坐标系里。
class ActionMenu extends Node2D:
	var unit: Battle.UnitData
	var items: Array = []
	var _rects: Array = []

	func setup(p_unit: Battle.UnitData, can_attack: bool, has_skill: bool) -> void:
		unit = p_unit
		items = [["攻击", "attack", can_attack], ["技能", "skill", has_skill],
			["休息", "rest", true]]

	func _draw() -> void:
		_rects.clear()
		var bw := 104.0
		var bh := 34.0
		var box := Rect2(Vector2.ZERO, Vector2(bw, bh * items.size() + 10.0))
		Art.round_rect(self, box, 12.0, Color(Art.INK, 0.94), Color(Art.GOLD, 0.6), 1.6)
		for i in items.size():
			var r := Rect2(Vector2(0, 6.0 + bh * i), Vector2(bw, bh))
			_rects.append({"rect": r, "action": String(items[i][1])})
			var enabled := bool(items[i][2])
			var col := Art.CREAM if enabled else Color(Art.MUTED, 0.5)
			var tw := Art.measure(String(items[i][0]), 15, true)
			Art.text(self, r.position + Vector2((bw - tw) * 0.5, 8), String(items[i][0]), 15,
				col, true)

	## 命中测试：p 是棋盘坐标系里的点
	func hit_test(p: Vector2) -> String:
		for item in _rects:
			if (item["rect"] as Rect2).has_point(p - position):
				return String(item["action"])
		return ""

	func contains(p: Vector2) -> bool:
		var bw := 104.0
		var bh := 34.0
		var box := Rect2(position, Vector2(bw, bh * items.size() + 10.0))
		return box.has_point(p)


## 盖在棋盘上面的自绘 UI（子类只是把 _draw 转给主控）。
class UiLayer extends Control:
	var host: Node

	func _draw() -> void:
		if host != null:
			host.draw_battle_ui(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	battle.died.connect(_on_died)
	battle.talent_gained.connect(_on_talent_gained)
	battle.splashed.connect(_on_splashed)
	battle.roar_cast.connect(_on_roar_cast)
	battle.roar_hit.connect(_on_roar_hit)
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
	battle.guard_cast.connect(_on_guard_cast)
	battle.cleave_cast.connect(_on_cleave_cast)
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
	_log("第 %d 站 · %s" % [RunState.progress + 1, label], Art.GOLD)
	var names: Array = []
	for m in RunState.party_units():
		names.append("%s %d/%d" % [m["name"], m["hp"], m["max_hp"]])
	_log("队伍 " + "  ".join(names), Art.CREAM)
	_log("敌方 %s 速度 %d" % [label, node["spd"]], Art.MUTED)
	battle.begin()


func _process(delta: float) -> void:
	# 有单位还在走位 → 它自己的红蓝条先不画（等落地再出现）
	var moving := false
	if battle != null and board != null:
		for u in battle.units:
			if not views.has(u):
				continue
			var v: UnitView = views[u]
			if v == null or not is_instance_valid(v):
				continue
			if v.position.distance_to(board.cell_center(u.cell) + FOOT_OFFSET) > 3.0:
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
	var x := 22.0
	var y := y0 + (TREASURE_BAR_H - TREASURE_ICON) * 0.5
	for id in RunState.treasures:
		var key := String(id)
		if _treasure_tex.has(key):
			ci.draw_texture_rect(_treasure_tex[key],
				Rect2(Vector2(x, y), Vector2(TREASURE_ICON, TREASURE_ICON)), false)
		x += TREASURE_ICON + 10.0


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

	# 右下：结束回合
	_end_rect = Rect2(size.x - 208, size.y - 76, 168, 44)
	Art.round_rect(ci, _end_rect, 14.0, Color(Art.PANEL, 0.92), Color(Art.PURPLE_SOFT, 0.75), 1.6)
	var lab := "结束回合"
	var lw := Art.measure(lab, 15, true)
	Art.text(ci, _end_rect.position + Vector2((_end_rect.size.x - lw) * 0.5, 13),
		lab, 15, Art.CREAM, true)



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
	_menu.setup(unit, battle.best_target(unit, true) != null, unit.skill != "")
	# 菜单放在单位右下方，别贴着身上（免得点单位时误触「休息」）
	var menu_size := Vector2(104, 34 * 3 + 10)
	var mp := board.cell_center(unit.cell) + Vector2(40, 6)
	mp.x = clampf(mp.x, 8.0, board.span().x - menu_size.x - 8.0)
	mp.y = clampf(mp.y, 8.0, board.span().y - menu_size.y - 8.0)
	_menu.position = mp
	board.add_child(_menu)
	_refresh_hud()


func _hide_menu() -> void:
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
		"rest":
			_hide_menu()
			_do_rest(unit)


## 休息：回复 25% 的气（没有气就只是结束回合）。
func _do_rest(unit: Battle.UnitData) -> void:
	if unit.mana_max > 0:
		var add := maxi(1, roundi(float(unit.mana_max) * 0.25))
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


func _make_views() -> void:
	for u in battle.units:
		var v := UnitView.new()
		v.setup(String(u.kind), u.team, 1.0 if u.team == 0 else -1.0)
		v.promo = String(u.promo)
		v.set_hp(u.hp_ratio(), false)
		v.position = board.cell_center(u.cell) + FOOT_OFFSET
		board.add_child(v)
		views[u] = v


func _sync_vulnerable() -> void:
	for u in battle.units:
		if views.has(u):
			views[u].vuln_turns = u.vulnerable
			views[u].bleed_turns = u.bleed_turns
			views[u].berserk_turns = u.berserk_turns


func _on_round_started(n: int) -> void:
	_log("—— 第 %d 回合 ——" % n, Art.MUTED)
	_sync_vulnerable()


## 剑士天赋「毅力」：每回合结束攻击 +10%，整场战斗累积。
func _on_talent_gained(unit: Battle.UnitData, atk: int) -> void:
	_log("%s 毅力：攻击力 +10%%（攻 %d）" % [unit.display, atk], Art.GOLD)
	_vfx("buff", unit.cell, 1.0, -14.0)


## 熊的「熊抱」：60% 伤害 + 自己 +3 攻。
## 熊的「咆哮」：下一次攻击 +30% 伤害、30% 几率眩晕。
func _on_roar_cast(unit: Battle.UnitData) -> void:
	if views.has(unit):
		views[unit].play_skill()
	_vfx("roar", unit.cell, 1.0, -10.0)
	_log("%s 咆哮：下一次攻击 +50%% 伤害，30%% 几率眩晕" % unit.display, Color("e06a3a"))
	_shake_board(5.0)
	_refresh_hud()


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


## 狼骑兵的「嚎叫」：3 格内的狼 +2 攻击，持续 3 回合。
func _on_howl_cast(unit: Battle.UnitData, buffed: Array) -> void:
	if views.has(unit):
		views[unit].play_skill()
	for u in buffed:
		if views.has(u):
			var v: UnitView = views[u]
			v.play_hurt()
			_spawn_popup(v.position + Vector2(0, -64), "攻 +2", Art.GOLD)
			_vfx("power", u.cell, 1.0, -10.0)
	_log("%s 嚎叫：%d 条狼攻击 +2（持续 3 回合）" % [unit.display, buffed.size()], Art.GOLD)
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
	if views.has(defender):
		var v: UnitView = views[defender]
		# 残影留在原位
		var ghost := v.make_ghost()
		ghost.position = board.cell_center(from_cell) + FOOT_OFFSET
		ghost.z_index = 3
		ghost.modulate = Color(0.72, 0.92, 1.0, 0.72)
		board.add_child(ghost)
		var tw := create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.36)
		tw.tween_callback(ghost.queue_free)
		# 自己往后闪一格
		if to_cell != from_cell:
			v.play_move(board.cell_center(to_cell) + FOOT_OFFSET, 0.16)
		_spawn_popup(board.cell_center(to_cell) + FOOT_OFFSET + Vector2(0, -74), "闪避",
			Color("8ad8ff"))
	_log("%s 闪开了 %s 的攻击" % [defender.display, attacker.display], Color("8ad8ff"))
	_refresh_hud()

## 将军「战吼」：范围内的哥布林攻击 +20%。
func _on_warcry_cast(unit: Battle.UnitData, buffed: Array) -> void:
	if views.has(unit):
		views[unit].play_skill()
	_vfx("buff", unit.cell, 1.2)
	for u in buffed:
		if views.has(u):
			var bv: UnitView = views[u]
			_vfx("buff", u.cell, 0.9)
			_spawn_popup(bv.position + Vector2(0, -78), "攻 +20%", Art.GOLD, 1.05)
	_log("%s 战吼：%d 个哥布林攻击 +20%%（3 回合）" % [unit.display, buffed.size()],
		Color("e06a3a"))
	_shake_board(4.0)
	_refresh_hud()


## 将军「跳劈」：跳到目标身边再砸一刀。
func _on_leap_cast(unit: Battle.UnitData, target: Battle.UnitData, from_cell: Vector2i,
		to_cell: Vector2i, dmg: int) -> void:
	if views.has(unit):
		var uv: UnitView = views[unit]
		var from := board.cell_center(from_cell) + FOOT_OFFSET
		var to := board.cell_center(to_cell) + FOOT_OFFSET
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
	_vfx("smash", target.cell, 1.3)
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
		_vfx("debuff", target.cell, 1.0)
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
		_vfx("hit", target.cell, 1.0)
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


## 被撞退 / 被推走：把视图滑到新格子。
func _on_pushed(unit: Battle.UnitData, _from: Vector2i, to: Vector2i) -> void:
	if views.has(unit):
		var v: UnitView = views[unit]
		v.face_toward(Vector2(to.x - _from.x, 0))
		v.play_move(board.cell_center(to) + FOOT_OFFSET, 0.2)
	_log("%s 被撞退到 %s" % [unit.display, battle.coord_name(to)], Art.CRIMSON)
	_refresh_hud()


func _on_moved(unit: Battle.UnitData, _from: Vector2i, to: Vector2i) -> void:
	_log("%s 移动到 %s" % [unit.display, battle.coord_name(to)], Art.MUTED)
	_focus_on(unit)
	_refresh_hud()


## 用到的 PVFX Foundry 特效（grid 排布，pivot 对齐格子）。
const VFX := {
	"levelup": {"sheet": "res://assets/vfx/level_up.png", "fw": 64, "fh": 96,
		"frames": 20, "ms": 70.0, "pivot": Vector2(32, 88), "scale": 1.35},
	"hit": {"sheet": "res://assets/vfx/hit_spark.png", "fw": 64, "fh": 64,
		"frames": 8, "ms": 80.0, "pivot": Vector2(32, 32), "scale": 0.85},
	"buff": {"sheet": "res://assets/vfx/buff_arrow.png", "fw": 40, "fh": 48,
		"frames": 13, "ms": 60.0, "pivot": Vector2(20, 42), "scale": 1.0},
	"debuff": {"sheet": "res://assets/vfx/debuff_arrow.png", "fw": 44, "fh": 60,
		"frames": 13, "ms": 80.0, "pivot": Vector2(22, 47), "scale": 1.0},
	"charge": {"sheet": "res://assets/vfx/shockwave_ring.png", "fw": 120, "fh": 52,
		"frames": 16, "ms": 70.0, "pivot": Vector2(60, 30), "scale": 1.0},
	"roar": {"sheet": "res://assets/vfx/berserk.png", "fw": 56, "fh": 64,
		"frames": 16, "ms": 70.0, "pivot": Vector2(28, 61), "scale": 1.0},
	"stun": {"sheet": "res://assets/vfx/stun_stars.png", "fw": 48, "fh": 32,
		"frames": 16, "ms": 75.0, "pivot": Vector2(24, 16), "scale": 1.0},
	"bleed": {"sheet": "res://assets/vfx/bleeding.png", "fw": 40, "fh": 56,
		"frames": 20, "ms": 80.0, "pivot": Vector2(20, 49), "scale": 1.0},
	"smash": {"sheet": "res://assets/vfx/hammer_smash.png", "fw": 84, "fh": 56,
		"frames": 15, "ms": 60.0, "pivot": Vector2(44, 44), "scale": 1.0},
	"power": {"sheet": "res://assets/vfx/power_up.png", "fw": 56, "fh": 56,
		"frames": 14, "ms": 70.0, "pivot": Vector2(28, 50), "scale": 1.0},
	"rageaura": {"sheet": "res://assets/vfx/berserk.png", "fw": 56, "fh": 64,
		"frames": 16, "ms": 70.0, "pivot": Vector2(28, 61), "scale": 1.0},
}


func _vfx(name: String, cell: Vector2i, facing := 1.0, y_off := -14.0) -> void:
	var d: Dictionary = VFX.get(name, {})
	if d.is_empty():
		return
	Vfx.spawn(board, String(d["sheet"]), int(d["fw"]), int(d["fh"]), int(d["frames"]),
		float(d["ms"]), d["pivot"],
		board.cell_center(cell) + Vector2(0, y_off), float(d["scale"]), facing)


## 暴击：伤害 ×1.5，飘字金色 + 粒子特效。
func _on_crit_hit(attacker: Battle.UnitData, defender: Battle.UnitData, dmg: int) -> void:
	if views.has(defender):
		var v: UnitView = views[defender]
		_spawn_popup(v.position + Vector2(0, -92), "暴击 -%d" % dmg, Art.GOLD, 1.35)
		_crit_popup_shown = true
	Pxfx.spawn(board, "crit", board.cell_center(defender.cell) + Vector2(0, -6),
		{"z": 30, "sound": defender.team == 0})
	_shake_board(9.0)
	_log("%s 暴击！%s 受到 %d 伤害" % [attacker.display, defender.display, dmg],
		Art.GOLD)


func _on_attacked(attacker: Battle.UnitData, defender: Battle.UnitData, dmg: int) -> void:
	var dv: UnitView = views[defender]
	dv.set_hp(defender.hp_ratio())
	dv.play_hurt()
	# 暴击时 _on_crit_hit 已经弹过「暴击 -N」，这里就不再弹第二个数字
	if not _crit_popup_shown:
		var pop_col := Art.GOLD if defender.team == 1 else Art.CRIMSON
		_spawn_popup(dv.position + Vector2(0, -64), "-%d" % dmg, pop_col)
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
		var from := board.cell_center(attacker.cell) + Vector2(0, -26)
		var to := board.cell_center(defender.cell) + Vector2(0, -22)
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

	# 有角色升级 → 先播升级特效，再弹结算面板
	if won:
		var recs: Array = []
		for u in battle.units:
			if u.team == 0:
				recs.append({"index": u.party_index, "alive": u.alive})
		var ups: Array = RunState.preview_level_ups(recs)
		if not ups.is_empty():
			await _play_level_ups(ups)

	await get_tree().create_timer(0.5).timeout
	overlay.show_result(won,
		"点击继续 · 返回路线" if won else "点击返回路线 · 本次远征结束")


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
		await get_tree().create_timer(0.55).timeout
	# 全部播完再停一下，让最后一个特效放完
	await get_tree().create_timer(0.75).timeout


func _play_level_up(view: UnitView, cell: Vector2i, new_level: int) -> void:
	var fx: Node2D = load("res://scripts/level_up_fx.gd").new()
	fx.level_text = "Lv.%d" % new_level
	fx.position = view.position + Vector2(0, -30)
	board.add_child(fx)
	_vfx("levelup", cell, 1.0, 0.0)


func _on_continue_pressed() -> void:
	_leave_battle()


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
	RunState.finish_battle(_battle_won, records)
	get_tree().change_scene_to_file("res://scenes/Map.tscn")


# ---- 玩家操作 ----

func _on_cell_clicked(cell: Vector2i) -> void:
	if not player_turn or busy or battle.is_over:
		return
	var unit := battle.current
	if unit == null or unit.team != 0:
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
	# 自绘的按钮先吃点击，别让棋盘容器抢走
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var mp: Vector2 = event.position
		if _end_rect.has_point(mp):
			get_viewport().set_input_as_handled()
			_on_end_turn_pressed()
			return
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
	await v.play_move(board.cell_center(cell) + FOOT_OFFSET)
	_face_towards_enemy(unit)

	var targets := battle.attackable(unit)
	var cells: Array[Vector2i] = []
	for e in targets:
		cells.append(e.cell)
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


## 转职技能：盾兵「格挡」打身边的敌人、斧兵「力劈」劈面前 3 格。
func _on_skill_pressed() -> void:
	if not player_turn or busy or battle.is_over:
		return
	var u := battle.current
	if u == null or u.team != 0:
		return
	if u.skill == "guard":
		var target := battle.first_attackable(u)
		if target == null:
			_log("身边没有可格挡的敌人", Art.MUTED)
			return
		if battle.use_guard(u, target):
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
	elif u.skill == "cleave":
		var dir := _cleave_dir(u)
		if dir == Vector2i.ZERO:
			return
		if battle.use_cleave(u, dir):
			player_turn = false
			board.interactive = false
			board.clear_highlights()
			busy = true
			await get_tree().create_timer(0.5).timeout
			busy = false
			if battle.is_over:
				return
			battle.end_turn()


func _cleave_dir(unit: Battle.UnitData) -> Vector2i:
	var foe := _enemy_of(unit)
	if foe == null:
		return Vector2i.ZERO
	var d := foe.cell - unit.cell
	if d.x == 0 and d.y == 0:
		return Vector2i.ZERO
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))


## 盾兵「格挡」的演出。
func _on_guard_cast(unit: Battle.UnitData, target: Battle.UnitData, dmg: int,
		shield: int) -> void:
	if views.has(unit):
		views[unit].face_toward(target.cell - unit.cell)
		views[unit].play_attack(Vector2(target.cell - unit.cell).normalized())
	if views.has(target):
		var tv: UnitView = views[target]
		tv.set_hp(target.hp_ratio())
		tv.play_hurt()
	if views.has(unit):
		_spawn_popup(views[unit].position + Vector2(0, -56), "护盾 +%d" % shield, Color("6fa8ff"))
	_log("%s 格挡：%s 受到 %d 伤害，自身获得 %d 护盾" % [
		unit.display, target.display, dmg, shield], Color("6fa8ff"))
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


## 斧兵「力劈」的演出。
func _on_cleave_cast(unit: Battle.UnitData, dir: Vector2i, hits: Array) -> void:
	if views.has(unit):
		views[unit].face_toward(dir)
		views[unit].play_attack(Vector2(dir).normalized())
	for h in hits:
		var u: Battle.UnitData = h["unit"]
		if not views.has(u):
			continue
		var v: UnitView = views[u]
		v.set_hp(u.hp_ratio())
		v.play_hurt()
		_spawn_popup(v.position + Vector2(0, -56), "-%d" % int(h["damage"]), Art.CRIMSON)
	_log("%s 力劈：%d 名敌人受到伤害" % [unit.display, hits.size()], Color("f0a04a"))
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

	var target := _pick_attack_target(unit)
	if target == null:
		var step := _ai_step(unit)
		if step.x >= 0:
			battle.perform_move(unit, step)
			var v: UnitView = views[unit]
			await v.play_move(board.cell_center(step) + FOOT_OFFSET)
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

	# 狼骑兵：3 格内还有没加攻的狼 → 先「嚎叫」（+2 攻 3 回合，冷却 4 回合）
	if unit.skill2 == "howl" and unit.can_skill2() and not battle.is_over:
		var need := false
		for u in battle.units:
			if u.alive and u.team == unit.team and u.kind == "wolf" \
					and u.atk_buff_turns <= 0 and battle.chebyshev(u.cell, unit.cell) <= 3:
				need = true
		if need and battle.cast_howl(unit):
			await get_tree().create_timer(0.6).timeout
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
	var best_cheb := 9999
	var best_manh := 9999
	for c in battle.reachable_cells(unit):
		var ch := battle.chebyshev(c, foe.cell)
		var mh := battle.distance(c, foe.cell)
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
	camera.follow(board.cell_center(unit.cell) + FOOT_OFFSET)


func _refresh_highlights() -> void:
	var unit := battle.current
	if unit == null:
		return
	board.reachable = battle.reachable_cells(unit)
	var cells: Array[Vector2i] = []
	for e in battle.attackable(unit):
		cells.append(e.cell)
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

