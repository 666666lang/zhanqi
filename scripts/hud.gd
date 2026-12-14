class_name Hud
extends Control
## 右侧信息栏：回合、行动顺序、双方状态、战报、当前提示、结束回合按钮。

signal end_turn_pressed
signal skill_pressed

const PAD := 28.0
const W := 580.0
const H := 840.0
const LOG_LINES := 8
const LOG_LINE_H := 21.0
const CARD_W := W - PAD * 2.0
const CARD_H := 96.0
const BTN := Rect2(W - PAD - 170.0, 768.0, 170.0, 42.0)
const SKILL_BTN := Rect2(W - PAD - 170.0, 712.0, 170.0, 42.0)

var battle: Battle
var logs: Array = []
var subtitle_text := "BATTLE BANNER   ·   回合制战术演示"

var _t := 0.0
var _hover_btn := false
var _hover_skill := false


func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP


var _redraw_clock := 0.0


func _process(delta: float) -> void:
	_t += delta
	# 每帧重绘整块 HUD 太贵：脉冲动画降到 10Hz 刷新
	_redraw_clock += delta
	if _redraw_clock >= 0.1:
		_redraw_clock = 0.0
		queue_redraw()


func push_log(text: String, color: Color = Art.CREAM) -> void:
	logs.append({"text": text, "color": color})
	while logs.size() > LOG_LINES:
		logs.pop_front()


func refresh() -> void:
	queue_redraw()


func _skill_unit() -> Battle.UnitData:
	if battle == null or battle.is_over or battle.current == null:
		return null
	var u := battle.current
	if u.team != 0 or not u.alive or u.skill == "":
		return null
	return u


func _can_use_skill() -> bool:
	var u := _skill_unit()
	return u != null and u.mana >= u.skill_cost


func _skill_text() -> String:
	var u := _skill_unit()
	if u == null:
		return ""
	if u.skill == "fortify":
		return "叠甲　%d 气" % u.skill_cost
	if u.skill == "whirlwind":
		return "旋风斩　%d 气" % u.skill_cost
	if u.skill == "rapid":
		return "速射　%d 气" % u.skill_cost
	if u.skill == "aim":
		return "瞄准　%d 气" % u.skill_cost
	return ""


func _can_end_turn() -> bool:
	return battle != null and not battle.is_over and battle.current != null \
		and battle.current.team == 0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := BTN.has_point(event.position)
		if h != _hover_btn:
			_hover_btn = h
			queue_redraw()
		var hs := _can_use_skill() and SKILL_BTN.has_point(event.position)
		if hs != _hover_skill:
			_hover_skill = hs
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _can_use_skill() and SKILL_BTN.has_point(event.position):
			skill_pressed.emit()
			accept_event()
		elif BTN.has_point(event.position) and _can_end_turn():
			end_turn_pressed.emit()
			accept_event()


func _phase_text() -> String:
	if battle == null:
		return ""
	if battle.is_over:
		return "战斗结束"
	if battle.current == null:
		return ""
	if battle.current.team == 0:
		return "等待指令"
	return "%s 行动中" % battle.current.display


func _hint_text() -> String:
	if battle == null:
		return ""
	if battle.is_over:
		return "战斗结束 · 按 R 重新开始"
	if battle.current == null:
		return ""
	if battle.current.team == 1:
		return "%s 正在行动…" % battle.current.display
	if battle.moved_this_turn:
		return "已移动 · 点红色敌人攻击，或结束回合"
	return "点金色格移动（最远 3 格），或点红色敌人攻击"


