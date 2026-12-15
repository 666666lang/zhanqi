class_name UnitView
extends Node2D
## 一个单位的手绘卡通形象 + 血条 + 待机/攻击/受击/阵亡动画。
## 全部用矢量图元绘制，不依赖任何贴图，方便随时改配色和造型。

var kind := "swordsman"
var promo := ""
## 玩家职业优先用 assets/units 里的像素立绘；没有就回退到矢量画法
static var _tex_cache: Dictionary = {}

## 迷你小人动画表：行号 + 帧数（素材来自 gameMaker/素材/mini，32×32 一格）。
const MINI := {
	"swordsman": {"file": "swordsman", "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "hurt": [4, 3], "death": [5, 4]},
	"shield": {"file": "shield", "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "hurt": [5, 3], "death": [6, 4]},
	"axe": {"file": "axe", "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "hurt": [4, 3], "death": [5, 5]},
	"archer": {"file": "archer", "idle": [0, 4], "walk": [1, 6], "attack": [2, 3], "hurt": [5, 3], "death": [6, 4]},
	"hunter": {"file": "archer", "idle": [0, 4], "walk": [1, 6], "attack": [2, 3], "hurt": [5, 3], "death": [6, 4]},
	"crossbow": {"file": "crossbow", "idle": [0, 4], "walk": [1, 6], "attack": [3, 10], "hurt": [5, 3], "death": [6, 4]},
	"mage": {"file": "mage", "idle": [0, 4], "walk": [1, 6], "attack": [2, 3], "hurt": [6, 2], "death": [7, 9]},
	"bear": {"file": "bear", "scale": 3.2, "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "skill": [5, 10], "hurt": [6, 2], "death": [7, 4]},
	"boar": {"file": "boar", "scale": 3.0, "idle": [0, 4], "walk": [1, 4], "attack": [3, 5], "hurt": [4, 2], "death": [5, 4]},
	"goblin_thrower": {"file": "goblin_thrower", "idle": [0, 4], "walk": [1, 6], "attack": [3, 5], "hurt": [4, 2], "death": [5, 6]},
	"goblin_shield": {"file": "goblin_shield", "idle": [0, 4], "walk": [1, 6], "attack": [3, 5], "hurt": [5, 2], "death": [6, 6]},
	"goblin_berserk": {"file": "goblin_berserk", "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "hurt": [7, 2], "death": [8, 4]},
	"goblin_general": {"file": "goblin_general", "scale": 4.0, "idle": [0, 4], "walk": [1, 6],
		"attack": [3, 5], "skill": [4, 5], "hurt": [6, 2], "death": [7, 6]},
	"wolf_rider": {"file": "wolf_rider", "scale": 3.2, "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "hurt": [4, 2], "death": [5, 4]},
	"goblin_axe": {"file": "goblin_axe", "idle": [0, 4], "walk": [1, 6], "attack": [3, 6], "hurt": [5, 2], "death": [6, 4]},
	"goblin_blade": {"file": "goblin_blade", "idle": [0, 4], "walk": [1, 6], "attack": [3, 5], "hurt": [4, 2], "death": [5, 6]},
	"goblin_thief": {"file": "goblin_thief", "idle": [0, 4], "walk": [1, 6], "attack": [3, 4], "hurt": [5, 2], "death": [6, 4]},
	"goblin_recruit": {"file": "goblin_recruit", "idle": [0, 4], "walk": [1, 6], "attack": [3, 4], "hurt": [4, 2], "death": [5, 4]},
	"goblin_warrior": {"file": "goblin_recruit", "idle": [0, 4], "walk": [1, 6], "attack": [3, 4], "hurt": [4, 2], "death": [5, 4]},
	"wolf": {"file": "wolf", "scale": 3.2, "idle": [0, 4], "walk": [1, 6], "attack": [3, 5], "hurt": [6, 2], "death": [7, 4]},
	"golem": {"file": "golem", "scale": 4.6, "idle": [0, 4], "walk": [1, 8], "attack": [3, 5],
		"skill": [4, 5], "hurt": [5, 2], "death": [6, 7]},
	# 森林石头人：2×2 的 BOSS，精灵和石头人同一套帧位，放大到约 4 格高
	"forest_golem": {"file": "forest_golem", "scale": 7.0, "idle": [0, 4], "walk": [1, 8],
		"attack": [3, 5], "skill": [4, 5], "hurt": [5, 2], "death": [6, 7]},
	# 白虎：3×3 的 BOSS，精灵表是 11×7 格、每格 48×32（比 32×32 宽一格）
	"white_tiger": {"file": "white_tiger", "fw": 48, "fh": 32, "scale": 5.4,
		"idle": [0, 4], "walk": [1, 6], "attack": [3, 8], "skill": [4, 11],
		"hurt": [5, 2], "death": [6, 6]},
	# 骷髅弓箭手（四级普通战斗）：源素材 Minifolks 不死族 Without Outline/MiniSkeletonArcher.png
	# 10×7 格各 32px：待机 0 行 4 帧、行走 1 行 6 帧、攻击（放箭）3 行 10 帧、受击 5 行 3 帧、倒地 6 行 6 帧
	"skeleton_archer": {"file": "skeleton_archer", "idle": [0, 4], "walk": [1, 6],
		"attack": [3, 10], "hurt": [5, 3], "death": [6, 6]},
	# 骷髅战士（四级普通战斗）：源素材 Minifolks 不死族 Without Outline/MiniSkeleton.png
	# 6×6 格各 32px：待机 0 行 4 帧、行走 1 行 6 帧、攻击 3 行 5 帧、受击 4 行 4 帧、倒地 5 行 6 帧
	"skeleton": {"file": "skeleton", "idle": [0, 4], "walk": [1, 6], "attack": [3, 5],
		"hurt": [4, 4], "death": [5, 6]},
}
const MINI_FPS := {"idle": 6.0, "walk": 8.4, "attack": 16.0, "hurt": 14.0, "death": 12.0}
const MINI_SCALE := 3.8
static var _sheet_cache: Dictionary = {}

var _mini_key := ""
var _sheet: Texture2D
var _anim := "idle"
var _anim_t := 0.0
var _anim_f := 0
var _anim_fps := 0.0        # >0 时覆盖 MINI_FPS 里该动作的帧率
var _anim_oneshot := false
var _anim_hold := false

var team := 0
var hp_ratio := 1.0
var mana_ratio := 0.0
var has_mana := false
var is_active := false
## BOSS（哥布林将军）体型略大一点；不再画皇冠。
func _is_general() -> bool:
	return kind == "goblin_general"
var vuln_turns := 0       # 易伤剩余回合（>0 时头顶挂红色标记）
var bleed_turns := 0      # 流血剩余回合
var berserk_turns := 0    # 狂暴剩余回合
var slow_turns := 0       # 减速剩余回合

## 造型按 56px 格子绘制，25×25 棋盘用 48px 格子，整体缩到 0.85。
const ART_SCALE := 0.85

var _t := 0.0
var _phase := 0.0
var _facing := 1.0
var _bob := 0.0
var _hop := 0.0
var _lunge := Vector2.ZERO
var _shake := Vector2.ZERO
var _flash := 0.0
var _slash := 0.0
var _death := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_phase = randf() * TAU


var _redraw_clock := 0.0


func _process(delta: float) -> void:
	_t += delta
	_bob = sin(_t * 2.2 + _phase) * 1.3 if _death <= 0.0 else 0.0
	_advance_anim(delta)
	# 呼吸动画 20Hz 足够，避免每帧重画所有单位
	_redraw_clock += delta
	if _redraw_clock >= 0.05:
		_redraw_clock = 0.0
		queue_redraw()


func setup(p_kind: String, p_team: int, facing: float) -> void:
	kind = p_kind
	team = p_team
	_facing = facing


func team_color() -> Color:
	return Art.TEAM_ALLY if team == 0 else Art.TEAM_ENEMY


func face_toward(delta_cell: Vector2i) -> void:
	if delta_cell.x != 0:
		_facing = 1.0 if delta_cell.x > 0 else -1.0


# ---- 动画 ----

func set_hp(ratio: float, animate := true) -> void:
	if animate:
		create_tween().tween_method(_set_hp_ratio, hp_ratio, ratio, 0.28)
	else:
		hp_ratio = ratio


## 蓝条（气）。maxi 为 0 的角色不显示蓝条。
func set_mana(value: int, value_max: int) -> void:
	has_mana = value_max > 0
	var r := 0.0 if value_max <= 0 else clampf(float(value) / float(value_max), 0.0, 1.0)
	if not is_equal_approx(r, mana_ratio):
		mana_ratio = r
		queue_redraw()


func play_move(target: Vector2, dur := 0.35) -> void:  # 每格 0.35s，行走动画按此时长自动同步
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_set_anim("walk")
	var tab := _mini_table()
	if not tab.is_empty() and tab.has("walk"):
		_anim_fps = float(int(tab["walk"][1])) / maxf(0.05, dur)
	tw.tween_property(self, "position", target, dur)
	tw.parallel().tween_method(_set_hop, 9.0, 0.0, dur)
	await tw.finished
	_anim_fps = 0.0
	_set_anim("idle")


## 主动技能动画（有 skill 行就用它，否则用攻击）。
func play_skill() -> void:
	var tab := _mini_table()
	if not tab.is_empty() and tab.has("skill"):
		_set_anim("skill", true)
	else:
		_set_anim("attack", true)


## 做一份「残影」：和当前动画帧一模一样的静态贴图（挂在调用方给的父节点里）。
func make_ghost() -> Node2D:
	var root := Node2D.new()
	root.position = position
	var tab := _mini_table()
	if _sheet == null or tab.is_empty():
		return root
	var a: Array = tab.get(_anim, tab["idle"])
	var row := int(a[0])
	var idx := clampi(_anim_f, 0, int(a[1]) - 1)
	var ms := float(tab.get("scale", MINI_SCALE))
	var fw := float(tab.get("fw", 32))
	var fh := float(tab.get("fh", 32))
	var atlas := AtlasTexture.new()
	atlas.atlas = _sheet
	atlas.region = Rect2(idx * fw, row * fh, fw, fh)
	var spr := Sprite2D.new()
	spr.texture = atlas
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(-ms if _facing < 0 else ms, ms)
	spr.position = Vector2(fw * 0.5 * ms if _facing < 0 else -fw * 0.5 * ms,
		-(fh - 1.0) * ms)
	root.add_child(spr)
	return root


func play_attack(dir: Vector2) -> void:
	_set_anim("attack", true)
	var tw := create_tween()
	tw.tween_method(_set_lunge, Vector2.ZERO, dir * 15.0, 0.09) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_lunge, dir * 15.0, Vector2.ZERO, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func play_hurt() -> void:
	_set_anim("hurt", true)
	_slash = 1.0
	create_tween().tween_method(_set_flash, 0.9, 0.0, 0.26)
	create_tween().tween_method(_set_slash, 1.0, 0.0, 0.20)
	var tw := create_tween()
	var offsets := [Vector2(4, -1), Vector2(-4, 1), Vector2(3, 0), Vector2(-2, 0), Vector2.ZERO]
	for o in offsets:
		tw.tween_method(_set_shake, _shake, o, 0.04)


func play_death() -> void:
	_set_anim("death", true, true)
	create_tween().tween_method(_set_death, 0.0, 1.0, 0.55) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.95).timeout
	visible = false


func _set_hp_ratio(v: float) -> void:
	hp_ratio = v


func _set_hop(v: float) -> void:
	_hop = v


func _set_lunge(v: Vector2) -> void:
	_lunge = v


func _set_shake(v: Vector2) -> void:
	_shake = v


func _set_flash(v: float) -> void:
	_flash = v


func _set_slash(v: float) -> void:
	_slash = v


func _set_death(v: float) -> void:
	_death = v
	modulate.a = 1.0 - v


# ---- 绘制 ----

func _c(col: Color) -> Color:
	return col.lerp(Color("fff1dc"), _flash * 0.75)


func _draw() -> void:
	if _death >= 1.0:
		return

	# 易伤标记：头顶一个小红箭头（在单位缩放之前画，大小恒定）
	if berserk_turns > 0 and _death <= 0.0:
		Art.text(self, Vector2(-10, -48), "狂%d" % berserk_turns, 10, Color("e0503a"), true)
	if bleed_turns > 0 and _death <= 0.0:
		Art.text(self, Vector2(-10, -34), "血%d" % bleed_turns, 10, Color("d84040"), true)
	if slow_turns > 0 and _death <= 0.0:
		Art.text(self, Vector2(-10, -20), "慢%d" % slow_turns, 10, Color("7ad0e8"), true)
	if vuln_turns > 0 and _death <= 0.0:
		var c := Vector2(0, -74.0)
		Art.poly(self, PackedVector2Array([
			c + Vector2(-6, -5), c + Vector2(6, -5), c + Vector2(0, 4),
		]), Color("e0506a"))
		Art.text(self, c + Vector2(-10, -18), "伤%d" % vuln_turns, 10, Color("e0506a"), true)

	var bobbed := Vector2(0, -_hop) + _lunge + _shake + Vector2(0, _bob + _death * 8.0)
	var rot := -1.35 * _death * _facing
	var s := ART_SCALE * (1.16 if _is_general() else 1.0)

	# 脚下光环（不随镜像翻转）
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	if _death <= 0.0:
		if is_active:
			var p := 0.5 + 0.5 * sin(_t * 4.0)
			Art.ellipse(self, Vector2(0, 2), 21.0, 7.5, Color(Art.PURPLE, 0.12 + 0.06 * p))
			Art.ellipse(self, Vector2(0, 2), 21.0, 7.5, Color(0, 0, 0, 0.0), 2.2,
				Color(Art.PURPLE_SOFT, 0.6 + 0.25 * p))
		else:
			Art.ellipse(self, Vector2(0, 2), 18.0, 6.5, Color(0, 0, 0, 0.0), 1.6,
				Color(team_color(), 0.32))

	draw_set_transform(bobbed, rot, Vector2(_facing * s, s))
	var tab := _mini_table()
	if not tab.is_empty() and _sheet != null:
		var a: Array = tab.get(_anim, tab["idle"])
		var row := int(a[0])
		var cols := int(a[1])
		var idx := clampi(_anim_f, 0, cols - 1)
		var ms := float(tab.get("scale", MINI_SCALE))
		var fw := float(tab.get("fw", 32))
		var fh := float(tab.get("fh", 32))
		draw_texture_rect_region(_sheet,
			Rect2(-fw * 0.5 * ms, -(fh - 1.0) * ms, fw * ms, fh * ms),
			Rect2(idx * fw, row * fh, fw, fh))
		if promo != "":
			_draw_promo_badge()
		return
	var tex := _sprite()
	if tex != null:
		draw_texture_rect(tex, Rect2(-32, -64, 64, 64), false)
		if promo != "":
			_draw_promo_badge()
	elif kind == "swordsman":
		_draw_swordsman()
		if promo != "":
			_draw_promo_badge()
	elif kind == "archer":
		_draw_archer()
	elif kind == "goblin":
		_draw_goblin()
	elif kind == "goblin_guard":
		_draw_goblin_guard()
	elif kind == "goblin_archer":
		_draw_goblin_archer()
	elif kind == "goblin_warrior":
		_draw_goblin()
	elif kind == "goblin_general":
		_draw_goblin()
	elif kind == "wolf":
		_draw_dog()
	elif kind == "mage":
		_draw_mage()
	elif kind == "monkey":
		_draw_monkey()
	elif kind == "boar":
		_draw_boar()
	elif kind == "slime":
		_draw_slime()
	else:
		_draw_dog()
	if _slash > 0.0:
		_draw_slash()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 血条 / 气条由战斗界面统一画（分辨率跟屏幕走，缩放时也清楚）


func _draw_dog() -> void:
	var ink := Art.INK
	var fur := _c(Color("b08a5a"))        # 土黄短毛
	var fur_dark := _c(Color("7a5a38"))   # 背脊/腿
	var fur_light := _c(Color("e0c090"))  # 腹部与吻部
	var nose_col := _c(Color("2a2118"))
	var eye := _c(Color("3a2a1c"))
	var tongue := _c(Color("d06a6a"))

	Art.ellipse(self, Vector2(0, 2), 17.0, 4.5, Color(0, 0, 0, 0.42))

	# 下垂的尾巴（短、尾尖浅）
	Art.limb(self, Vector2(-13, -17), Vector2(-24, -11), 4.2, fur_dark, 2.2)
	Art.circle(self, Vector2(-24, -11), 2.6, fur_light, 1.8)

	# 身体（敦实、胸口厚）
	Art.blob(self, PackedVector2Array([
		Vector2(-15, -10), Vector2(-15, -20), Vector2(-8, -26), Vector2(4, -27),
		Vector2(12, -22), Vector2(14, -14), Vector2(6, -9), Vector2(-7, -9),
	]), fur, ink, 2.8)
	Art.poly(self, PackedVector2Array([
		Vector2(-12, -11), Vector2(10, -11), Vector2(7, -9), Vector2(-9, -9),
	]), fur_light)
	# 背脊的深色毛
	Art.poly(self, PackedVector2Array([
		Vector2(-13, -21), Vector2(-6, -26), Vector2(3, -26.5), Vector2(10, -22.5),
		Vector2(5, -23.5), Vector2(-1, -24), Vector2(-7, -23),
	]), fur_dark)

	# 四条腿（画在身体之上，才像是从肚子下面伸出来的）
	for lx in [-12.0, -6.0, 3.5, 9.0]:
		Art.round_rect(self, Rect2(lx, -9, 6.0, 9), 2.2, fur_dark, ink, 2.0)
		Art.round_rect(self, Rect2(lx - 0.6, -3, 7.6, 4.2), 2.0, fur, ink, 1.8)

	# 头（圆、吻部短）
	Art.circle(self, Vector2(14, -26), 9.0, fur, 2.6)
	Art.blob(self, PackedVector2Array([
		Vector2(19, -28), Vector2(25, -26.5), Vector2(24.5, -22.5), Vector2(19, -22),
	]), fur_light, ink, 2.2)
	Art.circle(self, Vector2(24.5, -24.2), 2.2, nose_col, 0.0)

	# 耳朵（头顶两只小三角，微微外撇）
	Art.blob(self, PackedVector2Array([
		Vector2(9, -32), Vector2(7.5, -37.5), Vector2(13, -33.5),
	]), fur_dark, ink, 2.0)
	Art.blob(self, PackedVector2Array([
		Vector2(15, -32), Vector2(16.5, -38), Vector2(20.5, -32.5),
	]), fur_dark, ink, 2.0)

	# 眼睛、嘴与舌头
	Art.circle(self, Vector2(17, -27), 1.7, eye, 0.0)
	Art.circle(self, Vector2(17.5, -27.6), 0.6, Color(1, 1, 1, 0.8), 0.0)
	Art.limb(self, Vector2(19.5, -21.8), Vector2(24, -23.2), 1.2, ink, 0.0)
	Art.blob(self, PackedVector2Array([
		Vector2(21.2, -21.6), Vector2(22.8, -21.8), Vector2(22.4, -19.6), Vector2(21.4, -19.8),
	]), tongue, ink, 1.0)


## 普通哥布林没有单独立绘，直接用哥布林战士的图。
const SPRITE_ALIAS := {"goblin": "goblin_warrior"}


## 当前单位用的迷你动画表（空 = 不用迷你）。
func _mini_table() -> Dictionary:
	var key := promo if MINI.has(promo) else kind
	if not MINI.has(key):
		return {}
	if key != _mini_key:
		_mini_key = key
		var file := String(MINI[key]["file"])
		if not _sheet_cache.has(file):
			var path := "res://assets/mini/%s.png" % file
			_sheet_cache[file] = load(path) if ResourceLoader.exists(path) else null
		_sheet = _sheet_cache[file]
	return MINI[key]


func _set_anim(name: String, oneshot := false, hold := false) -> void:
	if _anim == name and not oneshot:
		return
	_anim = name
	_anim_t = 0.0
	_anim_f = 0
	_anim_oneshot = oneshot
	_anim_hold = hold
	queue_redraw()


func _advance_anim(delta: float) -> void:
	var tab := _mini_table()
	if tab.is_empty():
		return
	_anim_t += delta
	var a: Array = tab.get(_anim, tab["idle"])
	var total := int(a[1])
	var fps := _anim_fps if _anim_fps > 0.0 else float(MINI_FPS.get(_anim, 8.0))
	var f := int(_anim_t * fps)
	if f >= total:
		if _anim_oneshot:
			if _anim_hold:
				f = total - 1
			else:
				_set_anim("idle")
				f = 0
		else:
			f = f % total
	_anim_f = f


## 取像素立绘（assets/units/<kind>.png；没放素材就返回 null，用矢量画法）。
func _sprite() -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var file_kind := String(SPRITE_ALIAS.get(kind, kind))
	var path := "res://assets/units/%s.png" % file_kind
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_tex_cache[kind] = tex
	return tex


func _draw_promo_badge() -> void:
	var c := Vector2(0, -16)
	if promo == "shield":
		# 蓝盾徽记
		Art.blob(self, PackedVector2Array([
			c + Vector2(-5, -4), c + Vector2(5, -4), c + Vector2(5, 2),
			c + Vector2(0, 7), c + Vector2(-5, 2),
		]), Color("6fa8ff"), Art.INK, 1.4)
	else:
		# 橙斧徽记
		Art.limb(self, c + Vector2(-1, 6), c + Vector2(1, -6), 2.0, Color("8a5a33"), 1.2)
		Art.blob(self, PackedVector2Array([
			c + Vector2(0, -7), c + Vector2(6, -8), c + Vector2(6, -1), c + Vector2(0, -2),
		]), Color("f0a04a"), Art.INK, 1.2)


func _draw_archer() -> void:
	var ink := Art.INK
	var tunic := _c(Color("4f7a4a"))
	var hood := _c(Color("3f623c"))
	var leather := _c(Color("5a4632"))
	var skin := _c(Color("f0c99c"))
	var bow_wood := _c(Color("8a5a33"))
	var string_col := _c(Color("e8dcc0"))
	var fletch := _c(Color("d9534f"))

	Art.ellipse(self, Vector2(0, 2), 15.0, 4.5, Color(0, 0, 0, 0.42))

	# 腿与靴
	for lx in [-7.5, 1.5]:
		Art.round_rect(self, Rect2(lx, -12, 6, 12), 2.2, leather, ink, 2.2)
	for bx in [-8.5, 1.5]:
		Art.round_rect(self, Rect2(bx, -3, 8, 4.5), 2.0, Color("463526"), ink, 2.0)

	# 箭袋（背后）
	Art.round_rect(self, Rect2(-15, -36, 8, 20), 3.0, leather, ink, 2.2)
	for ax in [-13.5, -11.5, -9.5]:
		Art.limb(self, Vector2(ax, -36), Vector2(ax - 1.0, -43), 1.6, Color("d8c8a8"), 0.0)
		Art.blob(self, PackedVector2Array([
			Vector2(ax - 1.0, -43), Vector2(ax + 1.6, -41.5), Vector2(ax - 1.0, -40.5),
		]), fletch, ink, 1.0)

	# 袍子
	Art.blob(self, PackedVector2Array([
		Vector2(-9, -34), Vector2(9, -34), Vector2(8, -13), Vector2(5, -9),
		Vector2(-5, -9), Vector2(-8, -13),
	]), tunic, ink, 2.8)
	Art.poly(self, PackedVector2Array([
		Vector2(-6, -32), Vector2(6, -32), Vector2(5, -18), Vector2(-5, -18),
	]), _c(Color("5d8a56")))
	# 腰带
	Art.round_rect(self, Rect2(-8.5, -17, 17, 4.5), 2.0, leather, ink, 2.0)
	Art.round_rect(self, Rect2(-2.2, -16.6, 4.4, 3.8), 1.2, Art.GOLD)

	# 手臂
	Art.limb(self, Vector2(-8, -31), Vector2(-11.5, -22), 4.2, tunic, 2.0)
	Art.limb(self, Vector2(8, -31), Vector2(14.5, -27), 4.2, tunic, 2.0)
	Art.circle(self, Vector2(-12, -21), 2.3, skin, 2.0)
	Art.circle(self, Vector2(15, -28), 2.3, skin, 2.0)

	# 弓（弧形 + 弦）
	var bow := PackedVector2Array()
	for i in 8:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / 7.0)
		bow.append(Vector2(16.0 + cos(a) * 5.5, -28.0 + sin(a) * 14.0))
	draw_polyline(bow, bow_wood, 2.6, true)
	draw_line(bow[0], bow[bow.size() - 1], string_col, 1.2, true)

	# 头与兜帽
	Art.circle(self, Vector2(0, -40), 8.4, skin, 2.6)
	Art.blob(self, PackedVector2Array([
		Vector2(-9, -39), Vector2(-9, -45.5), Vector2(-4.5, -50.5), Vector2(4.5, -50.5),
		Vector2(9, -45.5), Vector2(9, -39),
	]), hood, ink, 2.8)
	Art.poly(self, PackedVector2Array([
		Vector2(-8, -39), Vector2(8, -39), Vector2(7, -43), Vector2(-7, -43),
	]), _c(Color("2f4b2e")))

	# 五官
	Art.circle(self, Vector2(-3.2, -37.6), 1.3, ink, 0.0)
	Art.circle(self, Vector2(3.2, -37.6), 1.3, ink, 0.0)
	Art.limb(self, Vector2(-1.6, -33.8), Vector2(1.8, -33.8), 1.3, ink, 0.0)
	Art.limb(self, Vector2(0.4, -50.5), Vector2(2.6, -55.5), 2.4, fletch, 1.4)


func _draw_slash() -> void:
	var a := _slash
	draw_line(Vector2(-14, -46), Vector2(14, -6), Color(1, 0.96, 0.9, a * 0.55), 7.0, true)
	draw_line(Vector2(-14, -46), Vector2(14, -6), Color(1, 1, 1, a), 2.6, true)
	draw_line(Vector2(-8, -50), Vector2(18, -18), Color(1, 1, 1, a * 0.7), 1.6, true)


func _draw_swordsman() -> void:
	var ink := Art.INK
	var tan := _c(Color("d9b98e"))
	var tan_hi := _c(Color("eed9b8"))
	var tan_dark := _c(Color("bb9a70"))
	var rust := _c(Color("b5543c"))
	var skin := _c(Color("efc79c"))
	var leather := _c(Color("5f4630"))
	var steel := _c(Color("dbe3ee"))

	Art.ellipse(self, Vector2(0, 2), 16.0, 4.8, Color(0, 0, 0, 0.42))

	# 腿与靴
	for lx in [-7.5, 1.5]:
		Art.round_rect(self, Rect2(lx, -13, 6, 13), 2.6, tan_dark, ink, 2.6)
	for bx in [-8.5, 1.5]:
		Art.round_rect(self, Rect2(bx, -3.5, 8, 5), 2.2, leather, ink, 2.4)

	# 躯干
	Art.blob(self, PackedVector2Array([
		Vector2(-10, -38), Vector2(10, -38), Vector2(8, -13), Vector2(-8, -13),
	]), tan, ink, 3.0)

	# 前襟战袍（锈红，形成色块对比）
	Art.blob(self, PackedVector2Array([
		Vector2(-5, -36), Vector2(5, -36), Vector2(6, -16), Vector2(0, -19), Vector2(-6, -16),
	]), rust, ink, 2.4)

	# 腰带与扣
	Art.round_rect(self, Rect2(-8.5, -16, 17, 4.6), 2.0, leather, ink, 2.2)
	Art.round_rect(self, Rect2(-2.4, -15.6, 4.8, 3.8), 1.2, Art.GOLD)

	# 肩甲
	for side in [-1.0, 1.0]:
		Art.circle(self, Vector2(10.2 * side, -36), 5.6, tan_dark, 2.8)
		Art.circle(self, Vector2(10.2 * side, -36), 1.5, Art.GOLD, 0.0)

	# 手臂
	Art.limb(self, Vector2(-9, -34), Vector2(-13.5, -24), 4.6, tan_dark, 2.2)
	Art.limb(self, Vector2(9, -34), Vector2(14, -26), 4.6, tan, 2.2)
	Art.circle(self, Vector2(-13.8, -23), 2.5, skin, 2.2)
	Art.circle(self, Vector2(14.3, -25), 2.5, skin, 2.2)

	# 盾
	Art.ellipse(self, Vector2(-17, -27), 7.6, 9.6, tan_hi, 3.0)
	Art.ellipse(self, Vector2(-17, -27), 5.4, 7.0, tan_dark, 0.0)
	Art.circle(self, Vector2(-17, -27), 2.4, Art.GOLD, 2.0)
	Art.circle(self, Vector2(-17, -33.5), 1.1, Art.GOLD, 0.0)
	Art.circle(self, Vector2(-17, -20.5), 1.1, Art.GOLD, 0.0)

	# 剑
	Art.blob(self, PackedVector2Array([
		Vector2(15.2, -26.8), Vector2(19.4, -29.2), Vector2(26.6, -48.6), Vector2(22.4, -50.4),
	]), steel, ink, 2.4)
	Art.limb(self, Vector2(17.6, -30.4), Vector2(24.6, -46.4), 1.0, Color(1, 1, 1, 0.8), 0.0)
	Art.limb(self, Vector2(12.6, -28.2), Vector2(19.6, -31.8), 3.0, Art.GOLD, 2.0)
	Art.limb(self, Vector2(14.6, -25.6), Vector2(16.6, -27.8), 3.0, leather, 1.8)
	Art.circle(self, Vector2(13.6, -24.4), 1.9, Art.GOLD, 2.0)

	# 头
	Art.circle(self, Vector2(0, -44), 9.2, skin, 3.0)

	# 头盔
	Art.blob(self, PackedVector2Array([
		Vector2(-9.6, -44.5), Vector2(-9.6, -50), Vector2(-5, -55.5), Vector2(5, -55.5),
		Vector2(9.6, -50), Vector2(9.6, -44.5),
	]), tan_hi, ink, 3.0)
	Art.round_rect(self, Rect2(-10.6, -47.2, 21.2, 3.2), 1.6, tan_dark, ink, 2.0)

	# 五官
	Art.circle(self, Vector2(-4.0, -41.4), 1.5, ink, 0.0)
	Art.circle(self, Vector2(4.0, -41.4), 1.5, ink, 0.0)
	Art.circle(self, Vector2(-4.6, -42.0), 0.55, Color(1, 1, 1, 0.9), 0.0)
	Art.circle(self, Vector2(3.4, -42.0), 0.55, Color(1, 1, 1, 0.9), 0.0)
	Art.limb(self, Vector2(-1.8, -37.2), Vector2(1.8, -37.2), 1.4, ink, 0.0)

	# 盔缨
	Art.blob(self, PackedVector2Array([
		Vector2(-1.5, -54.5), Vector2(-6.0, -61.5), Vector2(-14.5, -64.0),
		Vector2(-13.0, -57.5), Vector2(-5.0, -52.5),
	]), rust, ink, 2.2)
	Art.poly(self, PackedVector2Array([
		Vector2(-3.0, -56.5), Vector2(-8.0, -61.0), Vector2(-12.0, -61.5), Vector2(-6.0, -55.0),
	]), Art.GOLD)


func _draw_mage() -> void:
	var ink := Art.INK
	var robe := _c(Color("5b4a8a"))
	var robe_hi := _c(Color("7a6ab0"))
	var robe_dark := _c(Color("44346b"))
	var skin := _c(Color("f0c99c"))
	var beard := _c(Color("d8d2e4"))
	var wood := _c(Color("6b4a2f"))
	var orb := _c(Color("c9a6ff"))

	Art.ellipse(self, Vector2(0, 2), 15.0, 4.5, Color(0, 0, 0, 0.42))

	# 长袍
	Art.blob(self, PackedVector2Array([
		Vector2(-10, -36), Vector2(10, -36), Vector2(9, -12), Vector2(6, -7),
		Vector2(-6, -7), Vector2(-9, -12),
	]), robe, ink, 2.8)
	Art.poly(self, PackedVector2Array([
		Vector2(-4, -34), Vector2(4, -34), Vector2(3, -10), Vector2(-3, -10),
	]), robe_hi)
	Art.limb(self, Vector2(-9, -10), Vector2(-6, -7), 2.4, robe_dark, 0.0)
	Art.limb(self, Vector2(9, -10), Vector2(6, -7), 2.4, robe_dark, 0.0)

	# 头
	Art.circle(self, Vector2(0, -40), 8.4, skin, 2.6)
	Art.circle(self, Vector2(-3.4, -42), 1.2, ink, 0.0)
	Art.circle(self, Vector2(3.4, -42), 1.2, ink, 0.0)
	# 胡子
	Art.blob(self, PackedVector2Array([
		Vector2(-7.5, -39), Vector2(7.5, -39), Vector2(5, -31), Vector2(0, -27.5),
		Vector2(-5, -31),
	]), beard, ink, 2.2)

	# 尖帽
	Art.ellipse(self, Vector2(0, -46.5), 13.5, 3.6, robe_dark, 2.2, ink, 20)
	Art.blob(self, PackedVector2Array([
		Vector2(-8.5, -47), Vector2(8.5, -47), Vector2(5.5, -57), Vector2(-1.5, -62),
		Vector2(-5.5, -56),
	]), robe, ink, 2.6)
	Art.limb(self, Vector2(-8.5, -47.5), Vector2(8.5, -47.5), 2.6, Art.GOLD, 1.2)

	# 法杖与宝珠
	Art.limb(self, Vector2(14, -52), Vector2(13, -6), 2.6, wood, 1.6)
	Art.circle(self, Vector2(14, -54.5), 5.4, Color(Art.PURPLE, 0.22), 0.0, Art.INK, 16)
	Art.circle(self, Vector2(14, -54.5), 3.2, orb, 1.6, ink, 18)
	Art.circle(self, Vector2(13.2, -55.6), 1.0, Color(1, 1, 1, 0.85), 0.0)
	Art.circle(self, Vector2(12.8, -30), 2.3, skin, 2.0)


func _draw_boar() -> void:
	var ink := Art.INK
	var fur := _c(Color("6b4a2f"))
	var fur_dark := _c(Color("4a2f1c"))
	var snout_col := _c(Color("c08a7a"))
	var tusk := _c(Color("f0e6d0"))
	var eye := _c(Color("d05040"))

	Art.ellipse(self, Vector2(0, 2), 17.0, 4.5, Color(0, 0, 0, 0.42))

	# 小卷尾
	Art.limb(self, Vector2(-15, -20), Vector2(-20, -17), 1.8, fur_dark, 1.4)

	# 身体
	Art.blob(self, PackedVector2Array([
		Vector2(-16, -9), Vector2(-16, -21), Vector2(-7, -27), Vector2(5, -28),
		Vector2(13, -24), Vector2(16, -13), Vector2(10, -8), Vector2(-8, -8),
	]), fur, ink, 2.8)

	# 四条短腿（画在身体之上，才像从肚子下面伸出来）
	for lx in [-12.0, -5.0, 3.5, 10.0]:
		Art.round_rect(self, Rect2(lx, -9, 6.0, 9), 2.2, fur_dark, ink, 2.0)
		Art.round_rect(self, Rect2(lx - 0.6, -3, 7.4, 4.0), 2.0, fur, ink, 1.8)

	# 背上的硬鬃（一排三角，沿背脊戳出来）
	for i in 5:
		var bx := -12.0 + i * 5.5
		Art.poly(self, PackedVector2Array([
			Vector2(bx, -23.5), Vector2(bx + 2.2, -30.0), Vector2(bx + 4.4, -23.0),
		]), fur_dark)

	# 头与吻部
	Art.circle(self, Vector2(13, -22), 8.2, fur, 2.6)
	Art.round_rect(self, Rect2(17, -25, 6.5, 6.5), 3.0, snout_col, ink, 2.0)
	Art.circle(self, Vector2(21.0, -23.6), 0.9, ink, 0.0)
	Art.circle(self, Vector2(21.0, -21.2), 0.9, ink, 0.0)

	# 獠牙
	Art.blob(self, PackedVector2Array([
		Vector2(18.5, -20), Vector2(20.5, -18.2), Vector2(19.5, -21.5),
	]), tusk, ink, 1.0)
	Art.blob(self, PackedVector2Array([
		Vector2(22.5, -20), Vector2(24.5, -18.2), Vector2(23.5, -21.5),
	]), tusk, ink, 1.0)

	# 耳朵与红眼
	Art.blob(self, PackedVector2Array([
		Vector2(8, -28), Vector2(7, -33), Vector2(11.5, -29.5),
	]), fur_dark, ink, 1.8)
	Art.circle(self, Vector2(14, -26), 1.6, eye, 0.0)


func _draw_monkey() -> void:
	var ink := Art.INK
	var fur := _c(Color("8a5a3a"))
	var fur_dark := _c(Color("5f3d26"))
	var face := _c(Color("d9b98a"))
	var stone := _c(Color("9a97b0"))

	Art.ellipse(self, Vector2(0, 2), 13.0, 4.0, Color(0, 0, 0, 0.42))

	# 卷起来的长尾巴
	Art.limb(self, Vector2(-7, -17), Vector2(-15, -21), 2.6, fur, 1.8)
	Art.limb(self, Vector2(-15, -21), Vector2(-18, -31), 2.2, fur, 1.6)
	Art.limb(self, Vector2(-18, -31), Vector2(-13, -36), 1.8, fur, 1.4)

	# 身体
	Art.blob(self, PackedVector2Array([
		Vector2(-8, -9), Vector2(-8, -23), Vector2(0, -27), Vector2(7, -23),
		Vector2(8, -11), Vector2(3, -7), Vector2(-3, -7),
	]), fur, ink, 2.6)
	Art.ellipse(self, Vector2(0, -14), 5.0, 6.5, face)

	# 腿与脚
	for lx in [-6.0, 2.5]:
		Art.round_rect(self, Rect2(lx, -9, 4.5, 9), 2.0, fur_dark, ink, 2.0)
		Art.round_rect(self, Rect2(lx - 0.5, -2.5, 5.5, 3.5), 1.8, fur_dark, ink, 1.8)

	# 手臂：左臂垂下，右臂举石头
	Art.limb(self, Vector2(-5, -21), Vector2(-11, -15), 3.2, fur, 2.0)
	Art.circle(self, Vector2(-11.5, -14), 2.2, face, 1.6)
	Art.limb(self, Vector2(5, -21), Vector2(11, -26), 3.2, fur, 2.0)
	Art.circle(self, Vector2(12, -27), 2.2, face, 1.6)
	Art.blob(self, PackedVector2Array([
		Vector2(11.2, -30.5), Vector2(15.2, -31.5), Vector2(15.8, -28.3), Vector2(12.0, -27.6),
	]), stone, ink, 1.6)

	# 头
	Art.circle(self, Vector2(0, -33), 8.6, fur, 2.6)
	Art.ellipse(self, Vector2(1.5, -32), 5.4, 6.2, face)
	# 耳朵
	for ex in [-8.5, 8.5]:
		Art.circle(self, Vector2(ex, -35), 3.6, fur, 2.0)
		Art.circle(self, Vector2(ex, -35), 1.7, face, 0.0)

	# 眼睛与嘴
	Art.circle(self, Vector2(-1.6, -34), 1.3, ink, 0.0)
	Art.circle(self, Vector2(4.2, -34), 1.3, ink, 0.0)
	Art.limb(self, Vector2(0.5, -29), Vector2(4.5, -29.5), 1.2, ink, 0.0)


func _draw_slime() -> void:
	var ink := Art.INK
	var body := _c(Color("5fbf9a"))
	var body_dark := _c(Color("3f8a6c"))
	var body_hi := _c(Color("a8f0d8"))

	Art.ellipse(self, Vector2(0, 2), 15.0, 4.5, Color(0, 0, 0, 0.42))

	# 软泥身体（圆顶）
	Art.blob(self, PackedVector2Array([
		Vector2(-14, -2), Vector2(-13.5, -16), Vector2(-8, -28), Vector2(0, -32),
		Vector2(8, -28), Vector2(13.5, -16), Vector2(14, -2), Vector2(8, 2),
		Vector2(-8, 2),
	]), body, ink, 2.8)
	# 底部阴影
	Art.blob(self, PackedVector2Array([
		Vector2(-12, -6), Vector2(12, -6), Vector2(13, -2), Vector2(8, 2),
		Vector2(-8, 2), Vector2(-13, -2),
	]), body_dark, ink, 2.2)
	# 高光
	Art.ellipse(self, Vector2(-5.5, -23), 4.2, 3.0, Color(body_hi, 0.8))
	Art.circle(self, Vector2(-10, -18), 1.6, Color(1, 1, 1, 0.45), 0.0)

	# 眼睛与嘴
	for ex in [-5.0, 5.0]:
		Art.circle(self, Vector2(ex, -19), 2.6, ink, 0.0)
		Art.circle(self, Vector2(ex + 0.8, -19.8), 0.9, Color(1, 1, 1, 0.9), 0.0)
	Art.limb(self, Vector2(-3, -13), Vector2(3, -13), 1.6, ink, 0.0)


func _draw_goblin_guard() -> void:
	# 护卫：哥布林 + 钢盔 + 圆盾
	_draw_goblin()
	var ink := Art.INK
	var steel := _c(Color("cfd8e6"))
	Art.ellipse(self, Vector2(0, -44.5), 11.0, 5.8, steel, 2.6, ink, 24)
	Art.round_rect(self, Rect2(-1.6, -45.5, 3.2, 7.0), 1.2, steel, ink, 1.6)
	Art.circle(self, Vector2(-19.5, -20), 7.2, steel, 2.6, ink, 24)
	Art.circle(self, Vector2(-19.5, -20), 2.2, Art.GOLD, 1.2, ink, 16)


func _draw_goblin_archer() -> void:
	# 弓手：哥布林 + 短弓 + 箭袋
	_draw_goblin("bow")
	var ink := Art.INK
	var leather := _c(Color("6b4a2f"))
	Art.round_rect(self, Rect2(-22, -33, 7, 15), 3.0, leather, ink, 2.2)
	for ax in [-21.0, -18.5]:
		Art.limb(self, Vector2(ax, -33), Vector2(ax - 0.8, -39), 1.4, Color("d8c8a8"), 0.0)
		Art.blob(self, PackedVector2Array([
			Vector2(ax - 0.8, -39), Vector2(ax + 1.2, -37.6), Vector2(ax - 0.8, -36.8),
		]), _c(Color("d9534f")), ink, 1.0)


func _draw_goblin(weapon := "dagger") -> void:
	var ink := Art.INK
	var green := _c(Color("7cb342"))
	var green_hi := _c(Color("93c94f"))
	var green_dark := _c(Color("557d2c"))
	var belly := _c(Color("b4d97a"))
	var leather := _c(Color("6b4a2f"))
	var steel := _c(Color("dbe3ee"))
	var cream := _c(Color("fff7e6"))

	Art.ellipse(self, Vector2(0, 2), 14.0, 4.2, Color(0, 0, 0, 0.42))

	# 脚与腿
	for fx in [-7.5, 7.5]:
		Art.ellipse(self, Vector2(fx, 0), 5.0, 3.0, green_dark, 2.2)
	for lx in [-8.0, 1.0]:
		Art.round_rect(self, Rect2(lx, -8, 6, 8), 2.2, green_dark, ink, 2.2)

	# 身体
	Art.blob(self, PackedVector2Array([
		Vector2(-9.5, -8), Vector2(9.5, -8), Vector2(10.5, -20), Vector2(6, -25),
		Vector2(-6, -25), Vector2(-10.5, -20),
	]), green, ink, 3.0)
	Art.ellipse(self, Vector2(0, -15), 6.0, 5.2, belly)

	# 腰布
	Art.blob(self, PackedVector2Array([
		Vector2(-10, -9), Vector2(10, -9), Vector2(8, -15), Vector2(-8, -15),
	]), leather, ink, 2.4)
	Art.round_rect(self, Rect2(2.4, -13.2, 5.2, 3.0), 1.2, Art.GOLD, ink, 1.2)

	# 手臂
	Art.limb(self, Vector2(-9, -21), Vector2(-16, -12), 4.6, green, 2.2)
	Art.limb(self, Vector2(9, -21), Vector2(16, -29), 4.6, green, 2.2)
	Art.circle(self, Vector2(-16.3, -11), 2.6, green_dark, 2.2)
	Art.circle(self, Vector2(16.3, -30), 2.6, green, 2.2)

	if weapon == "dagger":
		# 匕首
		Art.blob(self, PackedVector2Array([
			Vector2(17.0, -31.0), Vector2(20.6, -33.0), Vector2(26.6, -45.6), Vector2(23.0, -47.2),
		]), steel, ink, 2.2)
		Art.limb(self, Vector2(19.0, -34.0), Vector2(25.2, -44.4), 0.9, Color(1, 1, 1, 0.8), 0.0)
		Art.limb(self, Vector2(14.8, -30.0), Vector2(20.8, -32.8), 2.8, Art.GOLD, 1.8)
	elif weapon == "bow":
		# 短弓（哥布林弓手）
		var bow_pts := PackedVector2Array()
		for i in 7:
			var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / 6.0)
			bow_pts.append(Vector2(16.5 + cos(a) * 4.8, -30.0 + sin(a) * 12.0))
		draw_polyline(bow_pts, _c(Color("8a5a33")), 2.4, true)
		draw_line(bow_pts[0], bow_pts[bow_pts.size() - 1], _c(Color("e8dcc0")), 1.2, true)

	# 头
	Art.circle(self, Vector2(0, -36.5), 12.0, green_hi, 3.0)
	Art.ellipse(self, Vector2(-4.0, -43.0), 5.0, 3.2, Color(1, 1, 1, 0.10))

	# 耳朵
	Art.blob(self, PackedVector2Array([
		Vector2(-10, -40), Vector2(-20.5, -48), Vector2(-9, -31),
	]), green_hi, ink, 2.6)
	Art.blob(self, PackedVector2Array([
		Vector2(10, -40), Vector2(20.5, -48), Vector2(9, -31),
	]), green_hi, ink, 2.6)
	Art.poly(self, PackedVector2Array([
		Vector2(-11, -39.5), Vector2(-17.5, -44.5), Vector2(-10, -33),
	]), Color(belly, 0.55))
	Art.poly(self, PackedVector2Array([
		Vector2(11, -39.5), Vector2(17.5, -44.5), Vector2(10, -33),
	]), Color(belly, 0.55))

	# 眉毛、眼睛
	Art.limb(self, Vector2(-8.6, -42.6), Vector2(-2.6, -40.8), 2.4, ink, 0.0)
	Art.limb(self, Vector2(8.6, -42.6), Vector2(2.6, -40.8), 2.4, ink, 0.0)
	for ex in [-5.0, 5.0]:
		Art.ellipse(self, Vector2(ex, -38.0), 4.0, 3.6, cream)
		Art.circle(self, Vector2(ex + 0.6, -37.8), 1.8, ink, 0.0)
		Art.circle(self, Vector2(ex - 0.4, -39.0), 0.7, Color(1, 1, 1, 0.95), 0.0)

	# 鼻子
	Art.blob(self, PackedVector2Array([
		Vector2(-1.5, -36.0), Vector2(4.0, -34.4), Vector2(0, -32.0),
	]), green_dark, ink, 1.8)

	# 嘴与獠牙
	draw_polyline(PackedVector2Array([
		Vector2(-6.6, -31.0), Vector2(-2.8, -28.8), Vector2(2.8, -28.8), Vector2(6.6, -31.0),
	]), ink, 2.0, true)
	Art.blob(self, PackedVector2Array([
		Vector2(-3.4, -29.3), Vector2(-2.2, -26.8), Vector2(-1.0, -29.4),
	]), cream, ink, 1.2)
	Art.blob(self, PackedVector2Array([
		Vector2(1.0, -29.4), Vector2(2.2, -26.8), Vector2(3.4, -29.3),
	]), cream, ink, 1.2)
