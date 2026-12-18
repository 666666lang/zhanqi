extends Control
## 远征路线：横版从左到右的 15 个站点（战斗 / 酒馆），点击发光站点进入。
## 远征路线：一条向右的 16 个站点（战斗 / 酒馆 / 事件 / 宝箱），点击站点进入。
## 第 1～7 站是一条路，第 8 站起分成上下两条：分叉时点哪一站就走哪条路，选定后锁定。

const Fade := preload("res://scripts/fade.gd")   # 场景切换的淡出 / 淡入
const W := 1600.0
const H := 900.0
const ROUTE_Y := 466.0
const MARGIN_X := 92.0
const WAVE := 34.0
const FORK_DY := 84.0           # 分叉后两条路离中线多远（上下各一条，关于 ROUTE_Y 对称）
const FORK_WAVE := 16.0         # 分叉后两条路的起伏幅度（上下镜像）
const FORK_TAPER := 2.0         # 分叉前最后两站的起伏收到 0，分叉口正好落在中线上
const PATH_DOTS := 8             # 两站之间画几个小点
const PATH_DOT_R := 2.0          # 小点半径
const PATH_DOT_EDGE := 0.6       # 走过的小点的描边宽度
const PATH_DOT_CLEAR := 28.0     # 小点离站点中心至少这么远才画（图标墨迹半宽约 25）
const BOB_AMP := 1.0             # 没走过的站：图标上下漂浮的幅度（像素）
const BOB_PERIOD := 1.2          # 一个来回多少秒
const BOB_SPEED := TAU / BOB_PERIOD   # 漂浮快慢（弧度/秒）
const BOB_PHASE := 0.8           # 相邻两站错开多少相位（免得所有图标整齐划一）
const MAP_BG_PATH := "res://assets/ui/map_bg.png"
const CAMPFIRE_BG_PATH := "res://assets/events/campfire.jpg"   # 篝火事件卡：抽到篝火事件时整屏铺底
const THORN_BG_PATH := "res://assets/events/thorn_gold.jpg"  # 荆棘金币事件卡：抽到荆棘金币时整屏铺底
const JOURNAL_BG_PATH := "res://assets/events/journal.jpg"    # 冒险者日志事件卡：抽到日志时整屏铺底
const PRIEST_BG_PATH := "res://assets/events/priest.jpg"     # 路过的牧师事件卡：抽到牧师时整屏铺底（没有这张图就退回小面板）
const EVENT_MARK_PATH := "res://assets/ui/event_mark.png"
# 酒馆图标：v2 是按战斗/精英/商店同一风格重画的；旧的 tavern_mark.png 留在仓库里，已不再引用
const TAVERN_MARK_PATH := "res://assets/ui/tavern_mark_v2.png"
const BATTLE_MARK_PATH := "res://assets/ui/battle_mark.png"
const ELITE_MARK_PATH := "res://assets/ui/elite_mark.png"
const SHOP_MARK_PATH := "res://assets/ui/shop_mark.png"
const BOSS_MARK_PATH := "res://assets/ui/boss_mark.png"
const CHEST_MARK_PATH := "res://assets/ui/chest_mark.png"
# 战斗/精英/商店/酒馆/宝箱/BOSS 图标都画 64px：1024 的原图正好是它的第 4 级 mip（1024/16），采样 1:1 不产生锯齿
const BATTLE_MARK := 64.0
const ELITE_MARK := 64.0
const SHOP_MARK := 64.0
const TAVERN_MARK := 64.0
const BOSS_MARK := 64.0
const CHEST_MARK := 64.0
const TOP_BAR_H := 46.0          # 顶部第一栏：金币
const TREASURE_BAR_H := 58.0     # 顶部第二栏：宝物
const TOP_BAR_ALPHA := 0.50      # 宝物栏遮罩透明度（无底色）
const TREASURE_ICON := 42.0      # 宝物图标尺寸（比之前大，无边框）
var _bg_map: Texture2D = null
var _campfire_tex: Texture2D = null
var _thorn_tex: Texture2D = null
var _journal_tex: Texture2D = null
var _priest_tex: Texture2D = null
var _gold_tex: Texture2D = null
var _event_tex: Texture2D = null
var _tavern_tex: Texture2D = null
var _battle_tex: Texture2D = null
var _elite_tex: Texture2D = null
var _shop_tex: Texture2D = null
var _boss_tex: Texture2D = null
var _chest_tex: Texture2D = null
var _treasure_tex: Dictionary = {}
const NODE_R := 24.0
const BOSS_R := 31.0
const BRUSH_RING_R := 39.0      # 毛笔圈半径：刚好把 64px 的图标圈在里面
const BRUSH_RING_TIME := 0.32   # 一笔画完用多久（秒）

var _t := 0.0
var _redraw_clock := 0.0
var _hover := Vector2i(-1, -1)  # 鼠标停在哪个节点上（x = 第几站，y = 哪条路）
var _ring_t := 0.0              # 鼠标停在当前站上多久了（毛笔圈按它一笔笔画出来）
var _ring_key := Vector2i(-1, -1)  # 毛笔圈正在画的是哪个节点（换一站就从头画）
var _tavern_open := false
var _shop_open := false
var _event_open := false
var _toast_text := ""             # 地图上的短提示（获得物品之类）
var _toast_tex: Texture2D = null
var _toast_t := 0.0
var _chest_open := false
var _chest_stage := 0
var _chest_reward := ""
var _journal_open := false
var _journal_stage := 0
var _fading := false             # 正在淡出 / 淡入：期间不再响应进站
var _tavern_mode := "main"        # main / recruit
var _candidates: Array = []
var _embers: Array = []
var _trees: Array = []
var _halo: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_on_mouse_exited)
	# 开场从黑淡入（从战斗回到地图时也是）
	Fade.fade_in(self)
	if RunState.nodes.is_empty():
		RunState.reset()
	_make_embers()
	_make_halo()
	_make_trees()

	# 地图背景：羊皮纸
	if ResourceLoader.exists(MAP_BG_PATH):
		_bg_map = load(MAP_BG_PATH)
	# 篝火事件卡（抽到篝火事件时整屏铺底）
	if ResourceLoader.exists(CAMPFIRE_BG_PATH):
		_campfire_tex = load(CAMPFIRE_BG_PATH)
	if ResourceLoader.exists(THORN_BG_PATH):
		_thorn_tex = load(THORN_BG_PATH)
	if ResourceLoader.exists(JOURNAL_BG_PATH):
		_journal_tex = load(JOURNAL_BG_PATH)
	if ResourceLoader.exists(PRIEST_BG_PATH):
		_priest_tex = load(PRIEST_BG_PATH)
	# 带 mipmap 的最近邻：放大的像素图（商店卡片 48→72）照旧硬边，
	# 而 1024 的战斗图标缩到 64 时走第 4 级 mip，不会出现缩放锯齿
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if ResourceLoader.exists(RunState.GOLD_ICON):
		_gold_tex = load(RunState.GOLD_ICON)
	if ResourceLoader.exists(EVENT_MARK_PATH):
		_event_tex = load(EVENT_MARK_PATH)
	if ResourceLoader.exists(TAVERN_MARK_PATH):
		_tavern_tex = load(TAVERN_MARK_PATH)
	if ResourceLoader.exists(BATTLE_MARK_PATH):
		_battle_tex = load(BATTLE_MARK_PATH)
	if ResourceLoader.exists(ELITE_MARK_PATH):
		_elite_tex = load(ELITE_MARK_PATH)
	if ResourceLoader.exists(SHOP_MARK_PATH):
		_shop_tex = load(SHOP_MARK_PATH)
	if ResourceLoader.exists(BOSS_MARK_PATH):
		_boss_tex = load(BOSS_MARK_PATH)
	if ResourceLoader.exists(CHEST_MARK_PATH):
		_chest_tex = load(CHEST_MARK_PATH)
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
	_toast_t = maxf(0.0, _toast_t - delta)
	# 别的场景里生效的宝物机制（比如西瓜）：到这一屏补播特效
	for fx_id in RunState.take_fx():
		_pulse_treasure(String(fx_id))
	for e in _embers:
		var p: Vector2 = e["p"] + e["v"] * delta
		if p.x > W + 20.0:
			p.x = -20.0
		if p.y < -20.0:
			p.y = H + 20.0
		e["p"] = p
	# 悬停在当前可进入的那一站：毛笔圈按时间一笔笔画出来；移开或换一站就归零
	var hot := Vector2i(-1, -1)
	if _map_interactive() and _is_enterable(_hover.x, _hover.y):
		hot = _hover
	if hot.x < 0:
		_ring_t = 0.0
		_ring_key = hot
	elif hot != _ring_key:
		_ring_key = hot
		_ring_t = 0.0
	else:
		_ring_t += delta
	# 整张地图（森林、路径、节点）重画很贵：动画降到 30Hz
	_redraw_clock += delta
	if _redraw_clock >= 0.033:
		_redraw_clock = 0.0
		queue_redraw()


