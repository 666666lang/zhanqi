extends Control
## 远征路线：横版从左到右的 15 个站点（战斗 / 酒馆），点击发光站点进入。
## 远征路线：一条向右的 16 个站点（战斗 / 酒馆 / 事件 / 宝箱），点击站点进入。

const W := 1600.0
const H := 900.0
const ROUTE_Y := 466.0
const MARGIN_X := 92.0
const WAVE := 34.0
const MAP_BG_PATH := "res://assets/ui/map_bg.png"
const EVENT_MARK_PATH := "res://assets/ui/event_mark.png"
const TAVERN_MARK_PATH := "res://assets/ui/tavern_mark.png"
const TOP_BAR_H := 46.0          # 顶部第一栏：金币
const TREASURE_BAR_H := 58.0     # 顶部第二栏：宝物
const TOP_BAR_ALPHA := 0.50      # 宝物栏遮罩透明度（无底色）
const TREASURE_ICON := 42.0      # 宝物图标尺寸（比之前大，无边框）
var _bg_map: Texture2D = null
var _gold_tex: Texture2D = null
var _event_tex: Texture2D = null
var _tavern_tex: Texture2D = null
var _treasure_tex: Dictionary = {}
const NODE_R := 24.0
const BOSS_R := 31.0

var _t := 0.0
var _redraw_clock := 0.0
var _hover_node := -1
var _tavern_open := false
var _shop_open := false
var _event_open := false
var _chest_open := false
var _chest_stage := 0
var _chest_reward := ""
var _journal_open := false
var _journal_stage := 0
var _tavern_mode := "main"        # main / recruit
var _candidates: Array = []
var _embers: Array = []
var _trees: Array = []
var _halo: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if RunState.nodes.is_empty():
		RunState.reset()
	_make_embers()
	_make_halo()
	_make_trees()

	# 地图背景：羊皮纸
	if ResourceLoader.exists(MAP_BG_PATH):
		_bg_map = load(MAP_BG_PATH)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(RunState.GOLD_ICON):
		_gold_tex = load(RunState.GOLD_ICON)
	if ResourceLoader.exists(EVENT_MARK_PATH):
		_event_tex = load(EVENT_MARK_PATH)
	if ResourceLoader.exists(TAVERN_MARK_PATH):
		_tavern_tex = load(TAVERN_MARK_PATH)
	_refresh_treasure_texs()


## 缓存已获得宝物的图标贴图（画的时候直接用，不带边框）。
func _refresh_treasure_texs() -> void:
	for id in RunState.treasures:
		var key := String(id)
		if _treasure_tex.has(key):
			continue
		var path := String(RunState.TREASURES.get(key, {}).get("icon", ""))
		if path != "" and ResourceLoader.exists(path):
			_treasure_tex[key] = load(path)

func _make_halo() -> void:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5).length() * 2.0
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.2)))
	_halo = ImageTexture.create_from_image(img)


func _make_embers() -> void:
	_embers.clear()
	for i in 44:
		_embers.append({
			"p": Vector2(randf() * W, randf() * H),
			"v": Vector2(5.0 + randf() * 9.0, -3.0 - randf() * 6.0),
			"r": 0.8 + randf() * 1.6,
			"a": 0.08 + randf() * 0.22,
		})


func _process(delta: float) -> void:
	_t += delta
	for e in _embers:
		var p: Vector2 = e["p"] + e["v"] * delta
		if p.x > W + 20.0:
			p.x = -20.0
		if p.y < -20.0:
			p.y = H + 20.0
		e["p"] = p
	# 整张地图（森林、路径、节点）重画很贵：动画降到 30Hz
	_redraw_clock += delta
	if _redraw_clock >= 0.033:
		_redraw_clock = 0.0
		queue_redraw()


# ---- 布局 ----

func _node_pos(i: int) -> Vector2:
	var step := (W - MARGIN_X * 2.0) / float(RunState.NODE_COUNT - 1)
	return Vector2(MARGIN_X + i * step, ROUTE_Y + sin(i * 0.85) * WAVE)


func _node_radius(i: int) -> float:
	return BOSS_R if RunState.nodes[i]["boss"] else NODE_R


func _is_tavern(i: int) -> bool:
	return String(RunState.nodes[i]["type"]) == "tavern"


func _event_panel_rect() -> Rect2:
	return Rect2(520, 292, 560, 280)


func _chest_panel_rect() -> Rect2:
	return Rect2(520, 292, 560, 280)


func _chest_btn_rect() -> Rect2:
	return Rect2(680, 496, 240, 58)


func _draw_chest_icon(c: Vector2) -> void:
	var wood := Color("8a5a33")
	var wood_hi := Color("a9743f")
	var gold := Color("f0c060")
	var ink := Art.INK
	Art.round_rect(self, Rect2(c + Vector2(-46, -12), Vector2(92, 46)), 7.0, wood, ink, 2.6)
	Art.round_rect(self, Rect2(c + Vector2(-48, -36), Vector2(96, 28)), 9.0, wood_hi, ink, 2.6)
	Art.round_rect(self, Rect2(c + Vector2(-8, -12), Vector2(16, 20)), 3.0, gold, ink, 2.0)
	Art.circle(self, c + Vector2(0, -2), 2.6, ink, 0.0)
	Art.limb(self, c + Vector2(-40, -8), c + Vector2(40, -8), 2.0,
		Color(1, 0.92, 0.55, 0.5), 0.0)
	Art.circle(self, c + Vector2(0, -44), 3.4, Color(1, 0.95, 0.65, 0.85), 0.0)