func _draw() -> void:
	if battle == null:
		return

	# 面板
	Art.round_rect(self, Rect2(0, 0, W, H), 22.0, Color(Art.PANEL, 0.96))
	Art.round_rect(self, Rect2(0.75, 0.75, W - 1.5, H - 1.5), 22.0, Color(0, 0, 0, 0),
		Art.PANEL_EDGE, 1.5)
	Art.round_rect(self, Rect2(PAD, 18, W - PAD * 2.0, 1.0), 0.5, Color(1, 1, 1, 0.05))

	# 标题
	Art.text(self, Vector2(PAD, 20), "战  旗", 40, Art.CREAM, true)
	Art.text(self, Vector2(PAD, 72), subtitle_text, 12, Art.MUTED)
	Art.text(self, Vector2(W - PAD - 210.0, 22), "第 %d 回合" % battle.round_no, 18,
		Art.GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, 210.0)
	var phase_col := Art.PURPLE_SOFT if not battle.is_over else Art.MUTED
	Art.text(self, Vector2(W - PAD - 210.0, 52), _phase_text(), 12, phase_col, false,
		HORIZONTAL_ALIGNMENT_RIGHT, 210.0)

	_divider(98.0)

	# 行动顺序（按速度降序，第一格就是本回合先动的人）
	_section(108.0, "行动顺序")
	var order: Array = battle.units.duplicate()
	order.sort_custom(func(a, b) -> bool: return a.spd > b.spd)
	var gap := 10.0
	var chip_w := (CARD_W - gap * float(order.size() - 1)) / float(maxi(1, order.size()))
	for i in order.size():
		var u = order[i]
		var active: bool = battle.current == u and not battle.is_over
		_draw_chip(u, Rect2(PAD + i * (chip_w + gap), 128.0, chip_w, 50.0), active)

	_divider(196.0)

	# 单位状态（1~3 个单位自适应高度）
	_section(206.0, "单位状态")
	var units: Array = battle.units
	var n := units.size()
	var card_gap := 8.0
	var card_h := minf(96.0, (436.0 - 226.0 - card_gap * float(n - 1)) / float(maxi(1, n)))
	for i in n:
		var u = units[i]
		var active: bool = battle.current == u and not battle.is_over
		_draw_card(u, Rect2(PAD, 226.0 + i * (card_h + card_gap), CARD_W, card_h), active)

	_divider(444.0)

	# 战报
	_section(454.0, "战报")
	var start := 478.0
	for j in logs.size():
		var entry: Dictionary = logs[j]
		var fade := 0.42 + 0.58 * float(j + 1) / float(maxi(1, logs.size()))
		var col: Color = entry["color"]
		Art.text(self, Vector2(PAD, start + j * LOG_LINE_H), "· " + String(entry["text"]),
			12, Color(col, fade))

	_divider(662.0)

	# 当前提示
	Art.round_rect(self, Rect2(PAD, 672.0, CARD_W, 84.0), 14.0, Color(Art.PANEL_HI, 0.9),
		Color(Art.PANEL_EDGE, 0.9), 1.0)
	Art.round_rect(self, Rect2(PAD + 14.0, 686.0, 3.0, 12.0), 1.5, Art.PURPLE)
	Art.text(self, Vector2(PAD + 26.0, 684.0), "提示", 12, Art.MUTED, true)
	Art.text(self, Vector2(PAD + 14.0, 706.0), _hint_text(), 12,
		Art.CREAM if not battle.is_over else Art.GOLD)
	Art.text(self, Vector2(PAD + 14.0, 730.0),
		"左键 移动/攻击   右键/空格 待机   滚轮 缩放   R 重开", 11, Color(Art.MUTED, 0.75))

	# 技能 + 结束回合
	_draw_skill_button()
	_draw_button()


func _divider(y: float) -> void:
	Art.round_rect(self, Rect2(PAD, y, CARD_W, 1.0), 0.5, Color(1, 1, 1, 0.06))


func _section(y: float, label: String) -> void:
	Art.round_rect(self, Rect2(PAD, y + 2.0, 3.0, 12.0), 1.5, Art.PURPLE)
	Art.text(self, Vector2(PAD + 11.0, y), label, 13, Art.MUTED, true)


func _draw_chip(u: Battle.UnitData, rect: Rect2, active: bool) -> void:
	var dead := not u.alive
	var fill := Art.PANEL_HI
	if active:
		fill = fill.lerp(Art.PURPLE_DEEP, 0.55)
	elif dead:
		fill = Art.PANEL
	Art.round_rect(self, rect, 13.0, fill)
	if active:
		var glow := 0.35 + 0.25 * sin(_t * 3.0)
		Art.round_rect(self, rect.grow(3.0), 16.0, Color(0, 0, 0, 0),
			Color(Art.PURPLE, glow), 3.0)
	Art.round_rect(self, rect, 13.0, Color(0, 0, 0, 0),
		Art.PURPLE_SOFT if active else Art.PANEL_EDGE, 2.0 if active else 1.0)

	# 左侧阵营条
	Art.round_rect(self, Rect2(rect.position + Vector2(11, 13), Vector2(4, rect.size.y - 26)),
		2.0, Color(u_team_color(u), 0.85 if not dead else 0.35))

	var name_col := Art.CREAM if not dead else Color(Art.MUTED, 0.7)
	# 单位多的时候（关底 8 个）格子很窄：缩小字号并截断名字
	var narrow := rect.size.x < 92.0
	var name_size := 11 if narrow else 17
	var nm := u.display
	var avail := rect.size.x - (26.0 if narrow else 34.0)
	while nm.length() > 1 and Art.measure(nm, name_size) > avail:
		nm = nm.substr(0, nm.length() - 1)
	Art.text(self, rect.position + Vector2(18.0 if narrow else 24.0, 15.0 if narrow else 11.0),
		nm, name_size, name_col, true)
	Art.text(self, rect.position + Vector2(18.0 if narrow else 24.0, 32.0),
		"速 %d" % u.spd_now() if narrow else "速度 %d" % u.spd_now(), 9 if narrow else 11, Art.MUTED)
	if not narrow:
		if dead:
			Art.text(self, rect.position + Vector2(rect.size.x - 12.0 - 50.0, 32), "已阵亡", 11,
				Color(Art.CRIMSON, 0.85), true, HORIZONTAL_ALIGNMENT_RIGHT, 50.0)
		elif active:
			Art.text(self, rect.position + Vector2(rect.size.x - 12.0 - 50.0, 32), "行动中", 11,
				Art.PURPLE_SOFT, true, HORIZONTAL_ALIGNMENT_RIGHT, 50.0)