# ---- 布局 ----

func _node_pos(i: int, lane: int) -> Vector2:
	var step := (W - MARGIN_X * 2.0) / float(RunState.NODE_COUNT - 1)
	var x := MARGIN_X + i * step
	if i < RunState.FORK_FROM:
		# 分叉前：一条路，起伏在分叉口前收平，分叉口正好落在中线上
		var taper := minf(1.0, float(RunState.FORK_FROM - 1 - i) / FORK_TAPER)
		return Vector2(x, ROUTE_Y + sin(i * 0.85) * WAVE * taper)
	# 分叉后：上下两条路关于中线镜像对称
	var side := -1.0 if lane == RunState.LANE_UP else 1.0
	return Vector2(x, ROUTE_Y + side * (FORK_DY + sin(i * 0.85) * FORK_WAVE))


func _node_radius(i: int, lane: int) -> float:
	return BOSS_R if bool(RunState.node_at(i, lane).get("boss", false)) else NODE_R


func _is_tavern(i: int, lane: int) -> bool:
	return String(RunState.node_at(i, lane)["type"]) == "tavern"


## 事件卡的选项框：牧师有三个选项（支付 / 接受馈赠 / 离开），其余事件两个。
func _event_choice_rect(i: int) -> Rect2:
	if _event_kind() == "priest":
		return Rect2(480, 640 + i * 78, 640, 66)
	return _event_top_rect() if i == 0 else _event_bottom_rect()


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


func _event_top_rect() -> Rect2:
	return Rect2(480, 708, 640, 66)


func _event_bottom_rect() -> Rect2:
	return Rect2(480, 786, 640, 66)


func _is_event(i: int, lane: int) -> bool:
	return String(RunState.node_at(i, lane)["type"]) == "event"


func _is_journal(i: int, lane: int) -> bool:
	return _is_event(i, lane) and String(RunState.node_at(i, lane).get("kind", "")) == "journal"


func _is_elite(i: int, lane: int) -> bool:
	return bool(RunState.node_at(i, lane).get("elite", false))


## BOSS 节点：整条远征路线的最后一站（上下两条路各有一个）。
func _is_boss(i: int, lane: int) -> bool:
	return bool(RunState.node_at(i, lane).get("boss", false))


func _is_chest(i: int, lane: int) -> bool:
	return String(RunState.node_at(i, lane)["type"]) == "chest"


func _is_shop(i: int, lane: int) -> bool:
	return String(RunState.node_at(i, lane)["type"]) == "shop"


## 普通战斗节点：战斗站里既不是 BOSS 也不是精英的那些。
func _is_plain_battle(i: int, lane: int) -> bool:
	var n: Dictionary = RunState.node_at(i, lane)
	return String(n["type"]) == "battle" and not bool(n.get("boss", false)) \
		and not bool(n.get("elite", false))


## 鼠标离开地图区域：清掉悬停，避免毛笔圈卡在某一站上。
func _on_mouse_exited() -> void:
	_hover = Vector2i(-1, -1)


## 地图能不能直接点站点（没有面板盖着、没在转职、也没失败或通关）。
func _map_interactive() -> bool:
	return not (_shop_open or _tavern_open or _event_open or _chest_open or _journal_open) \
		and RunState.pending_promotion < 0 and not RunState.failed and not RunState.is_complete()


## 这一站现在能不能点进去：正好是当前站，且在选定的那条路上（分叉口两条路都能点）。
func _is_enterable(i: int, lane: int) -> bool:
	if i < 0 or i != RunState.progress:
		return false
	if i < RunState.FORK_FROM:
		return true
	return RunState.lane < 0 or RunState.lane == lane


## 分叉后没选的那条路：变淡、不能点。
func _is_dimmed(i: int, lane: int) -> bool:
	return i >= RunState.FORK_FROM and RunState.lane >= 0 and RunState.lane != lane


func _is_cleared(i: int, lane: int) -> bool:
	return i < RunState.progress and not _is_dimmed(i, lane)


## 鼠标位置压在哪个节点上：返回 (第几站, 哪条路)，没压到就是 (-1, -1)。
func _node_at(p: Vector2) -> Vector2i:
	for i in RunState.NODE_COUNT:
		var lanes := 1 if i < RunState.FORK_FROM else 2
		for lane in lanes:
			if p.distance_to(_node_pos(i, lane)) <= _node_radius(i, lane) + 8.0:
				return Vector2i(i, lane)
	return Vector2i(-1, -1)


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
		_hover = _node_at(event.position)
		var over := false
		if RunState.pending_promotion >= 0:
			over = _promo_shield_rect().has_point(event.position) \
				or _promo_axe_rect().has_point(event.position)
		elif _journal_open:
			over = _journal_hot_rect().has_point(event.position)
		elif _chest_open:
			over = _chest_btn_rect().has_point(event.position)
		elif _event_open:
			if _event_kind() == "priest":
				for ci in 3:
					if _event_choice_rect(ci).has_point(event.position):
						# 牧师的「付钱」在金币不够时点不动：那一格不给手型光标
						over = ci != 0 or RunState.can_pay_priest()
						break
			else:
				over = _event_top_rect().has_point(event.position) \
					or _event_bottom_rect().has_point(event.position)
		elif _shop_open:
			over = _shop_leave_rect().has_point(event.position)
			for i in _shop_card_count():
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
			over = over or _is_enterable(_hover.x, _hover.y)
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

		if RunState.failed:
			RunState.reset()
			_hover = Vector2i(-1, -1)
		elif RunState.is_complete():
			# 还有下一关就带着队伍 / 宝物 / 物品 / 金币进入下一关；否则从头再来
			if RunState.can_enter_next_chapter():
				RunState.next_chapter()
			else:
				RunState.reset()
			_hover = Vector2i(-1, -1)
		else:
			var hit := _node_at(event.position)
			if _is_enterable(hit.x, hit.y):
				_activate_current(hit.y)