func _draw_gem_icon(c: Vector2) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0, -20), c + Vector2(14, -4), c + Vector2(0, 22), c + Vector2(-14, -4),
	])
	draw_colored_polygon(pts, Color("c0304a"))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Art.INK, 2.4, true)
	draw_polyline(PackedVector2Array([c + Vector2(-14, -4), c + Vector2(14, -4)]), Art.INK, 1.4, true)
	Art.poly(self, PackedVector2Array([
		c + Vector2(0, -20), c + Vector2(10, -6), c + Vector2(0, 4), c + Vector2(-6, -6),
	]), Color(1, 1, 1, 0.22))
	Art.circle(self, c + Vector2(-5, -8), 2.0, Color(1, 1, 1, 0.65), 0.0)


func _draw_chest_panel() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.55))
	var p := _chest_panel_rect()
	Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.98), Color("f0c060"), 2.0)
	Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color("f0c060", 0.15), 1.0)

	if _chest_stage == 0:
		Art.text(self, Vector2(p.position.x, p.position.y + 20), "宝  箱", 30, Color("f0c060"),
			true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		Art.text(self, Vector2(p.position.x, p.position.y + 58),
			"箱盖上落着灰，缝隙里透出一点光。", 12, Art.MUTED, false,
			HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		_draw_chest_icon(Vector2(p.position.x + p.size.x * 0.5, p.position.y + 152))
		_draw_panel_button(_chest_btn_rect(), "打开", true)
	else:
		Art.text(self, Vector2(p.position.x, p.position.y + 20), "获得宝物", 30, Color("f0c060"),
			true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		if _chest_reward.is_empty():
			Art.text(self, Vector2(p.position.x, p.position.y + 88), "空 箱 子", 24, Art.MUTED,
				true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
			Art.text(self, Vector2(p.position.x, p.position.y + 136),
				"宝物都已经在你的行囊里了。", 12, Art.MUTED, false,
				HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		else:
			var info: Dictionary = RunState.TREASURES[_chest_reward]
			_draw_gem_icon(Vector2(p.position.x + p.size.x * 0.5, p.position.y + 92))
			Art.text(self, Vector2(p.position.x, p.position.y + 136), String(info["name"]),
				22, Color(String(info["color"])), true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
			Art.text(self, Vector2(p.position.x, p.position.y + 168), String(info["desc"]),
				12, Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		_draw_panel_button(_chest_btn_rect(), "收下", true)


func _camp_heal_rect() -> Rect2:
	return Rect2(560, 452, 220, 64)


func _camp_hp_rect() -> Rect2:
	return Rect2(820, 452, 220, 64)


func _is_event(i: int) -> bool:
	return String(RunState.nodes[i]["type"]) == "event"


func _is_journal(i: int) -> bool:
	return _is_event(i) and String(RunState.nodes[i].get("kind", "")) == "journal"


func _is_elite(i: int) -> bool:
	return bool(RunState.nodes[i].get("elite", false))


func _is_chest(i: int) -> bool:
	return String(RunState.nodes[i]["type"]) == "chest"


func _is_shop(i: int) -> bool:
	return String(RunState.nodes[i]["type"]) == "shop"


func _node_at(p: Vector2) -> int:
	for i in RunState.NODE_COUNT:
		if p.distance_to(_node_pos(i)) <= _node_radius(i) + 8.0:
			return i
	return -1


func _reset_rect() -> Rect2:
	return Rect2(1436, 856, 116, 22)


func _panel_rect() -> Rect2:
	return Rect2(520, 282, 560, 300)


func _recruit_rect() -> Rect2:
	return Rect2(_panel_rect().position + Vector2(115, 208), Vector2(150, 44))


func _leave_rect() -> Rect2:
	return Rect2(_panel_rect().position + Vector2(295, 208), Vector2(150, 44))


func _back_rect() -> Rect2:
	return Rect2(_panel_rect().position + Vector2(40, 208), Vector2(150, 44))


func _cand_rect(i: int) -> Rect2:
	return Rect2(_panel_rect().position + Vector2(40 + i * 176, 80), Vector2(152, 118))


func _pick_rect(i: int) -> Rect2:
	var c := _cand_rect(i)
	return Rect2(c.position + Vector2(16, 82), Vector2(120, 30))


# ---- 交互 ----

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover_node = _node_at(event.position)
		var over := false
		if RunState.pending_promotion >= 0:
			over = _promo_shield_rect().has_point(event.position) \
				or _promo_axe_rect().has_point(event.position)
		elif _journal_open:
			over = _journal_btn_rect().has_point(event.position)
		elif _chest_open:
			over = _chest_btn_rect().has_point(event.position)
		elif _event_open:
			over = _camp_heal_rect().has_point(event.position) \
				or _camp_hp_rect().has_point(event.position)
		elif _shop_open:
			over = _shop_leave_rect().has_point(event.position)
			for i in RunState.shop_stock.size():
				if _shop_buy_rect(i).has_point(event.position):
					over = true
		elif _tavern_open:
			if _tavern_mode == "recruit":
				over = _back_rect().has_point(event.position)
				if not RunState.party_full():
					for i in _candidates.size():
						over = over or _pick_rect(i).has_point(event.position)
			else:
				over = _leave_rect().has_point(event.position)
				over = over or (_recruit_rect().has_point(event.position) and not RunState.party_full())
		else:
			over = RunState.failed or RunState.is_complete()
			over = over or (_hover_node == RunState.progress and not RunState.is_complete())
			over = over or _reset_rect().has_point(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over else Control.CURSOR_ARROW

	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if RunState.pending_promotion >= 0:
			_promo_click(event.position)
			return
		if _journal_open:
			_journal_click(event.position)
			return
		if _chest_open:
			_chest_click(event.position)
			return
		if _event_open:
			_event_click(event.position)
			return
		if _shop_open:
			_shop_click(event.position)
			return
		if _tavern_open:
			_tavern_click(event.position)
			return

		if RunState.failed or RunState.is_complete():
			RunState.reset()
			_hover_node = -1
		elif _reset_rect().has_point(event.position):
			RunState.reset()
			_hover_node = -1
		elif _node_at(event.position) == RunState.progress:
			_activate_current()


# ---- 商店 ----

func _shop_panel_rect() -> Rect2:
	return Rect2(300, 110, 1000, 640)


func _shop_card_rect(i: int) -> Rect2:
	var p := _shop_panel_rect()
	var col := i % 3
	var row := i / 3
	return Rect2(p.position + Vector2(28 + col * 316, 92 + row * 232), Vector2(300, 216))


func _shop_buy_rect(i: int) -> Rect2:
	var c := _shop_card_rect(i)
	return Rect2(c.position + Vector2(14, 168), Vector2(130, 34))


func _shop_leave_rect() -> Rect2:
	var p := _shop_panel_rect()
	return Rect2(p.position + Vector2(410, 578), Vector2(180, 44))


func _shop_click(pos: Vector2) -> void:
	if _shop_leave_rect().has_point(pos):
		RunState.leave_shop()
		_shop_open = false
		return
	for i in RunState.shop_stock.size():
		if _shop_buy_rect(i).has_point(pos):
			RunState.shop_buy(String(RunState.shop_stock[i]))
			queue_redraw()
			return


func _draw_shop_panel() -> void:
	# 保持原有布局，只增加层次、分隔线和更明确的标题区。
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.62))
	var p := _shop_panel_rect()
	Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.99), Color(Art.GOLD, 0.9), 2.0)
	Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color(Art.PURPLE_SOFT, 0.18), 1.0)

	Art.text(self, Vector2(p.position.x, p.position.y + 16), "旅 途 商 店", 30, Art.GOLD, true,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	Art.text(self, Vector2(p.position.x, p.position.y + 53),
		"每件 %d 金币  ·  每件只能买一次" % RunState.SHOP_PRICE, 12, Art.MUTED, false,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	Art.limb(self, Vector2(p.position.x + 34, p.position.y + 78),
		Vector2(p.end.x - 34, p.position.y + 78), 1.0, Color(Art.GOLD, 0.3), 0.0)

	# 右上角金币钱包
	Art.round_rect(self, Rect2(p.position.x + p.size.x - 268, p.position.y + 14,
		220, 42), 11.0, Color(Art.INK, 0.45), Color(Art.GOLD, 0.35), 1.0)
	Art.treasure_icon(self, Vector2(p.position.x + p.size.x - 245, p.position.y + 35),
		Art.GOLD, RunState.GOLD_ICON)
	Art.text(self, Vector2(p.position.x + p.size.x - 220, p.position.y + 20),
		"金币", 10, Art.MUTED, false)
	Art.text(self, Vector2(p.position.x + p.size.x - 180, p.position.y + 18),
		"%d" % RunState.gold, 17, Art.GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, 120.0)

	for i in RunState.shop_stock.size():
		_draw_shop_card(i)

	_draw_panel_button(_shop_leave_rect(), "离开", false)


func _draw_shop_card(i: int) -> void:
	var id := String(RunState.shop_stock[i])
	var info: Dictionary = RunState.TREASURES.get(id, {})
	var c := _shop_card_rect(i)
	var bought := RunState.shop_bought.has(id) or RunState.has_treasure(id)
	var afford := RunState.gold >= RunState.SHOP_PRICE
	var accent := Color(String(info.get("color", "f06a80")))
	var card_fill := Color("211b31") if not bought else Color("181523")
	Art.round_rect(self, c, 14.0, card_fill, Color(Art.PANEL_EDGE, 0.95), 1.5)
	Art.round_rect(self, Rect2(c.position, Vector2(c.size.x, 5)), 3.0,
		Color(accent, 0.75 if not bought else 0.22))
	Art.round_rect(self, c.grow(-7.0), 10.0, Color(0, 0, 0, 0),
		Color(accent, 0.16 if not bought else 0.07), 1.0)

	# 图标底座：仅替换卡片中的图标区域，不改变点击布局。
	var icon_box := Rect2(c.position + Vector2(14, 16), Vector2(52, 52))
	Art.round_rect(self, icon_box, 12.0, Color(accent, 0.12), Color(accent, 0.45), 1.0)
	Art.treasure_icon(self, icon_box.position + Vector2(26, 26), accent,
		String(info.get("icon", "")))
	Art.text(self, c.position + Vector2(78, 18), String(info.get("name", id)), 16,
		Art.CREAM if not bought else Color(Art.MUTED, 0.7), true)
	var desc := String(info.get("desc", ""))
	var lines := _wrap_text(desc, 15)
	for k in mini(2, lines.size()):
		Art.text(self, c.position + Vector2(78, 43 + k * 15), String(lines[k]), 10,
			Color(Art.MUTED, 0.95 if not bought else 0.58))
	Art.round_rect(self, Rect2(c.position + Vector2(14, 132), Vector2(112, 25)), 8.0,
		Color(Art.INK, 0.45), Color(Art.GOLD, 0.25), 1.0)
	Art.text(self, c.position + Vector2(24, 137), "%d 金币" % RunState.SHOP_PRICE, 11,
		Art.GOLD if not bought else Color(Art.MUTED, 0.6), true)

	var b := _shop_buy_rect(i)
	if bought:
		_draw_panel_button(b, "已购买", false, true)
	elif not afford:
		_draw_panel_button(b, "金币不足", false, true)
	else:
		_draw_panel_button(b, "购买", true)


## 简易按字宽折行（中文按 1 个字算）。
func _wrap_text(text: String, per_line: int) -> Array:
	var out: Array = []
	var line := ""
	for ch in text:
		line += String(ch)
		if line.length() >= per_line:
			out.append(line)
			line = ""
	if line != "":
		out.append(line)
	return out


func _tavern_click(pos: Vector2) -> void:
	if _tavern_mode == "recruit":
		if _back_rect().has_point(pos):
			_tavern_mode = "main"
			return
		if RunState.party_full():
			return
		for i in _candidates.size():
			if _pick_rect(i).has_point(pos):
				RunState.recruit(String(_candidates[i]))
				_tavern_open = false
				_tavern_mode = "main"
				return
		return

	if _recruit_rect().has_point(pos) and RunState.can_recruit():
		_candidates = RunState.recruit_candidates()
		_tavern_mode = "recruit"
	elif _leave_rect().has_point(pos):
		RunState.leave_tavern()
		_tavern_open = false


func _event_click(pos: Vector2) -> void:
	if _camp_heal_rect().has_point(pos):
		RunState.finish_event("heal")
		_event_open = false
	elif _camp_hp_rect().has_point(pos):
		RunState.finish_event("max_hp")
		_event_open = false


func _chest_click(pos: Vector2) -> void:
	if not _chest_btn_rect().has_point(pos):
		return
	if _chest_stage == 0:
		_chest_reward = RunState.finish_event("chest")
		_chest_stage = 1
	else:
		_chest_open = false
		_chest_stage = 0
		_chest_reward = ""


func _promo_panel_rect() -> Rect2:
	return Rect2(460, 250, 680, 380)


func _promo_shield_rect() -> Rect2:
	return Rect2(500, 352, 280, 210)


func _promo_axe_rect() -> Rect2:
	return Rect2(820, 352, 280, 210)


func _promo_options() -> Array:
	var idx := RunState.pending_promotion
	if idx < 0 or idx >= RunState.party.size():
		return []
	if String(RunState.party[idx]["job"]) == "archer":
		return [
			{"kind": "crossbow", "name": "弩 兵", "skill": "速射",
				"desc": "射程内最近的 2 个敌人各 100%", "extra": ""},
			{"kind": "hunter", "name": "猎 人", "skill": "瞄准",
				"desc": "单体 150% 伤害", "extra": "射程 +1 格"},
		]
	return [
		{"kind": "shield", "name": "盾 兵", "skill": "格挡",
			"desc": "100% 伤害 + 12 点护盾", "extra": ""},
		{"kind": "axe", "name": "斧 兵", "skill": "力劈",
			"desc": "面前 3 格 120% 伤害", "extra": ""},
	]


func _promo_click(pos: Vector2) -> void:
	if RunState.pending_promotion < 0:
		return
	var opts := _promo_options()
	if _promo_shield_rect().has_point(pos) and not opts.is_empty():
		RunState.promote(RunState.pending_promotion, String(opts[0]["kind"]))
	elif _promo_axe_rect().has_point(pos) and opts.size() > 1:
		RunState.promote(RunState.pending_promotion, String(opts[1]["kind"]))
	queue_redraw()


func _journal_panel_rect() -> Rect2:
	return Rect2(520, 292, 560, 280)


func _journal_btn_rect() -> Rect2:
	return Rect2(680, 496, 240, 58)


func _draw_book_icon(c: Vector2) -> void:
	Art.round_rect(self, Rect2(c + Vector2(-34, -26), Vector2(68, 54)), 6.0,
		Color("d9c7a3"), Art.INK, 2.4)
	Art.round_rect(self, Rect2(c + Vector2(-34, -26), Vector2(10, 54)), 4.0,
		Color("a88b5e"), Art.INK, 2.0)
	for i in 3:
		Art.limb(self, c + Vector2(-16, -12 + i * 12), c + Vector2(24, -12 + i * 12), 1.6,
			Color("8a7a5e"), 0.0)


func _journal_click(pos: Vector2) -> void:
	if not _journal_btn_rect().has_point(pos):
		return
	if _journal_stage == 0:
		RunState.finish_event("journal")
		_journal_stage = 1
	else:
		_journal_open = false
		_journal_stage = 0


func _draw_journal_panel() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.55))
	var p := _journal_panel_rect()
	Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.98), Color("8f9bd8"), 2.0)
	Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color("8f9bd8", 0.18), 1.0)
	if _journal_stage == 0:
		Art.text(self, Vector2(p.position.x, p.position.y + 20), "冒险者日志", 28,
			Color("c9d2ff"), true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		Art.text(self, Vector2(p.position.x, p.position.y + 58),
			"一本被雨泡皱的日志，字迹还看得清。", 12, Art.MUTED, false,
			HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		_draw_book_icon(Vector2(p.position.x + p.size.x * 0.5, p.position.y + 152))
		_draw_panel_button(_journal_btn_rect(), "翻开", true)
	else:
		Art.text(self, Vector2(p.position.x, p.position.y + 20), "全队经验 +25", 28,
			Art.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		var ups: Array = RunState.last_level_ups
		if ups.is_empty():
			Art.text(self, Vector2(p.position.x, p.position.y + 88),
				"日志里记着前人的见闻，大家都学到了东西。", 12, Art.MUTED, false,
				HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		else:
			var y := p.position.y + 78
			for i in mini(ups.size(), 4):
				Art.text(self, Vector2(p.position.x, y), "升级！" + String(ups[i]), 14,
					Art.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
				y += 24.0
		_draw_panel_button(_journal_btn_rect(), "收下", true)


func _draw_promo_panel() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.6))
	var p := _promo_panel_rect()
	Art.round_rect(self, p, 24.0, Color(Art.PANEL_HI, 0.99), Color(Art.GOLD), 2.2)
	Art.round_rect(self, p.grow(-9.0), 17.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.15), 1.0)
	Art.text(self, Vector2(p.position.x, p.position.y + 24), "转 职", 34, Art.GOLD, true,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	var opts := _promo_options()
	var job_name := "剑士"
	if RunState.pending_promotion >= 0:
		job_name = String(RunState.job_info(
			String(RunState.party[RunState.pending_promotion]["job"]))["name"])
	Art.text(self, Vector2(p.position.x, p.position.y + 68),
		"%s满 5 级了：选择一条路，选完就定下来。" % job_name, 12, Art.MUTED, false,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	if opts.size() > 0:
		_draw_promo_card(_promo_shield_rect(), opts[0])
	if opts.size() > 1:
		_draw_promo_card(_promo_axe_rect(), opts[1])


func _draw_promo_card(r: Rect2, opt: Dictionary) -> void:
	var hot := r.has_point(get_local_mouse_position())
	var fill := Art.PURPLE_DEEP.lerp(Art.PURPLE, 0.22)
	if hot:
		fill = fill.lightened(0.14)
	Art.round_rect(self, r, 14.0, fill, Art.CREAM if hot else Art.PURPLE_SOFT, 2.0)
	Art.text(self, Vector2(r.position.x, r.position.y + 14), String(opt["name"]), 24,
		Art.CREAM, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 52), "主动技能 · " + String(opt["skill"]),
		13, Art.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 80), String(opt["desc"]), 12, Art.CREAM,
		false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 104), "耗气 5 · 每场开始气满 12", 11,
		Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 136), "生命上限 +20%", 12, Art.CREAM,
		false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 158), "攻击 +20%", 12, Art.CREAM,
		false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var extra := String(opt.get("extra", ""))
	if extra != "":
		Art.text(self, Vector2(r.position.x, r.position.y + 180), extra, 12, Art.GOLD,
			true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		Art.text(self, Vector2(r.position.x, r.position.y + 184), "点这里选择", 10, Art.MUTED,
			false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _activate_current() -> void:
	match RunState.current_screen():
		"tavern":
			RunState.enter_tavern()
			_tavern_open = true
			_tavern_mode = "main"
			_candidates = RunState.recruit_candidates()
		"shop":
			RunState.enter_shop()
			RunState.roll_shop()
			_shop_open = true
		"chest":
			_chest_open = true
			_chest_stage = 0
			_chest_reward = ""
		"journal":
			_journal_open = true
			_journal_stage = 0
		"campfire":
			_event_open = true
		_:
			# 进战斗前结算「蛋糕」（BOSS 战回血）
			RunState.on_enter_battle(RunState.current_node())
			get_tree().change_scene_to_file("res://scenes/Main.tscn")


# ---- 绘制 ----

func _draw() -> void:
	# 羊皮纸地图底
	if _bg_map != null:
		draw_texture_rect(_bg_map, Rect2(0, 0, W, H), false)
		# 压暗一点，保证紫色 / 金色 UI 在浅色纸面上也看得清
		draw_rect(Rect2(0, 0, W, H), Color(0.14, 0.09, 0.04, 0.20), true)
		# 上下柔和压暗（渐隐，不切硬边），保证标题与提示可读


	else:
		Art.gradient(self, Rect2(0, 0, W, H), Color("10241b"), Color("040a07"), 56)
		_draw_moon()
		_draw_forest_back()
		_draw_fog()
	_draw_glow()
	_draw_embers()
	_draw_path()
	_draw_nodes()
	_draw_top_bars()

	if RunState.pending_promotion >= 0:
		_draw_promo_panel()
	elif _journal_open:
		_draw_journal_panel()
	elif _chest_open:
		_draw_chest_panel()
	elif _event_open:
		_draw_event_panel()
	elif _shop_open:
		_draw_shop_panel()
	elif _tavern_open:
		_draw_tavern_panel()
	elif RunState.failed:
		_draw_failure()
	elif RunState.is_complete():
		_draw_complete()
	else:
		_draw_reset()


func _draw_glow() -> void:
	if RunState.is_complete():
		return
	var c := _node_pos(RunState.progress)
	draw_texture_rect(_halo, Rect2(c - Vector2(190, 190), Vector2(380, 380)), false,
		Color(Art.PURPLE, 0.32))
	draw_texture_rect(_halo, Rect2(c - Vector2(95, 95), Vector2(190, 190)), false,
		Color(Art.PURPLE_SOFT, 0.20))


func _draw_embers() -> void:
	# 林间的萤火（原来紫色的余烬）
	for e in _embers:
		Art.circle(self, e["p"], e["r"], Color(0.82, 0.95, 0.52, e["a"] * 1.4), 0.0)


func _make_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20240117
	_trees.clear()
	for i in 40:
		var x := -60.0 + float(i) * (W + 120.0) / 39.0 + rng.randf_range(-16.0, 16.0)
		_trees.append({"x": x, "h": rng.randf_range(170.0, 330.0),
			"w": rng.randf_range(50.0, 100.0), "layer": 0})
	for i in 16:
		var x := -80.0 + float(i) * (W + 160.0) / 15.0 + rng.randf_range(-34.0, 34.0)
		_trees.append({"x": x, "h": rng.randf_range(90.0, 160.0),
			"w": rng.randf_range(110.0, 190.0), "layer": 1})


func _draw_pine(x: float, base_y: float, h: float, w: float, col: Color) -> void:
	var top := base_y - h
	var trunk_w: float = maxf(3.0, w * 0.10)
	Art.round_rect(self, Rect2(x - trunk_w * 0.5, base_y - h * 0.30, trunk_w, h * 0.30),
		2.0, col.darkened(0.35))
	for i in 3:
		var t := float(i) / 3.0
		var ty := lerpf(base_y - h * 0.16, top + h * 0.10, t)
		var tw := lerpf(w, w * 0.36, t)
		var th := h * 0.40
		Art.poly(self, PackedVector2Array([
			Vector2(x, ty - th), Vector2(x + tw * 0.5, ty), Vector2(x - tw * 0.5, ty),
		]), col)


func _draw_forest_back() -> void:
	for t in _trees:
		if int(t["layer"]) != 0:
			continue
		_draw_pine(float(t["x"]), 706.0, float(t["h"]), float(t["w"]),
			Color(0.05, 0.13, 0.10, 0.92))


func _draw_forest_front() -> void:
	for t in _trees:
		if int(t["layer"]) != 1:
			continue
		_draw_pine(float(t["x"]), H + 18.0, float(t["h"]), float(t["w"]),
			Color(0.02, 0.06, 0.045, 0.96))


func _draw_moon() -> void:
	var c := Vector2(1206.0, 142.0)
	draw_texture_rect(_halo, Rect2(c - Vector2(230, 230), Vector2(460, 460)), false,
		Color(0.55, 0.85, 0.70, 0.16))
	Art.circle(self, c, 44.0, Color(0.83, 0.94, 0.86, 0.90), 0.0)
	Art.circle(self, c + Vector2(-9, -7), 37.0, Color(0.95, 0.99, 0.95, 0.12), 0.0)
	Art.circle(self, c + Vector2(12, 14), 9.0, Color(0.70, 0.82, 0.74, 0.25), 0.0)


func _draw_fog() -> void:
	for i in 2:
		var y := 560.0 + float(i) * 96.0
		draw_texture_rect(_halo, Rect2(-220, y - 130, W + 440, 260), false,
			Color(0.42, 0.68, 0.55, 0.05))


func _draw_path() -> void:
	for i in RunState.NODE_COUNT - 1:
		var a := _node_pos(i)
		var b := _node_pos(i + 1)
		var cleared := i < RunState.progress
		var col := Color(Art.GOLD, 0.55) if cleared else Color(Art.PURPLE_SOFT, 0.20)
		for k in range(1, 13):
			var t := float(k) / 13.0
			var p := a.lerp(b, t) + Vector2(0, sin(t * PI) * 5.0)
			Art.circle(self, p, 2.2 if cleared else 1.7, col, 0.0, Art.INK, 8)


func _draw_nodes() -> void:
	for i in RunState.NODE_COUNT:
		_draw_node(i)


func _draw_node(i: int) -> void:
	var pos := _node_pos(i)
	var r := _node_radius(i)
	var boss: bool = RunState.nodes[i]["boss"]
	var cleared := i < RunState.progress
	var current := i == RunState.progress and not RunState.is_complete()
	var tavern := _is_tavern(i)
	var elite := _is_elite(i)

	# 地图图标不再画落地阴影

	# 事件节点是纯墨迹：不加描边圈（靠底下的光晕 + 旗帜 + 站名标识当前站）
	var ink_only := (_is_event(i) and _event_tex != null) \
		or (_is_tavern(i) and _tavern_tex != null)
	if current and not ink_only:
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		Art.circle(self, pos, r + 6.0 + pulse * 4.0, Color(0, 0, 0, 0.0), 2.5,
			Color(Art.PURPLE_SOFT, 0.45 + 0.3 * pulse), 40)

	var fill := Art.PANEL
	var ring := Color(Art.PANEL_EDGE, 0.9)
	var glyph_col := Color(Art.MUTED, 0.5)
	if cleared:
		fill = Color("2b2342")
		ring = Color(Art.GOLD, 0.65)
		glyph_col = Color(Art.GOLD, 0.9)
	elif current:
		fill = Art.PURPLE_DEEP
		ring = Art.PURPLE_SOFT
		glyph_col = Art.CREAM

	if tavern:
		if _tavern_tex != null:
			# 酒馆：手绘酒杯（按原图比例缩放，别拉扁），无边框无底
			var tex_size := _tavern_tex.get_size()
			var longest := maxf(tex_size.x, tex_size.y)
			var k := (r * 2.6) / maxf(1.0, longest)
			var tw := tex_size.x * k
			var th := tex_size.y * k
			var t_col := Color(1, 1, 1, 1.0) if not cleared else Color(1, 1, 1, 0.45)
			draw_texture_rect(_tavern_tex,
				Rect2(pos - Vector2(tw, th) * 0.5, Vector2(tw, th)), false, t_col)
		else:
			var side := r * 1.86
			Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
				10.0, fill, ring, 2.5)
			var glyph := "酒"
			var gw := Art.measure(glyph, 15, true)
			Art.text(self, pos + Vector2(-gw * 0.5, -10.0), glyph, 15, glyph_col, true)
	elif _is_chest(i):
		# 宝箱：圆角方块 + 「宝」
		var side := r * 1.86
		Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
			10.0, fill, ring, 2.5)
		var glyph := "宝"
		var gw := Art.measure(glyph, 15, true)
		var e_col := Color("f0c060") if not cleared else glyph_col
		Art.text(self, pos + Vector2(-gw * 0.5, -10.0), glyph, 15, e_col, true)
	elif _is_shop(i):
		# 商店：圆角方块 + 「商」
		var side := r * 1.86
		Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
			10.0, fill, ring, 2.5)
		var glyph := "商"
		var gw := Art.measure(glyph, 15, true)
		var s_col := Color("f0c060") if not cleared else glyph_col
		Art.text(self, pos + Vector2(-gw * 0.5, -10.0), glyph, 15, s_col, true)
	elif elite:
		# 一级精英：菱形 + 「精」
		var d := r * 1.05
		var pts := PackedVector2Array([
			pos + Vector2(0, -d * 1.2), pos + Vector2(d * 1.2, 0),
			pos + Vector2(0, d * 1.2), pos + Vector2(-d * 1.2, 0),
		])
		draw_colored_polygon(pts, fill)
		var outline := pts.duplicate()
		outline.append(pts[0])
		var e_ring := ring
		var e_glyph := glyph_col
		if not cleared:
			e_ring = Color(Art.CRIMSON, 0.9)
			e_glyph = Art.CREAM
		draw_polyline(outline, e_ring, 2.5, true)
		var glyph := "精"
		var gw := Art.measure(glyph, 14, true)
		Art.text(self, pos + Vector2(-gw * 0.5, -8.0), glyph, 14, e_glyph, true)
	elif _is_event(i):
		# 事件：只有毛笔问号（无边框、无底），像画在羊皮纸上
		if _event_tex != null:
			var gs := r * 2.0
			var e_col := Color(1, 1, 1, 1.0) if not cleared else Color(1, 1, 1, 0.45)
			draw_texture_rect(_event_tex,
				Rect2(pos - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, e_col)
		else:
			var side := r * 1.86
			Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
				10.0, fill, ring, 2.5)
			var glyph := "?"
			var gw := Art.measure(glyph, 16, true)
			var e_col2 := Color("d9c7a3") if not cleared else glyph_col
			Art.text(self, pos + Vector2(-gw * 0.5, -11.0), glyph, 16, e_col2, true)
	else:
		Art.circle(self, pos, r, fill, 2.5, ring, 36)
		var label := str(i + 1)
		var tw := Art.measure(label, 14, true)
		Art.text(self, pos + Vector2(-tw * 0.5, -8.0), label, 14, glyph_col, true)

	if cleared:
		var c := pos + Vector2(r * 0.55, r * 0.55)
		Art.circle(self, c, 8.0, Color(Art.PANEL, 0.95), 1.5, Color(Art.GOLD, 0.8), 18)
		draw_polyline(PackedVector2Array([c + Vector2(-3.5, 0.5), c + Vector2(-1.0, 3.0),
			c + Vector2(4.0, -3.0)]), Art.GOLD, 2.0, true)
	elif current:
		_draw_banner(pos, r)
		var title := "第 %d 站" % (i + 1)
		var w := Art.measure(title, 13, true)
		_ink_text(pos + Vector2(-w * 0.5, -r - 34.0), title, 13, Art.GOLD, true)

	if boss:
		_draw_crown(pos + Vector2(0, -r - 14.0))