func _draw_card(u: Battle.UnitData, rect: Rect2, active: bool) -> void:
	if rect.size.y < 56.0:
		_draw_card_row(u, rect, active)
		return
	var dead := not u.alive
	var compact := rect.size.y < 80.0
	var fill := Art.PANEL_HI
	if active:
		fill = fill.lerp(Art.PURPLE_DEEP, 0.35)
	elif dead:
		fill = Color(Art.PANEL, 0.85)
	Art.round_rect(self, rect, 15.0, fill)
	Art.round_rect(self, rect, 15.0, Color(0, 0, 0, 0),
		Art.PURPLE_SOFT if active else Art.PANEL_EDGE, 2.0 if active else 1.0)
	if active:
		var glow := 0.22 + 0.18 * sin(_t * 3.0)
		Art.round_rect(self, rect.grow(3.0), 17.0, Color(0, 0, 0, 0),
			Color(Art.PURPLE, glow), 3.0)
		Art.round_rect(self, Rect2(rect.position, Vector2(4, rect.size.y)), 2.0, Art.PURPLE)

	var name_y := 8.0 if compact else 13.0
	var bar_y := 26.0 if compact else 46.0
	var stat_y := 42.0 if compact else 66.0
	var name_size := 16 if compact else 19

	var name_col := Art.CREAM if not dead else Color(Art.MUTED, 0.75)
	Art.text(self, rect.position + Vector2(18, name_y), u.display, name_size, name_col, true)
	Art.text(self, rect.position + Vector2(18 + 78, name_y + 3), "我方" if u.team == 0 else "敌方",
		10 if compact else 11, Color(u_team_color(u), 0.9))
	Art.text(self, rect.position + Vector2(rect.size.x - 18 - 100, name_y + 1),
		"%d / %d" % [u.hp, u.max_hp], 12 if compact else 13,
		Art.CREAM if not dead else Art.MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT, 100.0)

	Art.hp_bar(self, Rect2(rect.position + Vector2(18, bar_y),
		Vector2(rect.size.x - 36, 9 if compact else 10)), u.hp_ratio(), u_team_color(u))

	var stat_size := 10 if compact else 12
	if dead:
		Art.text(self, rect.position + Vector2(18, stat_y), "已阵亡", stat_size, Art.CRIMSON, true)
	else:
		var stat_text := "攻 %d    速 %d    移 %d    暴 %d%%" % [u.atk_now(), u.spd_now(), u.move_now(), u.crit]
		if u.damage_reduce > 0:
			stat_text += "    减伤 %d%%" % u.damage_reduce
		if u.attack_range > 1:
			stat_text += "    射 %d" % u.attack_range
		if u.mana_max > 0:
			stat_text += "    气 %d/%d" % [u.mana, u.mana_max]
		if u.shield > 0:
			stat_text += "    盾 %d" % u.shield
		if u.talent == "perseverance":
			stat_text += "    毅力"
			if u.atk_mult > 1.0:
				stat_text += " +%d%%" % int(roundf((u.atk_mult - 1.0) * 100.0))
		elif u.talent == "longshot":
			stat_text += "    远射"
		elif u.talent == "splash":
			stat_text += "    溅射"
		if u.skill == "axe_throw":
			stat_text += "    飞斧"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill == "defend":
			stat_text += "    防御"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill == "berserk":
			stat_text += "    狂暴"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
			elif u.berserk_turns > 0:
				stat_text += " %d回合" % u.berserk_turns
		if u.skill2 == "howl":
			stat_text += "    嚎叫"
			if u.skill2_cd > 0:
				stat_text += " CD%d" % u.skill2_cd
		if u.skill == "heavy_cleave":
			stat_text += "    力劈"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill == "slash":
			stat_text += "    劈砍"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill == "rend":
			stat_text += "    撕裂"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill == "roar":
			stat_text += "    咆哮"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
			elif u.roar_ready:
				stat_text += " 就绪"
		if u.skill == "charge":
			stat_text += "    冲撞"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill == "quake":
			stat_text += "    震撼"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.skill2 == "fossil":
			stat_text += "    化石"
			if u.skill2_cd > 0:
				stat_text += " CD%d" % u.skill2_cd
		if u.skill3 == "moss":
			stat_text += "    苔藓"
			if u.skill3_cd > 0:
				stat_text += " CD%d" % u.skill3_cd
		if u.skill == "flee":
			stat_text += "    飞走"
			if u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
			elif u.flee_turns > 0:
				stat_text += " %d回合" % u.flee_turns
		if u.skill4 == "tiger_roar":
			stat_text += "    虎啸"
			if u.skill4_cd > 0:
				stat_text += " CD%d" % u.skill4_cd
			elif u.tiger_roar_turns > 0:
				stat_text += " %d回合" % u.tiger_roar_turns
		if u.skill == "stun":
			stat_text += "    眩晕斩"
			if u.stun_cd > 0:
				stat_text += " CD%d" % u.stun_cd
			elif u.skill_cd > 0:
				stat_text += " CD%d" % u.skill_cd
		if u.stunned:
			stat_text += "    眩晕"
		if u.bleed_turns > 0:
			stat_text += "    流血%d" % u.bleed_turns
		if u.vulnerable > 0:
			stat_text += "    易伤%d" % u.vulnerable
		if u.team == 0:
			stat_text += "    Lv.%d" % u.level
		Art.text(self, rect.position + Vector2(18, stat_y), stat_text, stat_size, Art.MUTED)