# ---- 商店 ----

const SHOP_COLS := 4
const SHOP_CARD := Vector2(226, 200)
const SHOP_ROW_GAP := 18.0
const SHOP_HEAD_H := 94.0        # 标题区高度：货品卡从这条线下面开始


func _shop_panel_rect() -> Rect2:
	return Rect2(300, 110, 1000, 640)


## 货品卡按 4 列 × 2 行排布（第一行道具、第二行宝物），整块等距居中。
func _shop_card_rect(i: int) -> Rect2:
	var p := _shop_panel_rect()
	var col := i % SHOP_COLS
	var row := i / SHOP_COLS
	var pad := 24.0
	var gap := (p.size.x - pad * 2.0 - SHOP_COLS * SHOP_CARD.x) / float(SHOP_COLS - 1)
	var x := p.position.x + pad + col * (SHOP_CARD.x + gap)
	var y := p.position.y + SHOP_HEAD_H + row * (SHOP_CARD.y + SHOP_ROW_GAP)
	return Rect2(x, y, SHOP_CARD.x, SHOP_CARD.y)


## 卡片底部的「购买」按钮（与 _draw_shop_card 的画法保持一致）。
func _shop_buy_rect(i: int) -> Rect2:
	var c := _shop_card_rect(i)
	return Rect2(c.position + Vector2(118, 140), Vector2(100, 34))


func _shop_leave_rect() -> Rect2:
	var p := _shop_panel_rect()
	return Rect2(p.position + Vector2(400, 566), Vector2(200, 46))


## 商店一共摆几张卡：第一行的道具 + 第二行的宝物。
func _shop_card_count() -> int:
	return RunState.shop_items.size() + RunState.shop_stock.size()


## 第 i 张卡卖的是什么：第一行是道具（RunState.shop_items），第二行是宝物（shop_stock）。
func _shop_card_id(i: int) -> String:
	if i < RunState.shop_items.size():
		return String(RunState.shop_items[i])
	return String(RunState.shop_stock[i - RunState.shop_items.size()])


func _shop_card_info(id: String) -> Dictionary:
	if RunState.is_item(id):
		return RunState.ITEMS.get(id, {})
	return RunState.TREASURES.get(id, {})


## 这张卡是否已经卖完（宝物：买过或已拥有；消耗品：本次商店买过）。
func _shop_card_bought(id: String) -> bool:
	if RunState.is_item(id):
		return RunState.shop_items_bought.has(id)
	return RunState.shop_bought.has(id) or RunState.has_treasure(id)


func _shop_click(pos: Vector2) -> void:
	if _shop_leave_rect().has_point(pos):
		RunState.leave_shop()
		_shop_open = false
		return
	for i in _shop_card_count():
		if _shop_buy_rect(i).has_point(pos):
			var id := _shop_card_id(i)
			if RunState.is_item(id):
				RunState.shop_buy_item(id)
			elif RunState.shop_buy(id):
				_fly_treasure(id, _shop_card_rect(i).position + Vector2(52, 54))
			queue_redraw()
			return