## 羊皮纸浅底上用的文字：先画一层暗色描边，再画本色，保证对比度。
func _ink_text(pos: Vector2, txt: String, size: int, col: Color, bold := false,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	for off in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, 0)]:
		Art.text(self, pos + off, txt, size, Color(0.10, 0.06, 0.02, 0.55), bold, align, width)
	Art.text(self, pos, txt, size, col, bold, align, width)


func _draw_banner(pos: Vector2, r: float) -> void:
	var base := pos + Vector2(r + 6.0, -r * 0.9)
	var top := base + Vector2(0, -30.0)
	Art.limb(self, base, top, 2.0, Art.GOLD, 1.0)
	var wave := sin(_t * 3.2) * 2.0
	Art.blob(self, PackedVector2Array([
		top, top + Vector2(21, 6 + wave), top + Vector2(0, 13),
	]), Art.CRIMSON, Art.INK, 1.6)


func _draw_crown(c: Vector2) -> void:
	Art.blob(self, PackedVector2Array([
		c + Vector2(-11, 4), c + Vector2(-11, -4), c + Vector2(-5, 1),
		c + Vector2(0, -7), c + Vector2(5, 1), c + Vector2(11, -4), c + Vector2(11, 4),
	]), Art.GOLD, Art.INK, 1.8)