func _draw_card_row(u: Battle.UnitData, rect: Rect2, active: bool) -> void:
	var dead := not u.alive
	var fill := Art.PANEL_HI
	if active:
		fill = fill.lerp(Art.PURPLE_DEEP, 0.35)
	elif dead:
		fill = Color(Art.PANEL, 0.85)
	Art.round_rect(self, rect, 9.0, fill)
	Art.round_rect(self, rect, 9.0, Color(0, 0, 0, 0),
		Art.PURPLE_SOFT if active else Art.PANEL_EDGE, 2.0 if active else 1.0)
	if active:
		Art.round_rect(self, Rect2(rect.position, Vector2(3, rect.size.y)), 1.5, Art.PURPLE)

	var name_col := Art.CREAM if not dead else Color(Art.MUTED, 0.75)
	var mid := rect.size.y * 0.5
	Art.text(self, rect.position + Vector2(14, mid - 8), u.display, 12, name_col, true)
	Art.hp_bar(self, Rect2(rect.position + Vector2(76, mid - 4),
		Vector2(rect.size.x - 76 - 66, 8)), u.hp_ratio(), u_team_color(u))
	Art.text(self, rect.position + Vector2(rect.size.x - 14 - 60, mid - 7),
		"%d/%d" % [u.hp, u.max_hp], 10, Art.CREAM if not dead else Art.MUTED,
		false, HORIZONTAL_ALIGNMENT_RIGHT, 60.0)


func _draw_skill_button() -> void:
	if _skill_unit() == null:
		return
	var on := _can_use_skill()
	var fill := Art.PANEL_HI
	var edge := Art.PANEL_EDGE
	var col := Color(Art.MUTED, 0.6)
	if on:
		fill = Color(0.16, 0.26, 0.45).lerp(Color(0.25, 0.45, 0.85), 0.35)
		edge = Color("6fa8ff")
		col = Art.CREAM
		if _hover_skill:
			fill = fill.lightened(0.12)
			edge = Art.CREAM
	Art.round_rect(self, SKILL_BTN, 11.0, fill, edge, 1.5)
	Art.text(self, Vector2(SKILL_BTN.position.x, SKILL_BTN.position.y + 12),
		_skill_text(), 13, col, true, HORIZONTAL_ALIGNMENT_CENTER, SKILL_BTN.size.x)
	var u := _skill_unit()
	Art.text(self, Vector2(SKILL_BTN.position.x, SKILL_BTN.position.y + 27),
		"气 %d / %d" % [u.mana, u.mana_max], 9, Color(Art.MUTED, 0.8),
		false, HORIZONTAL_ALIGNMENT_CENTER, SKILL_BTN.size.x)


func _draw_button() -> void:
	var on := _can_end_turn()
	var fill := Art.PANEL_HI
	var edge := Art.PANEL_EDGE
	var col := Art.MUTED
	if on:
		fill = Art.PURPLE_DEEP.lerp(Art.PURPLE, 0.25)
		edge = Art.PURPLE_SOFT
		col = Art.CREAM
		if _hover_btn:
			fill = fill.lightened(0.12)
			edge = Art.CREAM
	Art.round_rect(self, BTN, 11.0, fill, edge, 1.5)
	Art.text(self, Vector2(BTN.position.x, BTN.position.y + 12),
		"结束回合", 13, col, true, HORIZONTAL_ALIGNMENT_CENTER, BTN.size.x)


func u_team_color(u: Battle.UnitData) -> Color:
	return Art.TEAM_ALLY if u.team == 0 else Art.TEAM_ENEMY