func _draw_shop_panel() -> void:
	# 背景压暗，把注意力压在面板上
	Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.68))
	var p := _shop_panel_rect()
	# 面板：外发光 + 金边 + 内描边，三层做出厚度
	Art.round_rect(self, p.grow(4.0), 26.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.10), 4.0)
	Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.99), Color(Art.GOLD, 0.85), 2.0)
	Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color(Art.PURPLE_SOFT, 0.16), 1.0)

	# ---- 标题 ----
	var title := "旅 途 商 店"
	var ty := p.position.y + 14.0
	Art.text(self, Vector2(p.position.x, ty), title, 30, Art.GOLD, true,
		HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	# 标题两侧各一段金色细线 + 小菱形
	var tw := Art.measure(title, 30, true)
	var cx := p.position.x + p.size.x * 0.5
	var dy := ty + 21.0
	Art.limb(self, Vector2(cx - tw * 0.5 - 58.0, dy), Vector2(cx - tw * 0.5 - 18.0, dy),
		1.5, Color(Art.GOLD, 0.45), 0.0)
	Art.limb(self, Vector2(cx + tw * 0.5 + 18.0, dy), Vector2(cx + tw * 0.5 + 58.0, dy),
		1.5, Color(Art.GOLD, 0.45), 0.0)
	var item_bits: Array = []
	for iid in RunState.ITEM_IDS:
		var ii: Dictionary = RunState.ITEMS[iid]
		item_bits.append("%s %d" % [String(ii["name"]), int(ii["price"])])
	# 副标题居中，右边不能压到钱包：只写价格不写寒暄，道具多了就逐级缩小字号
	var normal_price := int(RunState.SHOP_PRICE)
	var gold_price := int(RunState.GOLD_SHOP_PRICE)
	if RunState.has_treasure("ptero_egg"):
		normal_price /= 2
		gold_price /= 2
	var sub := "普通 %d 金币 · 黄金系列 %d 金币 · %s 金币" % [
		normal_price, gold_price, " · ".join(item_bits)]
	# 副标题居中，所以宽度上限是「钱包左边缘到面板中线的距离」的两倍，再留 12 像素
	var sub_max := (p.size.x * 0.5 - 262.0 - 12.0) * 2.0
	var sub_size := 12
	while sub_size > 9 and Art.measure(sub, sub_size, false) > sub_max:
		sub_size -= 1
	Art.text(self, Vector2(p.position.x, p.position.y + 52.0), sub, sub_size, Art.MUTED,
		false, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)

	_draw_shop_wallet(p)

	# 标题区与货品区之间的分隔线
	Art.limb(self, Vector2(p.position.x + 34.0, p.position.y + 78.0),
		Vector2(p.end.x - 34.0, p.position.y + 78.0), 1.0, Color(Art.GOLD, 0.28), 0.0)

	for i in _shop_card_count():
		_draw_shop_card(i)

	# ---- 底部 ----
	Art.text(self, Vector2(p.position.x, p.position.y + 536.0),
		"点击「购买」带走道具或宝物  ·  点击「离开商店」继续远征", 11, Color(Art.MUTED, 0.75),
		false, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	_draw_shop_leave_button()


## 右上角的钱包：金币图标 + 持有数量 + 还能买几件。
func _draw_shop_wallet(p: Rect2) -> void:
	var w := Rect2(p.position.x + p.size.x - 262.0, p.position.y + 12.0, 238.0, 52.0)
	Art.round_rect(self, w.grow(2.0), 16.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.16), 2.0)
	Art.round_rect(self, w, 14.0, Color(Art.INK, 0.55), Color(Art.GOLD, 0.42), 1.0)
	Art.round_rect(self, w.grow(-4.0), 11.0, Color(0, 0, 0, 0), Color(Art.GOLD, 0.12), 1.0)
	if _gold_tex != null:
		draw_texture_rect(_gold_tex, Rect2(w.position + Vector2(17, 14), Vector2(24, 24)), false)
	else:
		Art.treasure_icon(self, w.position + Vector2(29, 26), Art.GOLD, RunState.GOLD_ICON)
	Art.limb(self, w.position + Vector2(50, 13), w.position + Vector2(50, 39), 1.0,
		Color(Art.GOLD, 0.3), 0.0)
	Art.text(self, w.position + Vector2(60, 8), "持有金币", 10, Art.MUTED)
	Art.text(self, w.position + Vector2(60, 23), "%d" % RunState.gold, 20, Art.GOLD, true)
	var can_buy := 0
	for i in _shop_card_count():
		var cid := _shop_card_id(i)
		if not _shop_card_bought(cid) and RunState.gold >= RunState.shop_price(cid):
			can_buy += 1
	Art.text(self, w.position + Vector2(122, 19), "可买 %d 件" % can_buy, 11,
		Color(Art.CREAM, 0.8), false, HORIZONTAL_ALIGNMENT_RIGHT, 102.0)


func _draw_shop_card(i: int) -> void:
	var id := _shop_card_id(i)
	var info: Dictionary = _shop_card_info(id)
	var c := _shop_card_rect(i)
	var bought := _shop_card_bought(id)
	var afford := RunState.gold >= RunState.shop_price(id)
	var accent := Color(String(info.get("color", "f06a80")))
	var hot := c.has_point(get_local_mouse_position()) and not bought and afford

	# 卡片本体
	var card_fill := Color("231d35") if not bought else Color("181422")
	if hot:
		card_fill = card_fill.lightened(0.07)
	Art.round_rect(self, c, 16.0, card_fill, Color(Art.PANEL_EDGE, 0.95), 1.5)
	# 顶部一条按宝物配色变化的强调条
	Art.round_rect(self, Rect2(c.position + Vector2(3, 3), Vector2(c.size.x - 6, 5)), 2.5,
		Color(accent, 0.9 if not bought else 0.22))
	# 内描边：鼠标压到可买的卡片时整张卡亮起来
	Art.round_rect(self, c.grow(-6.0), 12.0, Color(0, 0, 0, 0),
		Color(accent, 0.5 if hot else 0.14), 1.0)

	# ---- 图标：底座 + 光晕 + 放大到 72 的原图（卡片只有 226 宽，图标缩到 88 的底座里） ----
	var icon_center := c.position + Vector2(52, 54)
	if not bought:
		draw_texture_rect(_halo, Rect2(icon_center - Vector2(58, 58), Vector2(116, 116)),
			false, Color(accent, 0.28))
	var socket := Rect2(c.position + Vector2(8, 10), Vector2(88, 88))
	Art.round_rect(self, socket, 18.0, Color(accent, 0.13 if not bought else 0.05),
		Color(accent, 0.42 if not bought else 0.18), 1.5)
	if not Art.treasure_glyph(self, icon_center, 72.0, String(info.get("icon", "")),
			Color(1, 1, 1, 1) if not bought else Color(0.72, 0.68, 0.78, 0.55)):
		Art.treasure_icon(self, icon_center, accent, "")
	if bought:
		_draw_check_badge(c.position + Vector2(90, 92))

	# ---- 名称与描述 ----
	Art.text(self, c.position + Vector2(104, 14), String(info.get("name", id)), 16,
		Art.CREAM if not bought else Color(Art.MUTED, 0.6), true)
	var lines := _wrap_text(String(info.get("desc", "")), 10)
	var desc_col := Art.MUTED.lightened(0.2) if not bought else Color(Art.MUTED, 0.5)
	for k in mini(4, lines.size()):
		Art.text(self, c.position + Vector2(104, 38 + k * 15), String(lines[k]), 11, desc_col)

	# ---- 底栏 ----
	var tray := Rect2(c.position + Vector2(10, 124), Vector2(206, 64))
	Art.round_rect(self, tray, 12.0, Color(0.03, 0.02, 0.06, 0.5),
		Color(Art.PANEL_EDGE, 0.55), 1.0)
	if bought:
		var stamp := Rect2(tray.position + Vector2(53, 16), Vector2(100, 32))
		Art.round_rect(self, stamp, 10.0, Color(Art.GOLD, 0.12), Color(Art.GOLD, 0.45), 1.0)
		Art.text(self, Vector2(stamp.position.x, stamp.position.y + 9),
			"✓ 已购入" if RunState.is_item(id) else "✓ 已拥有", 12,
			Color(Art.GOLD, 0.85), true, HORIZONTAL_ALIGNMENT_CENTER, stamp.size.x)
	else:
		# 价格牌
		var chip := Rect2(c.position + Vector2(16, 139), Vector2(96, 32))
		Art.round_rect(self, chip, 9.0, Color(Art.INK, 0.55), Color(Art.GOLD, 0.35), 1.0)
		if _gold_tex != null:
			draw_texture_rect(_gold_tex, Rect2(chip.position + Vector2(8, 8), Vector2(16, 16)), false)
		var price_txt := "%d" % RunState.shop_price(id)
		Art.text(self, chip.position + Vector2(29, 8), price_txt, 15, Art.GOLD, true)
		# 「金币」跟在价格后面：按价格实际宽度排，位数多了也不会贴在一起
		Art.text(self, chip.position + Vector2(34 + Art.measure(price_txt, 15, true), 12),
			"金币", 10, Art.MUTED)
		# 购买按钮
		var b := _shop_buy_rect(i)
		if afford:
			_draw_shop_button(b, "购买")
		else:
			_draw_shop_button(b, "金币不足", false)


## 商店的「购买」按钮：金色主色，hover 时更亮。
func _draw_shop_button(r: Rect2, label: String, enabled := true) -> void:
	var hot := enabled and r.has_point(get_local_mouse_position())
	var fill := Color(Art.GOLD, 0.92)
	var edge := Color(Art.CREAM)
	var col := Art.INK
	if not enabled:
		fill = Color(Art.PANEL, 0.9)
		edge = Color(Art.PANEL_EDGE, 0.7)
		col = Color(Art.MUTED, 0.55)
	elif hot:
		fill = Color(Art.CREAM)
	Art.round_rect(self, r, 11.0, fill, edge, 1.5)
	Art.text(self, Vector2(r.position.x, r.position.y + 12), label, 13, col, true,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## 底部「离开商店」按钮：次要样式，hover 时描边转金。
func _draw_shop_leave_button() -> void:
	var r := _shop_leave_rect()
	var hot := r.has_point(get_local_mouse_position())
	Art.round_rect(self, r, 12.0, Color(Art.PANEL, 0.95) if not hot else Color(Art.PANEL_HI, 0.98),
		Color(Art.GOLD, 0.75) if hot else Color(Art.PANEL_EDGE, 0.95), 1.5)
	Art.text(self, Vector2(r.position.x, r.position.y + 15), "离开商店", 13,
		Art.GOLD if hot else Art.CREAM, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## 「已拥有」的对勾徽章。
func _draw_check_badge(at: Vector2) -> void:
	Art.circle(self, at, 14.0, Color(Art.GOLD, 0.95))
	Art.circle(self, at, 14.0, Color(0, 0, 0, 0), 1.5, Color(Art.INK, 0.6))
	Art.limb(self, at + Vector2(-5.5, 0), at + Vector2(-1.5, 4.5), 2.6, Art.INK, 0.0)
	Art.limb(self, at + Vector2(-1.5, 4.5), at + Vector2(6, -4.5), 2.6, Art.INK, 0.0)


## 按字宽折行（中文按 1 个字算；连续的 ASCII 数字/字母当成一个词，不拆开）。
func _wrap_text(text: String, per_line: int) -> Array:
	var out: Array = []
	var line := ""
	for word in _split_words(text):
		var w := String(word)
		if line == "":
			line = w
		elif line.length() + w.length() <= per_line:
			line += w
		else:
			out.append(line)
			line = w
		while line.length() > per_line:
			out.append(line.substr(0, per_line))
			line = line.substr(per_line)
	if line != "":
		out.append(line)
	return out


## 把文本切成「词」：中文单字成词，连续的 ASCII 数字/字母算一个词。
func _split_words(text: String) -> Array:
	var out: Array = []
	var buf := ""
	for ch in text:
		var s := String(ch)
		if s == " ":
			if buf != "":
				out.append(buf)
				buf = ""
			out.append(" ")
			continue
		if s.unicode_at(0) < 128:
			buf += s
			continue
		if buf != "":
			out.append(buf)
			buf = ""
		out.append(s)
	if buf != "":
		out.append(buf)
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


## 当前事件站是哪张卡：campfire / thorns / priest（冒险者日志走单独的 _journal_open）。
func _event_kind() -> String:
	return String(RunState.current_node().get("kind", ""))


func _event_click(pos: Vector2) -> void:
	var kind := _event_kind()
	var thorns := kind == "thorns"
	var priest := kind == "priest"
	if priest:
		if _event_choice_rect(0).has_point(pos):
			# 金币不够：点了没反应，卡片留着
			if not RunState.can_pay_priest():
				return
			RunState.finish_event("priest")
		elif _event_choice_rect(1).has_point(pos):
			# 接受馈赠：70% 小血瓶、30% 其他道具
			var got := RunState.finish_event("priest_gift")
			if got != "":
				var info: Dictionary = RunState.ITEMS.get(got, {})
				_show_toast("获得 %s ×1" % String(info.get("name", got)),
					String(info.get("icon", "")))
		elif _event_choice_rect(2).has_point(pos):
			RunState.finish_event("leave")
		else:
			return
		_event_open = false
		return
	if _event_top_rect().has_point(pos):
		RunState.finish_event("thorns" if thorns else "heal")
		_event_open = false
	elif _event_bottom_rect().has_point(pos):
		RunState.finish_event("leave" if thorns else "max_hp")
		_event_open = false


func _chest_click(pos: Vector2) -> void:
	if not _chest_btn_rect().has_point(pos):
		return
	if _chest_stage == 0:
		_chest_reward = RunState.finish_event("chest")
		_chest_stage = 1
		if _chest_reward != "":
			var cp := _chest_panel_rect()
			_fly_treasure(_chest_reward, Vector2(cp.position.x + cp.size.x * 0.5, cp.position.y + 152))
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
		{"kind": "shield", "name": "盾 兵", "skill": "叠甲",
			"desc": "获得 70% 攻击的护甲", "extra": ""},
		{"kind": "axe", "name": "斧 兵", "skill": "旋风斩",
			"desc": "周围 8 格 150% 伤害", "extra": ""},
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


## 日志卡上可点的那个框：有事件卡图时是底部选项框，否则是旧面板的按钮。
func _journal_hot_rect() -> Rect2:
	return _event_bottom_rect() if _journal_tex != null else _journal_btn_rect()


func _journal_click(pos: Vector2) -> void:
	if not _journal_hot_rect().has_point(pos):
		return
	if _journal_stage == 0:
		RunState.finish_event("journal")
		_journal_stage = 1
	else:
		_journal_open = false
		_journal_stage = 0


func _draw_journal_panel() -> void:
	if _journal_tex != null:
		# 抽到冒险者日志：整屏铺事件卡原图，底部一个选项框（和篝火 / 荆棘金币同一套）
		_draw_event_card(_journal_tex)
		if _journal_stage == 1:
			_draw_journal_result()
		_draw_event_choice(_event_bottom_rect(),
			"翻开日志（全队每人+%d经验）" % RunState.JOURNAL_XP if _journal_stage == 0 else "继续赶路")
		return
	# 没有事件卡图时退回原来的小面板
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


## 日志翻开后的结果：图上居中一块半透明底板，写经验和升级。
func _draw_journal_result() -> void:
	var r := Rect2(520, 250, 560, 220)
	Art.round_rect(self, r, 22.0, Color(Art.PANEL_HI, 0.92), Color("8f9bd8"), 2.0)
	Art.round_rect(self, r.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color("8f9bd8", 0.18), 1.0)
	Art.text(self, Vector2(r.position.x, r.position.y + 20), "全队经验 +%d" % RunState.JOURNAL_XP,
		28, Art.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var ups: Array = RunState.last_level_ups
	if ups.is_empty():
		Art.text(self, Vector2(r.position.x, r.position.y + 88),
			"日志里记着前人的见闻，大家都学到了东西。", 12, Art.MUTED, false,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		var y := r.position.y + 78
		for i in mini(ups.size(), 4):
			Art.text(self, Vector2(r.position.x, y), "升级！" + String(ups[i]), 14,
				Art.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			y += 24.0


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


## 点当前站：先淡出到黑，再进站（开面板或切到战斗），然后淡入。
func _activate_current(lane: int) -> void:
	if _fading:
		return
	_fading = true
	Fade.transition(self, func() -> void:
		_fading = false
		_enter_current(lane))


func _enter_current(lane: int) -> void:
	# 分叉口：点哪一站就走哪条路，选定后锁定，另一条路变淡
	if RunState.at_fork():
		RunState.choose_lane(lane)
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
			RunState.on_enter_event()
			_journal_open = true
			_journal_stage = 0
		"campfire", "thorns", "priest":
			RunState.on_enter_event()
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
	if _toast_t > 0.0:
		_draw_toast()


## 顶部中间的小提示（获得物品之类），2.2 秒后淡出。
func _show_toast(text: String, icon_path := "") -> void:
	_toast_text = text
	_toast_tex = null
	if icon_path != "" and ResourceLoader.exists(icon_path):
		_toast_tex = load(icon_path)
	_toast_t = 2.2


func _draw_toast() -> void:
	var a := clampf(_toast_t / 0.4, 0.0, 1.0)
	var w := 420.0
	var r := Rect2((W - w) * 0.5, 128.0, w, 54.0)
	Art.round_rect(self, Rect2(r.position + Vector2(0, 4), r.size), 14.0,
		Color(0, 0, 0, 0.35 * a))
	Art.round_rect(self, r, 14.0, Color(0.10, 0.07, 0.04, 0.92 * a),
		Color(Art.GOLD, 0.8 * a), 1.8)
	var tx := r.position.x + 20.0
	if _toast_tex != null:
		draw_texture_rect(_toast_tex, Rect2(tx, r.position.y + 11.0, 32.0, 32.0), false,
			Color(1, 1, 1, a))
		tx += 42.0
	Art.text(self, Vector2(tx, r.position.y + 14.0), _toast_text, 16,
		Color(Art.CREAM, a), true)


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
		if i < RunState.FORK_FROM - 1:
			_draw_path_seg(i, Vector2i(i, 0), Vector2i(i + 1, 0))
		elif i == RunState.FORK_FROM - 1:
			# 分叉口：第 7 站分出上下两条
			for lane in 2:
				_draw_path_seg(i, Vector2i(i, 0), Vector2i(i + 1, lane))
		else:
			for lane in 2:
				_draw_path_seg(i, Vector2i(i, lane), Vector2i(i + 1, lane))


## 第 i 站到第 i+1 站之间的一段虚线（from_node / to_node = 两端的节点）。
func _draw_path_seg(i: int, from_node: Vector2i, to_node: Vector2i) -> void:
	var dimmed := _is_dimmed(to_node.x, to_node.y)
	var cleared := i < RunState.progress and not dimmed
	# 走过的路：金色珠子带一圈淡描边；没走的路：淡紫小点；没选的那条路：更淡
	var fill := Color(Art.GOLD, 1.0) if cleared else Color(Art.PURPLE, 0.60)
	var edge := Color(Art.INK, 0.40)
	var edge_w := PATH_DOT_EDGE if cleared else 0.0
	var radius := PATH_DOT_R
	if dimmed:
		fill = Color(Art.PURPLE, 0.32)
		radius = PATH_DOT_R - 0.3
	# 上下两条路的弧度镜像，分叉口两段才对称
	var sag := -5.0 if (to_node.x >= RunState.FORK_FROM and to_node.y == RunState.LANE_UP) else 5.0
	var a := _node_pos(from_node.x, from_node.y)
	var b := _node_pos(to_node.x, to_node.y)
	for k in range(1, PATH_DOTS + 1):
		var t := float(k) / float(PATH_DOTS + 1)
		var p := a.lerp(b, t) + Vector2(0, sin(t * PI) * sag)
		# 图标底下的小点不画：已清站的图标是半透明的，画了会透出来
		if p.distance_to(a) < PATH_DOT_CLEAR or p.distance_to(b) < PATH_DOT_CLEAR:
			continue
		Art.circle(self, p, radius, fill, edge_w, edge, 10)


func _draw_nodes() -> void:
	for i in RunState.NODE_COUNT:
		if i < RunState.FORK_FROM:
			_draw_node(i, 0)
		else:
			for lane in 2:
				_draw_node(i, lane)


func _draw_node(i: int, lane: int) -> void:
	var pos := _node_pos(i, lane)
	var r := _node_radius(i, lane)
	var cleared := _is_cleared(i, lane)
	# 没走过的站：图标轻微上下漂浮；走过的站定住不动
	if not cleared:
		pos.y += sin(_t * BOB_SPEED + float(i) * BOB_PHASE + float(lane) * 1.9) * BOB_AMP
	var current := _is_enterable(i, lane)
	var dimmed := _is_dimmed(i, lane)
	var tavern := _is_tavern(i, lane)
	var elite := _is_elite(i, lane)
	# 已清站淡到 45%，没选的那条路淡到 32%
	var face := 1.0
	if cleared:
		face = 0.45
	elif dimmed:
		face = 0.32
	var tint := Color(1, 1, 1, face)

	# 地图图标不再画落地阴影

	# 事件节点是纯墨迹：不加描边圈（靠底下的光晕 + 旗帜 + 站名标识当前站）
	var ink_only := (_is_event(i, lane) and _event_tex != null) \
		or (_is_tavern(i, lane) and _tavern_tex != null) \
		or (_is_plain_battle(i, lane) and _battle_tex != null) \
		or (_is_elite(i, lane) and _elite_tex != null) \
		or (_is_shop(i, lane) and _shop_tex != null) \
		or (_is_chest(i, lane) and _chest_tex != null) \
		or (_is_boss(i, lane) and _boss_tex != null)
	if current and not ink_only:
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		Art.circle(self, pos, r + 6.0 + pulse * 4.0, Color(0, 0, 0, 0.0), 2.5,
			Color(Art.PURPLE_SOFT, 0.45 + 0.3 * pulse), 40)

	var fill := Color(Art.PANEL, face)
	var ring := Color(Art.PANEL_EDGE, 0.9 * face)
	var glyph_col := Color(Art.MUTED, 0.5 * face)
	if cleared:
		fill = Color("2b2342", face)
		ring = Color(Art.GOLD, 0.65 * face)
		glyph_col = Color(Art.GOLD, 0.9 * face)
	elif current:
		fill = Art.PURPLE_DEEP
		ring = Art.PURPLE_SOFT
		glyph_col = Art.CREAM

	if tavern:
		if _tavern_tex != null:
			# 酒馆：图标。原图 1024px，画 64px 正好取第 4 级 mip（1:1），
			# 左上角再对齐到整像素，缩放不产生锯齿。
			var t_origin := Vector2(roundf(pos.x - TAVERN_MARK * 0.5), roundf(pos.y - TAVERN_MARK * 0.5))
			draw_texture_rect(_tavern_tex,
				Rect2(t_origin, Vector2(TAVERN_MARK, TAVERN_MARK)), false, tint)
		else:
			var side := r * 1.86
			Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
				10.0, fill, ring, 2.5)
			var glyph := "酒"
			var gw := Art.measure(glyph, 15, true)
			Art.text(self, pos + Vector2(-gw * 0.5, -10.0), glyph, 15, glyph_col, true)
	elif _is_chest(i, lane) and _chest_tex != null:
		# 宝箱：图标。原图 1024px，画 64px 正好取第 4 级 mip（1:1），
		# 左上角再对齐到整像素，缩放不产生锯齿。
		var c_origin := Vector2(roundf(pos.x - CHEST_MARK * 0.5), roundf(pos.y - CHEST_MARK * 0.5))
		draw_texture_rect(_chest_tex, Rect2(c_origin, Vector2(CHEST_MARK, CHEST_MARK)), false, tint)
	elif _is_chest(i, lane):
		# 宝箱（图标缺失时）：圆角方块 + 「宝」
		var side := r * 1.86
		Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
			10.0, fill, ring, 2.5)
		var glyph := "宝"
		var gw := Art.measure(glyph, 15, true)
		var e_col := Color("f0c060", face) if not cleared else glyph_col
		Art.text(self, pos + Vector2(-gw * 0.5, -10.0), glyph, 15, e_col, true)
	elif _is_shop(i, lane) and _shop_tex != null:
		# 商店：图标。原图 1024px，画 64px 正好取第 4 级 mip（1:1），
		# 左上角再对齐到整像素，缩放不产生锯齿。
		var sh_origin := Vector2(roundf(pos.x - SHOP_MARK * 0.5), roundf(pos.y - SHOP_MARK * 0.5))
		draw_texture_rect(_shop_tex, Rect2(sh_origin, Vector2(SHOP_MARK, SHOP_MARK)), false, tint)
	elif _is_shop(i, lane):
		# 商店（图标缺失时）：圆角方块 + 「商」
		var side := r * 1.86
		Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
			10.0, fill, ring, 2.5)
		var glyph := "商"
		var gw := Art.measure(glyph, 15, true)
		var s_col := Color("f0c060", face) if not cleared else glyph_col
		Art.text(self, pos + Vector2(-gw * 0.5, -10.0), glyph, 15, s_col, true)
	elif elite and _elite_tex != null:
		# 精英：图标。原图 1024px，画 64px 正好取第 4 级 mip（1:1），
		# 左上角再对齐到整像素，缩放不产生锯齿。
		var el_origin := Vector2(roundf(pos.x - ELITE_MARK * 0.5), roundf(pos.y - ELITE_MARK * 0.5))
		draw_texture_rect(_elite_tex, Rect2(el_origin, Vector2(ELITE_MARK, ELITE_MARK)), false, tint)
	elif elite:
		# 精英（图标缺失时）：菱形 + 「精」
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
			e_ring = Color(Art.CRIMSON, 0.9 * face)
			e_glyph = Color(Art.CREAM, face)
		draw_polyline(outline, e_ring, 2.5, true)
		var glyph := "精"
		var gw := Art.measure(glyph, 14, true)
		Art.text(self, pos + Vector2(-gw * 0.5, -8.0), glyph, 14, e_glyph, true)
	elif _is_event(i, lane):
		# 事件：只有毛笔问号（无边框、无底），像画在羊皮纸上
		if _event_tex != null:
			var gs := r * 2.0
			draw_texture_rect(_event_tex,
				Rect2(pos - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, tint)
		else:
			var side := r * 1.86
			Art.round_rect(self, Rect2(pos - Vector2(side, side) * 0.5, Vector2(side, side)),
				10.0, fill, ring, 2.5)
			var glyph := "?"
			var gw := Art.measure(glyph, 16, true)
			var e_col2 := Color("d9c7a3", face) if not cleared else glyph_col
			Art.text(self, pos + Vector2(-gw * 0.5, -11.0), glyph, 16, e_col2, true)
	elif _is_plain_battle(i, lane) and _battle_tex != null:
		# 普通战斗：交叉双剑。原图 1024px，画 64px 正好取第 4 级 mip（1:1），
		# 左上角再对齐到整像素，缩放不产生锯齿。
		var b_origin := Vector2(roundf(pos.x - BATTLE_MARK * 0.5), roundf(pos.y - BATTLE_MARK * 0.5))
		draw_texture_rect(_battle_tex, Rect2(b_origin, Vector2(BATTLE_MARK, BATTLE_MARK)), false, tint)
	elif _is_boss(i, lane) and _boss_tex != null:
		# BOSS：图标。原图 1024px，画 64px 正好取第 4 级 mip（1:1），
		# 左上角再对齐到整像素，缩放不产生锯齿。
		var bo_origin := Vector2(roundf(pos.x - BOSS_MARK * 0.5), roundf(pos.y - BOSS_MARK * 0.5))
		draw_texture_rect(_boss_tex, Rect2(bo_origin, Vector2(BOSS_MARK, BOSS_MARK)), false, tint)
	else:
		Art.circle(self, pos, r, fill, 2.5, ring, 36)
		var label := str(i + 1)
		var tw := Art.measure(label, 14, true)
		Art.text(self, pos + Vector2(-tw * 0.5, -8.0), label, 14, glyph_col, true)

	# 鼠标悬停在当前可进入的那一站：绕图标画一圈毛笔红圈
	if current and _hover == Vector2i(i, lane) and _ring_t > 0.0:
		_draw_brush_ring(pos, maxf(BRUSH_RING_R, r + 8.0), _ring_t / BRUSH_RING_TIME)


## 毛笔圈：沿半径绕一圈，起笔粗、收笔细，边缘带点毛糙，另加几道笔毛丝。
## progress 0→1 表示这一笔从起笔画到哪了。
func _draw_brush_ring(center: Vector2, radius: float, progress: float) -> void:
	var p := 1.0 - pow(1.0 - clampf(progress, 0.0, 1.0), 2.0)   # 先快后慢，像手腕一带而过
	if p <= 0.02:
		return
	var steps := 72
	var span := TAU * 0.93          # 留一个小缺口，像一笔收尾
	var a0 := -PI * 0.5 + 0.45      # 起笔位置
	var last := int(steps * p)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in last + 1:
		var u := float(k) / float(steps)
		var a := a0 + span * u
		# 起笔按下去最粗，行笔中段略细，收笔提起来变细
		var w := 5.4 * (0.5 + 0.8 * pow(1.0 - u, 0.7)) * (0.88 + 0.12 * sin(u * 21.0))
		# 边缘毛糙：半径带一点固定的起伏
		var wob := 0.8 * sin(a * 7.0 + 1.3) + 0.45 * sin(a * 17.0)
		var dir := Vector2(cos(a), sin(a))
		outer.append(center + dir * (radius + w * 0.5 + wob))
		inner.append(center + dir * (radius - w * 0.5 + wob * 0.6))
	if outer.size() < 3:
		return
	var band := PackedVector2Array()
	band.append_array(outer)
	for k in range(inner.size() - 1, -1, -1):
		band.append(inner[k])
	var red := Color(Art.CRIMSON, 0.92)
	draw_colored_polygon(band, red)
	# 起笔的顿点
	draw_circle(center + Vector2(cos(a0), sin(a0)) * radius, 3.3, red)
	# 笔毛丝：几道更深的细弧，只画一部分
	var dark := Color(Art.CRIMSON.darkened(0.38), 0.55)
	var streaks: Array = [[-1.0, 0.10, 0.50], [0.1, 0.30, 0.75], [1.0, 0.50, 0.90]]
	for s in streaks:
		var u0 := float(s[1])
		var u1 := minf(float(s[2]), p)
		if u1 <= u0:
			continue
		draw_arc(center, radius + float(s[0]), a0 + span * u0, a0 + span * u1,
			24, dark, 1.2, true)


## 羊皮纸浅底上用的文字：先画一层暗色描边，再画本色，保证对比度。
func _ink_text(pos: Vector2, txt: String, size: int, col: Color, bold := false,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	for off in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, 0)]:
		Art.text(self, pos + off, txt, size, Color(0.10, 0.06, 0.02, 0.55), bold, align, width)
	Art.text(self, pos, txt, size, col, bold, align, width)


## 宝物栏里第 i 件宝物的格子（和 _draw_top_bars 的排法是同一套）。
func _treasure_slot_rect(i: int) -> Rect2:
	var y := TOP_BAR_H + (TREASURE_BAR_H - TREASURE_ICON) * 0.5
	return Rect2(24.0 + float(i) * (TREASURE_ICON + 10.0), y, TREASURE_ICON, TREASURE_ICON)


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
	if int(RunState.chapter) > 1:
		_ink_text(Vector2(150, gy + 6.0), "第 %d 关" % int(RunState.chapter), 15,
			Art.CREAM, true)

	# 第二栏：50% 的纯遮罩（没有底色），宝物直接摆上去
	var bar2 := Rect2(0, TOP_BAR_H, W, TREASURE_BAR_H)
	draw_rect(bar2, Color(0, 0, 0, TOP_BAR_ALPHA), true)

	_refresh_treasure_texs()
	var slot := 0
	for id in RunState.treasures:
		var key := String(id)
		if _treasure_tex.has(key):
			draw_texture_rect(_treasure_tex[key], _treasure_slot_rect(slot), false)
		slot += 1

func _draw_hint() -> void:
	_ink_text(Vector2(0, 792), "点击发光的站点：进战斗，或进酒馆休息 / 招募", 12,
		Color("f9f0d8", 0.96), false, HORIZONTAL_ALIGNMENT_CENTER, W)


# ---- 酒馆 ----

## 整屏铺一张事件卡原图（按「填满」缩放，上下多出来的几像素裁掉），
## 再补上顶部栏和底部压暗，给选项框垫底。
func _draw_event_card(tex: Texture2D) -> void:
	var ts := tex.get_size()
	var s := maxf(W / ts.x, H / ts.y)
	var dw := ts.x * s
	var dh := ts.y * s
	draw_texture_rect(tex, Rect2((W - dw) * 0.5, (H - dh) * 0.5, dw, dh), false)
	# 整屏铺图会把顶部栏盖掉：图上再画一遍，金币栏和宝物栏照常可见
	_draw_top_bars()
	Art.gradient(self, Rect2(0, 600, W, 300), Color(0.03, 0.02, 0.05, 0.0),
		Color(0.03, 0.02, 0.05, 0.74), 30)


func _draw_event_panel() -> void:
	var kind := _event_kind()
	var thorns := kind == "thorns"
	var priest := kind == "priest"
	var tex := _campfire_tex
	if thorns:
		tex = _thorn_tex
	elif priest:
		tex = _priest_tex
	if tex != null:
		_draw_event_card(tex)
	else:
		# 没有事件卡图时退回原来的小面板
		Art.round_rect(self, Rect2(0, 0, W, H), 0.0, Color(0.02, 0.01, 0.05, 0.55))
		var p := _event_panel_rect()
		Art.round_rect(self, p, 22.0, Color(Art.PANEL_HI, 0.98), Color("f0a04a"), 2.0)
		Art.round_rect(self, p.grow(-8.0), 16.0, Color(0, 0, 0, 0), Color("f0a04a", 0.15), 1.0)
		var title := "遗留的篝火"
		var desc := "火还没熄，旁边留着旧营地的痕迹。"
		if thorns:
			title = "荆棘金币"
			desc = "荆棘丛里散落着金币。"
		elif priest:
			title = "路过的牧师"
			desc = "一位路过的牧师愿意为你们治疗，只要一点香火钱。"
		Art.text(self, Vector2(p.position.x, p.position.y + 20), title, 30, Color("f0a04a"),
			true, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
		Art.text(self, Vector2(p.position.x, p.position.y + 58), desc, 12,
			Art.MUTED, false, HORIZONTAL_ALIGNMENT_CENTER, p.size.x)
	# 最下方两行选项框
	if thorns:
		_draw_event_choice(_event_top_rect(), "全队减10血，得到110金币")
		_draw_event_choice(_event_bottom_rect(), "离开")
	elif priest:
		var can_pay := RunState.can_pay_priest()
		var pay_label := "支付%d金币（全队回复%d%%血量）" % [
			RunState.PRIEST_GOLD, int(round(RunState.PRIEST_HEAL * 100.0))]
		if not can_pay:
			pay_label += "　金币不足"
		_draw_event_choice(_event_choice_rect(0), pay_label, can_pay)
		_draw_event_choice(_event_choice_rect(1), "接受馈赠（获得一个物品）")
		_draw_event_choice(_event_choice_rect(2), "离开")
	else:
		_draw_event_choice(_event_top_rect(), "取暖（全队回复30%血量）")
		_draw_event_choice(_event_bottom_rect(), "加固行囊（全队生命上限+5）")


const CAMP_EDGE := Color("f0a04a")       # 篝火事件卡选项框的暖橙描边
const CAMP_EDGE_HOT := Color("ffd98a")   # 悬停时的亮边


## 事件卡选项框：深色底板 + 暖橙描边，一行靠左的文字；enabled = false 时压暗、点了没反应。
func _draw_event_choice(r: Rect2, label: String, enabled: bool = true) -> void:
	var hot := enabled and r.has_point(get_local_mouse_position())
	var pulse := 0.5 + 0.5 * sin(_t * 3.2)
	if hot:
		# 悬停光晕：外圈三层，越往外越淡，带一点呼吸
		for i in 3:
			Art.round_rect(self, r.grow(3.0 + i * 4.0), 17.0 + i * 3.0, Color(0, 0, 0, 0),
				Color(CAMP_EDGE, (0.26 - i * 0.07) * (0.7 + 0.3 * pulse)), 2.0)
	# 投影 + 底板
	Art.round_rect(self, Rect2(r.position + Vector2(0, 5), r.size), 14.0, Color(0, 0, 0, 0.42))
	var fill := Color(0.07, 0.05, 0.09, 0.88)
	var edge := Color(CAMP_EDGE, 0.66)
	var ink := Art.CREAM
	if hot:
		fill = Color(0.17, 0.11, 0.13, 0.94)
		edge = CAMP_EDGE_HOT
		ink = Color("fff6e0")
	elif not enabled:
		# 点不动的选项：底板、描边和文字都压暗
		fill = Color(0.05, 0.04, 0.06, 0.72)
		edge = Color(CAMP_EDGE, 0.26)
		ink = Color(Art.CREAM, 0.45)
	Art.round_rect(self, r, 14.0, fill, edge, 2.2 if hot else 1.6)
	Art.round_rect(self, r.grow(-5.0), 10.0, Color(0, 0, 0, 0), Color(Art.CREAM, 0.10), 1.0)
	# 一行文字：靠左（左边留一点内边距），按字体实际高度在框里垂直居中
	var f := Art.font(true)
	var ty := r.position.y + (r.size.y - f.get_ascent(18) - f.get_descent(18)) * 0.5
	Art.text(self, Vector2(r.position.x + 28.0, ty), label, 18,
		ink, true, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 56.0)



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
	var more := RunState.can_enter_next_chapter()
	var title := "第 %d 关 完 成" % int(RunState.chapter)
	if not more:
		title = "全 部 通 关"
	Art.text(self, Vector2(r.position.x, r.position.y + 32), title, 40, Art.GOLD, true,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 100), "本关 15 个站点全部通过",
		14, Art.CREAM, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Art.text(self, Vector2(r.position.x, r.position.y + 138),
		("点击进入第 %d 关（队伍 / 宝物 / 物品 / 金币保留）" % (int(RunState.chapter) + 1))
			if more else "点击任意处再来一次",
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