## 顶部栏：第一栏左侧显示金币，第二栏半透明放已获得的宝物（大图标、无边框）。
func _draw_top_bars() -> void:
	# 第一栏：和战斗界面一致的柔和蓝底
	var bar1 := Rect2(0, 0, W, TOP_BAR_H)
	draw_rect(bar1, Color("37566e"), true)
	draw_line(Vector2(0, TOP_BAR_H - 1.0), Vector2(W, TOP_BAR_H - 1.0),
		Color("5b7f99"), 1.5)

	# 金币（左侧）
	var gy := (TOP_BAR_H - 30.0) * 0.5
	if _gold_tex != null:
		draw_texture_rect(_gold_tex, Rect2(24, gy, 30, 30), false)
	var gtxt := "%d" % RunState.gold
	_ink_text(Vector2(62, gy + 3.0), gtxt, 20, Art.GOLD, true)

	# 第二栏：50% 的纯遮罩（没有底色），宝物直接摆上去
	var bar2 := Rect2(0, TOP_BAR_H, W, TREASURE_BAR_H)
	draw_rect(bar2, Color(0, 0, 0, TOP_BAR_ALPHA), true)

	_refresh_treasure_texs()
	var x := 24.0
	var y := TOP_BAR_H + (TREASURE_BAR_H - TREASURE_ICON) * 0.5
	for id in RunState.treasures:
		var key := String(id)
		if _treasure_tex.has(key):
			draw_texture_rect(_treasure_tex[key],
				Rect2(Vector2(x, y), Vector2(TREASURE_ICON, TREASURE_ICON)), false)
		x += TREASURE_ICON + 10.0

func _draw_hint() -> void:
	_ink_text(Vector2(0, 792), "点击发光的站点：进战斗，或进酒馆休息 / 招募", 12,
		Color("f9f0d8", 0.96), false, HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_reset() -> void:
	var r := _reset_rect()
	var hot := r.has_point(get_local_mouse_position())
	_ink_text(Vector2(r.position.x, r.position.y), "重新开始远征", 11,
		Color("ffb8a8", 1.0 if hot else 0.88), false, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)


# ---- 酒馆 ----

func _draw_event_panel() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.55))
	var p := _event_panel_rect()
	Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.98), Color("f0a04a"), 2.0)
	Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color("f0a04a", 0.15), 1.0)
	Art.text(self, Vector2(p.position.x, p.position.y + 20), "遗留的篝火", 30, Color("f0a04a"),
		true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	Art.text(self, Vector2(p.position.x, p.position.y + 58),
		"火还没熄，旁边留着旧营地的痕迹。", 12, Art.MUTED, false,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	_draw_event_choice(_camp_heal_rect(), "取暖", "全员回复 30% 血量")
	_draw_event_choice(_camp_hp_rect(), "加固行囊", "全员生命上限 +5")


func _draw_event_choice(r: Rect2, title: String, desc: String) -> void:
	var hot := r.has_point(get_local_mouse_position())
	var fill := Art.PURPLE_DEEP.lerp(Art.PURPLE, 0.22)
	if hot:
		fill = fill.lightened(0.12)
	Art.round_rect(self, r, 12.0, fill, Art.PURPLE_SOFT if not hot else Art.CREAM, 1.8)
	Art.text(self, Vector2(r.position.x, r.position.y + 12), title, 16, Art.CREAM, true,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 38), desc, 11, Art.MUTED, false,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_tavern_panel() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.55))
	var p := _panel_rect()
	Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.98), Color(Art.GOLD, 0.8), 2.0)
	Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.15), 1.0)

	if _tavern_mode == "recruit":
		Art.text(self, Vector2(p.position.x, p.position.y + 20), "招   募", 30, Art.GOLD, true,
			HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		Art.text(self, Vector2(p.position.x, p.position.y + 58),
			"挑一名同伴加入队伍（当前 %d / %d 人）" % [RunState.party.size(), RunState.MAX_PARTY],
			12, Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		for i in _candidates.size():
			_draw_candidate(i)
		_draw_panel_button(_back_rect(), "返回", false)
		return

	Art.text(self, Vector2(p.position.x, p.position.y + 20), "酒   馆", 30, Art.GOLD, true,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	Art.text(self, Vector2(p.position.x, p.position.y + 58), "篝火还旺，杯里还有酒。",
		12, Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)

	# 队伍列表
	var units := RunState.party_units()
	for i in units.size():
		var m: Dictionary = units[i]
		var y := p.position.y + 86 + i * 24
		Art.text(self, Vector2(p.position.x + 40, y),
			"%s Lv.%d" % [String(m["name"]), int(m["level"])], 12, Art.CREAM)
		Art.hp_bar(self, Rect2(p.position.x + 120, y + 3, 260, 8),
			float(m["hp"]) / float(maxi(1, m["max_hp"])), Art.TEAM_ALLY)
		Art.text(self, Vector2(p.position.x + 388, y), "%d / %d" % [m["hp"], m["max_hp"]],
			10, Art.MUTED)
		var xp_text := "MAX" if int(m["level"]) >= RunState.MAX_LEVEL else "%d/%d" % [
			int(floorf(RunState.xp_progress(m).x + 0.001)), int(RunState.xp_progress(m).y)]
		Art.text(self, Vector2(p.position.x + 462, y), "XP " + xp_text, 10, Art.GOLD)

	Art.text(self, Vector2(p.position.x + 40, p.position.y + 184),
		"进店已全员回复 %d%% 生命    招募：队伍最多 %d 人" % [
			roundi((RunState.TAVERN_HEAL_RATIO \
				+ (RunState.BREAD_TAVERN_HEAL if RunState.has_treasure("bread") else 0.0)) * 100.0),
			RunState.MAX_PARTY],
		10, Color(Art.MUTED, 0.6))

	if RunState.can_recruit():
		_draw_panel_button(_recruit_rect(), "招募", true)
	else:
		_draw_panel_button(_recruit_rect(), "无人可招", false, true)
	_draw_panel_button(_leave_rect(), "离开", false)


func _draw_candidate(i: int) -> void:
	var job := String(_candidates[i])
	var info := RunState.job_info(job)
	var c := _cand_rect(i)
	Art.round_rect(self, c, 14.0, Art.PANEL, Color(Art.PANEL_EDGE, 0.9), 1.5)
	Art.text(self, c.position + Vector2(14, 8), String(info["name"]), 16, Art.CREAM, true)
	Art.text(self, c.position + Vector2(14, 34), "生命 %d" % int(info["hp"]), 11, Art.MUTED)
	Art.text(self, c.position + Vector2(14, 52), "攻击 %d" % int(info["atk"]), 11, Art.MUTED)
	Art.text(self, c.position + Vector2(14, 70),
		"速度 %d · 射程 %d" % [int(info["spd"]), int(info["range"])], 11, Art.MUTED)
	var b := _pick_rect(i)
	var hot := b.has_point(get_local_mouse_position())
	var fill := Art.PURPLE_DEEP.lerp(Art.PURPLE, 0.25)
	if hot:
		fill = fill.lightened(0.12)
	Art.round_rect(self, b, 9.0, fill, Art.PURPLE_SOFT if not hot else Art.CREAM, 1.5)
	Art.text(self, Vector2(b.position.x, b.position.y + 9), "选他", 12, Art.CREAM, true,
		HORIZONTAL_ALIGNMENT_CENTER, b.size.x)


func _draw_panel_button(r: Rect2, label: String, primary: bool, disabled := false) -> void:
	var hot := r.has_point(get_local_mouse_position()) and not disabled
	var fill := Art.PURPLE_DEEP.lerp(Art.PURPLE, 0.25) if primary else Art.PANEL
	var edge := Art.PURPLE_SOFT if primary else Art.PANEL_EDGE
	var col := Art.CREAM if primary else Art.MUTED
	if disabled:
		fill = Color(Art.PANEL, 0.8)
		edge = Color(Art.PANEL_EDGE, 0.6)
		col = Color(Art.MUTED, 0.5)
	elif hot:
		fill = fill.lightened(0.12)
		edge = Art.CREAM
	Art.round_rect(self, r, 11.0, fill, edge, 1.5)
	Art.text(self, Vector2(r.position.x, r.position.y + 12), label, 13, col, true,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_complete() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.4))
	var r := Rect2(500, 330, 600, 220)
	Art.round_rect(self, r, 22.0, Color(Art.PANEL_HI, 0.98), Color(Art.GOLD, 0.85), 2.0)
	Art.text(self, Vector2(r.position.x, r.position.y + 32), "远 征 完 成", 40, Art.GOLD, true,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 100), "15 个站点全部通过",
		14, Art.CREAM, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 138), "点击任意处再来一次",
		12, Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_failure() -> void:
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.45))
	var r := Rect2(500, 330, 600, 220)
	Art.round_rect(self, r, 22.0, Color(Art.PANEL_HI, 0.98), Color(Art.CRIMSON, 0.85), 2.0)
	Art.text(self, Vector2(r.position.x, r.position.y + 32), "远 征 失 败", 40, Art.CRIMSON, true,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 100),
		"队伍倒在了第 %d 站" % (RunState.progress + 1), 14, Art.CREAM, false,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 138), "点击重新开始",
		12, Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
