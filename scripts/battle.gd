class_name Battle
extends Node
## 战斗数据与规则。
## 31×25 棋盘（横向更宽，方便拉出阵型）；按速度降序决定行动顺序；移动最远 3 格（曼哈顿距离的菱形）；攻击相邻 1 格。

signal turn_started(unit: UnitData)
signal round_started(round_no: int)
signal moved(unit: UnitData, from_cell: Vector2i, to_cell: Vector2i)
signal pushed(unit: UnitData, from_cell: Vector2i, to_cell: Vector2i)
signal attacked(attacker: UnitData, defender: UnitData, damage: int)
signal crit_hit(attacker: UnitData, defender: UnitData, damage: int)
signal dodged(attacker: UnitData, defender: UnitData, from_cell: Vector2i, to_cell: Vector2i)
signal died(unit: UnitData)
signal talent_gained(unit: UnitData, atk: int)
signal splashed(attacker: UnitData, target: UnitData, damage: int)
signal skill_used(unit: UnitData, atk: int)
signal charge_cast(unit: UnitData, target: UnitData, damage: int, pushed: bool)
signal roar_cast(unit: UnitData)
signal roar_hit(attacker: UnitData, target: UnitData, damage: int, stunned: bool)
signal quake_cast(unit: UnitData, hits: Array)   # 石头人「震撼」：周围八格
signal slash_cast(unit: UnitData, target: UnitData, damage: int, bleeding: bool)
signal bled(unit: UnitData, damage: int)
signal shield_gained(unit: UnitData, amount: int)
signal round_strike(unit: UnitData, target: UnitData)
signal burned(unit: UnitData, target: UnitData, damage: int)
signal slowed(unit: UnitData, target: UnitData, turns: int)
signal warcry_cast(unit: UnitData, buffed: Array)
signal leap_cast(unit: UnitData, target: UnitData, from_cell: Vector2i, to_cell: Vector2i,
	damage: int)
signal skill_atk_gained(unit: UnitData, atk: int)
signal heavy_cleave_cast(unit: UnitData, target: UnitData, damage: int, stunned: bool)
signal howl_cast(unit: UnitData, buffed: Array)
signal berserk_cast(unit: UnitData)
signal defend_cast(unit: UnitData, target: UnitData, damage: int, shield: int)
signal axe_throw_cast(unit: UnitData, targets: Array, damages: Array)
signal rend_cast(unit: UnitData, target: UnitData, damage: int)
signal stun_cast(attacker: UnitData, target: UnitData, damage: int)
signal stun_skipped(unit: UnitData)
signal fortify_cast(unit: UnitData, shield: int)
signal whirlwind_cast(unit: UnitData, hits: Array)
signal rapid_cast(unit: UnitData, hits: Array)
signal aim_cast(unit: UnitData, target: UnitData, damage: int)
signal finished(player_won: bool)
signal treasure_fx(id: String)   # 某件宝物的机制刚刚生效（给界面播特效用）
signal fossil_cast(unit: UnitData, spawned: UnitData, rock: Vector2i)   # 森林石头人「化石」
signal moss_cast(unit: UnitData, targets: Array, heals: Array)          # 森林石头人「苔藓」
signal claw_cast(unit: UnitData, dir: Vector2i, hits: Array)               # 白虎「飞爪」
signal flee_cast(unit: UnitData)                                              # 白虎「飞走」
signal tiger_roar_cast(unit: UnitData)   # 白虎「虎啸」
signal obstacles_changed()   # 障碍变了（石头被变成石头人）

const GRID_X := 31          # 棋盘列数
const GRID_Y := 25          # 棋盘行数
const MOVE_RANGE := 3            # 默认行动范围：曼哈顿距离 ≤ 3 的菱形（24 格）
static var crit_disabled := false   # 测试用：关掉暴击随机
static var dodge_disabled := false  # 测试用：关掉闪避随机
const CRIT_BASE := 5              # 基础暴击率（%）
# 关底 BOSS「哥布林将军」
const GENERAL_CRIT := 10           # 暴击率（%）
const WARCRY_RANGE := 4
const WARCRY_PCT := 25
const WARCRY_TURNS := 3
const WARCRY_CD := 4
const LEAP_RANGE := 4
const LEAP_MULT := 1.5
const LEAP_CD := 4
const CLAW_PCT := 60             # 白虎「飞爪」：伤害 = 攻击的 60%
const CLAW_BLEED := 35           # 飞爪：流血概率（%）
const CLAW_BLEED_TURNS := 3      # 飞爪：流血持续回合（沿用刀手「劈砍」那套流血）
const CLAW_BLEED_PCT := 3        # 飞爪：每次流血扣最大生命的百分比
const CLAW_CD := 5               # 飞爪：冷却 5 回合
const HOWL_ATK := 3              # 狼骑兵「嚎叫」：范围内的狼 +3 攻
const HOWL_TURNS := 5            # 嚎叫：持续 5 回合
const HOWL_RANGE := 5            # 嚎叫：范围 5 格
const HOWL_CD := 4               # 嚎叫：冷却 4 回合
const TIGER_ROAR_ATK := 4         # 白虎「虎啸」：攻击 +4
const TIGER_ROAR_CRIT := 15       # 虎啸：暴击率 +15%
const TIGER_ROAR_TURNS := 4       # 虎啸：持续 4 回合
const TIGER_ROAR_CD := 6          # 虎啸：冷却 6 回合
const FORTIFY_PCT := 70           # 盾兵「叠甲」：护甲 = 攻击的 70%

const DODGE_BASE := 10            # 我方角色初始闪避（%）
const SPLASH_BASE := 20           # 法师天赋「溅射」基础比例（%）
const ICE_SLOW_RANGE := 3        # 寒冰宝石半径
const ICE_SLOW_PCT := 30         # 减速比例（%）
const ICE_SLOW_TURNS := 2        # 减速持续回合
const THIEF_DODGE := 15           # 哥布林刺客自带闪避（%）
const WOLF_DODGE := 20            # 狼的闪避（%）
const RIDER_DODGE := 15           # 哥布林狼骑兵的闪避（%）
const CRIT_PROMO := 10            # 我方转职后暴击率（%）
const CRIT_ELITE := 10            # 精英敌人暴击率（%）
const CRIT_MULT := 1.5            # 暴击伤害倍率
const REND_VULN_TURNS := 2        # 撕裂：易伤持续 2 回合
const ATTACK_RANGE := 1          # 近战默认攻击范围
## 近战只能打上下左右，四个斜角打不到（射程 1 的剑士/哥布林/野狗都一样）。
const ATTACK_DIAGONAL := false

const TREE_COUNT := 18
const ROCK_COUNT := 9
var obstacles: Array[Vector2i] = []
var rocks: Array[Vector2i] = []


## 可移动到的相对坐标：曼哈顿距离 1~move（move=3 时 24 格，move=2 时 12 格）。
static func move_offsets(move := MOVE_RANGE) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-move, move + 1):
		for dx in range(-move, move + 1):
			var d := absi(dx) + absi(dy)
			if d >= 1 and d <= move:
				out.append(Vector2i(dx, dy))
	return out


class UnitData:
	var id: StringName
	var kind := "goblin"     # 造型：swordsman / archer / goblin / dog
	var display: String
	var team: int          # 0 = 我方，1 = 敌方
	var max_hp: int
	var hp: int
	var atk: int
	var spd: int
	var attack_range := 1
	var move_range := MOVE_RANGE
	var party_index := -1
	var level := 1
	var talent := ""          # 天赋：perseverance = 毅力（剑士）
	var atk_mult := 1.0       # 本场战斗的攻击加成，每回合结束 +0.1
	var skill := ""           # 主动技能：rage = 愤怒（野猪）
	var skill_charges := 1    # 技能还能用几次（野猪默认 2）
	var rage_amount := 3      # 愤怒一次加多少攻击
	var rage_locked := false  # 本回合用了技能，不能再攻击
	var roar_ready := false   # 咆哮已就绪：下一次攻击 +30% 且可能眩晕
	var berserk_turns := 0    # 狂暴剩余回合（伤害 +40%、速度 +3）
	var atk_buff := 0         # 被「嚎叫」加的攻击
	var atk_buff_turns := 0   # 加攻剩余回合
	var skill2 := ""          # 第二个主动技能（目前只有狼骑兵的嚎叫）
	var skill2_cd := 0
	var skill2_cd_max := 0
	var bleed_turns := 0      # 流血剩余回合（每次行动结束掉血）
	var bleed_pct := 3        # 每次流血扣最大生命的百分比
	var skill_cd := 0         # 主动技能剩余冷却（回合）
	var skill_cd_max := 0     # 主动技能冷却上限
	var crit := CRIT_BASE     # 暴击率（%）
	var crit_mult := CRIT_MULT  # 暴击伤害倍率（默认 1.5，长弓 +0.3）
	var dodge := 0            # 闪避率（%，只有普攻会闪）
	var last_one_dmg := 0     # 场上只剩一个敌人时的伤害加成（%）
	var round_end_attack := 0 # 黄金牙齿：每轮结束时额外攻击一次
	var range_dmg_per_tile := 0  # 黄金箭头：每 1 格距离伤害 +N%
	var skill_dmg := 0           # 戒指：技能伤害 +N%
	var splash_pct := 0          # 法杖：溅射伤害百分比（0 = 用基础 20%）
	var round_end_burn := 0      # 地狱烈火：回合结束灼烧周围 8 格的伤害百分比
	var round_end_slow := 0      # 寒冰宝石：回合结束减速附近敌人
	var slow_turns := 0          # 剩余减速回合
	var atk_pct := 0             # 战吼：攻击 +N%（%）
	var atk_pct_turns := 0       # 战吼剩余回合
	var slow_pct := 0            # 减速比例（%）
	var damage_reduce := 0    # 受到伤害减免（%）
	var turn_end_shield := 0  # 回合结束时获得「攻击 × N%」的护甲
	var skill_atk_growth := 0 # 每次造成技能伤害后，本场攻击 +N%
	var vulnerable := 0       # 易伤剩余回合数（>0 时受到的伤害 +20%）
	var prefer_backline := false  # 攻击偏好后排（哥布林弓手）
	var promo := ""          # 转职：shield = 盾兵，axe = 斧兵
	var mana_max := 0        # 气上限（转职后 12）
	var mana := 0
	var shield := 0          # 护盾：先吃伤害
	var skill_cost := 5      # 技能耗气
	var damage_bonus := 0    # 宝物加成：所有伤害 +N
	var stunned := false      # 被眩晕：下一次行动直接跳过
	var stun_cd := 0          # 眩晕斩剩余冷却
	var stun_cd_max := 2      # 眩晕斩冷却回合数
	var quake_pct := 200       # 震撼：周围八格各造成攻击力 N% 的伤害
	var skill3 := ""          # 第三个主动技能（森林石头人的「苔藓」）
	var skill3_cd := 0
	var skill3_cd_max := 0
	var moss_pct := 15        # 苔藓：回复生命上限的百分比
	var fossil_spec: Dictionary = {}   # 化石：把石头变成什么单位
	var size := 1             # 占地：1 = 1×1，2 = 2×2、3 = 3×3（cell 是左上角）
	var flee_turns := 0       # 白虎「飞走」剩余回合：闪避 +flee_dodge、移动 +flee_move
	var flee_max := 4
	var flee_dodge := 15
	var flee_move := 2
	var skill4 := ""          # 第四个主动技能（白虎的「虎啸」）
	var skill4_cd := 0
	var skill4_cd_max := 0
	var tiger_roar_turns := 0 # 白虎「虎啸」剩余回合：攻击 +tiger_roar_atk、暴击 +tiger_roar_crit
	var tiger_roar_max := 4
	var tiger_roar_atk := 4
	var tiger_roar_crit := 15
	var cell: Vector2i
	var alive := true

	## 当前速度（狂暴时 +3）
	func spd_now() -> int:
		var s := spd + (3 if berserk_turns > 0 else 0)
		if slow_turns > 0 and slow_pct > 0:
			s = maxi(1, roundi(float(s) * (1.0 - float(slow_pct) / 100.0)))
		return s


	func can_skill2() -> bool:
		return skill2 != "" and skill2_cd <= 0

	func can_skill3() -> bool:
		return skill3 != "" and skill3_cd <= 0

	func can_skill4() -> bool:
		return skill4 != "" and skill4_cd <= 0

	## 实际暴击率（「虎啸」期间 +15%）
	func crit_now() -> int:
		return crit + (tiger_roar_crit if tiger_roar_turns > 0 else 0)

	## 实际移动力（「飞走」期间 +2）
	func move_now() -> int:
		return move_range + (flee_move if flee_turns > 0 else 0)

	## 实际闪避率（「飞走」期间 +15%）
	func dodge_now() -> int:
		return dodge + (flee_dodge if flee_turns > 0 else 0)

	func can_skill() -> bool:
		return skill != "" and skill_charges != 0 and skill_cd <= 0 and stun_cd <= 0

	func _init(p_id: StringName, p_display: String, p_team: int, p_stats: Array, p_cell: Vector2i) -> void:
		id = p_id
		display = p_display
		team = p_team
		max_hp = int(p_stats[0])
		hp = max_hp
		atk = int(p_stats[1])
		spd = int(p_stats[2])
		cell = p_cell

	func hp_ratio() -> float:
		return float(hp) / float(max_hp)

	## 实际攻击力：基础攻击 × 天赋加成。伤害取整，最低 1。
	func atk_now() -> int:
		var v := float(atk + atk_buff + (tiger_roar_atk if tiger_roar_turns > 0 else 0)) * atk_mult
		if atk_pct_turns > 0 and atk_pct > 0:
			v *= (1.0 + float(atk_pct) / 100.0)
		return maxi(1, roundi(v))


var units: Array[UnitData] = []
var round_no := 0
var encounter_elite := false      # 这场是不是精英战
var elite_hp_ratio := 1.0         # 精英开场血量比例（冒险日志 0.8）
var current: UnitData = null
var moved_this_turn := false
var is_over := false

var _queue: Array[UnitData] = []
var _qi := 0
var _spawn_seq := 0        # 「化石」召唤出来的单位编号


func setup(party: Array = [], encounter: Dictionary = {}) -> void:
	units.clear()
	encounter_elite = bool(encounter.get("elite", false))
	# 我方：整支队伍按顺序站在左侧
	var ally_slots := [Vector2i(2, 12), Vector2i(2, 10), Vector2i(2, 14), Vector2i(2, 8)]
	if party.is_empty():
		party = [{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70,
			"atk": 10, "spd": 10, "range": 1}]
	for i in party.size():
		var m: Dictionary = party[i]
		var u := UnitData.new(StringName("ally_%d" % i), String(m["name"]), 0,
			[int(m["max_hp"]), int(m["atk"]), int(m["spd"])],
			ally_slots[i % ally_slots.size()])
		u.kind = String(m["job"])
		u.attack_range = int(m.get("range", 1)) + int(m.get("range_bonus", 0))
		u.last_one_dmg = int(m.get("last_one_dmg", 0))
		u.round_end_attack = int(m.get("round_end_attack", 0))
		u.range_dmg_per_tile = int(m.get("range_dmg_per_tile", 0))
		u.skill_dmg = int(m.get("skill_dmg", 0))
		u.splash_pct = int(m.get("splash_pct", 0))
		u.round_end_burn = int(m.get("round_end_burn", 0))
		u.round_end_slow = int(m.get("round_end_slow", 0))
		u.party_index = i
		u.level = int(m.get("level", 1))
		u.promo = String(m.get("promo", ""))
		u.crit = (CRIT_PROMO if u.promo != "" else CRIT_BASE) + int(m.get("crit_bonus", 0))
		u.dodge = DODGE_BASE + int(m.get("dodge", 0))
		u.damage_reduce = int(m.get("damage_reduce", 0))
		u.turn_end_shield = int(m.get("turn_end_shield", 0))
		u.skill_atk_growth = int(m.get("skill_atk_growth", 0))
		u.crit_mult = CRIT_MULT + float(m.get("crit_dmg_bonus", 0)) / 100.0
		u.mana_max = int(m.get("mana_max", 0))
		u.mana = clampi(int(m.get("mana", u.mana_max)), 0, u.mana_max)
		u.shield = 0
		u.damage_bonus = int(m.get("dmg_bonus", 0))
		if u.promo == "shield":
			u.skill = "fortify"
		elif u.promo == "axe":
			u.skill = "whirlwind"
		elif u.promo == "crossbow":
			u.skill = "rapid"
		elif u.promo == "hunter":
			u.skill = "aim"
			u.attack_range += 1
		# 剑士天赋：毅力——本次战斗中每回合结束攻击 +10%
		# 弓手天赋：远射——直线隔着单位射击时伤害 +50%（斜向不算）
		# 法师天赋：溅射——命中目标后，对目标旁边 1 格的敌人造成 25% 伤害
		if u.kind == "swordsman":
			u.talent = "perseverance"
		elif u.kind == "archer":
			u.talent = "longshot"
		elif u.kind == "mage":
			u.talent = "splash"
		u.hp = clampi(int(m["hp"]), 1, int(m["max_hp"]))
		units.append(u)

	# 混编遭遇：station 直接给出 units 列表（例如护卫 + 弓手）
	if encounter.has("units"):
		var slots := [Vector2i(22, 12), Vector2i(21, 9), Vector2i(23, 15), Vector2i(20, 14),
			Vector2i(21, 11), Vector2i(23, 13), Vector2i(20, 10), Vector2i(22, 16)]
		var slot_i := 0
		for spec in encounter["units"]:
			var sp: Dictionary = spec
			var count := clampi(int(sp.get("count", 1)), 1, 6)
			for k in count:
				var cell: Vector2i = slots[slot_i % slots.size()]
				if sp.has("cell"):
					var cc: Array = sp["cell"]
					cell = Vector2i(int(cc[0]), int(cc[1]))
				elif sp.has("cells"):
					var cs: Array = sp["cells"]
					cell = Vector2i(int(cs[slot_i % cs.size()][0]), int(cs[slot_i % cs.size()][1]))
				elif bool(sp.get("back", false)):
					cell = Vector2i(29, 12)   # 后排单位站在前排（28,12）正后方
				var u := UnitData.new(StringName("%s_%d" % [String(sp["kind"]), slot_i]),
					String(sp["name"]), 1,
					[int(sp["hp"]), int(sp["atk"]), int(sp["spd"])], cell)
				u.kind = String(sp["kind"])
				u.size = int(sp.get("size", 1))
				if sp.has("crit"):
					u.crit = int(sp["crit"])
				if sp.has("dodge"):
					u.dodge = int(sp["dodge"])
				if u.kind == "golem":
					# 普通石头人：技能「震撼」（周围八格 200% 伤害，冷却 5 回合）
					u.skill = "quake"
					u.skill_charges = -1
					u.skill_cd_max = int(sp.get("cd", 5))
					u.quake_pct = int(sp.get("quake_pct", 200))
				if u.kind == "forest_golem":
					# 森林石头人（2×2）：震撼（周围十二格）+ 化石 + 苔藓
					u.skill = "quake"
					u.skill_charges = -1
					u.skill_cd_max = int(sp.get("quake_cd", 5))
					u.quake_pct = int(sp.get("quake_pct", 200))
					u.skill2 = "fossil"
					u.skill2_cd_max = int(sp.get("fossil_cd", 10))
					u.skill3 = "moss"
					u.skill3_cd_max = int(sp.get("moss_cd", 4))
					u.moss_pct = int(sp.get("moss_pct", 15))
					var fs: Dictionary = sp.get("fossil", {})
					u.fossil_spec = fs
				if u.kind == "white_tiger":
					# 白虎（3×3）：「飞走」（接下来 4 回合闪避 +15%、移动 +2，冷却 6 回合）、
					# 「跳劈」（跳到 4 格内血量最低的敌人身边，150% 伤害，冷却 4 回合）
					# 和「飞爪」（朝一个方向挥爪，贴着那一侧的 3×3 区域，60% 伤害 + 35% 流血，冷却 5 回合）
					u.skill = "flee"
					u.skill_charges = -1
					u.skill_cd_max = int(sp.get("flee_cd", 6))
					u.flee_max = int(sp.get("flee_turns", 4))
					u.flee_dodge = int(sp.get("flee_dodge", 15))
					u.flee_move = int(sp.get("flee_move", 2))
					u.skill2 = "leap"
					u.skill2_cd_max = int(sp.get("leap_cd", LEAP_CD))
					u.skill3 = "claw"
					u.skill3_cd_max = int(sp.get("claw_cd", CLAW_CD))
					u.skill4 = "tiger_roar"
					u.skill4_cd_max = int(sp.get("tiger_roar_cd", TIGER_ROAR_CD))
					u.tiger_roar_max = int(sp.get("tiger_roar_turns", TIGER_ROAR_TURNS))
					u.tiger_roar_atk = int(sp.get("tiger_roar_atk", TIGER_ROAR_ATK))
					u.tiger_roar_crit = int(sp.get("tiger_roar_crit", TIGER_ROAR_CRIT))
				if u.kind == "wolf_rider":
					u.crit = CRIT_ELITE
					u.dodge = RIDER_DODGE
				if u.kind == "goblin_thrower":
					u.skill = "axe_throw"
					u.skill_charges = -1
					u.skill_cd_max = 3
				if u.kind == "goblin_shield":
					u.skill = "defend"
					u.skill_charges = -1
					u.skill_cd_max = 3
				if u.kind == "goblin_berserk":
					u.skill = "berserk"
					u.skill_charges = -1
					u.skill_cd_max = 4
				if u.kind == "wolf_rider":
					u.skill = "slash"
					u.skill_charges = -1
					u.skill_cd_max = 3
					u.skill2 = "howl"
					u.skill2_cd_max = HOWL_CD
				if u.kind == "goblin_axe":
					u.skill = "heavy_cleave"
					u.skill_charges = -1
					u.skill_cd_max = 4
				if u.kind == "goblin_blade":
					u.skill = "slash"
					u.skill_charges = -1
					u.skill_cd_max = 3
				if u.kind == "goblin_thief":
					u.dodge = THIEF_DODGE
					u.skill = "rend"
					u.skill_charges = -1
					u.skill_cd_max = 3
				if u.kind == "wolf":
					u.dodge = WOLF_DODGE
				u.attack_range = int(sp.get("range", 1))
				u.move_range = int(sp.get("move", MOVE_RANGE))
				u.prefer_backline = bool(sp.get("backline", false))
				if bool(sp.get("boss", false)) and u.kind == "goblin_general":
					u.skill = "warcry"
					u.skill_charges = -1
					u.skill_cd_max = WARCRY_CD
					u.skill2 = "leap"
					u.skill2_cd_max = LEAP_CD
					u.crit = GENERAL_CRIT
				units.append(u)
				slot_i += 1
		_generate_obstacles()
		return

	# 敌方：由站点决定
	var kind := String(encounter.get("kind", "goblin"))
	var e_name := String(encounter.get("name", "哥布林"))
	var e_hp := int(encounter.get("hp", 60))
	var e_atk := int(encounter.get("atk", 6))
	var e_spd := int(encounter.get("spd", 11))

	if kind == "bear_elite":
		# 一级精英：一只熊，技能「熊抱」（60% 伤害 + 自己 +3 攻）
		var be := UnitData.new(&"bear_elite", e_name, 1, [e_hp, e_atk, e_spd], Vector2i(28, 12))
		be.kind = "bear"
		be.move_range = int(encounter.get("move", MOVE_RANGE))
		be.skill = "roar"
		be.skill_charges = -1
		be.skill_cd_max = 4
		be.crit = CRIT_ELITE
		units.append(be)
	elif kind == "golem_elite":
		# 二级精英：一只石头人，移动 3 格，技能「震撼」（周围八格 200% 伤害，冷却 5 回合）
		var go := UnitData.new(&"golem_elite", e_name, 1, [e_hp, e_atk, e_spd], Vector2i(28, 12))
		go.kind = "golem"
		go.move_range = int(encounter.get("move", MOVE_RANGE))
		go.attack_range = int(encounter.get("range", 1))
		go.skill = "quake"
		go.skill_charges = -1
		go.skill_cd_max = int(encounter.get("cd", 5))
		go.quake_pct = int(encounter.get("quake_pct", 200))
		go.crit = CRIT_ELITE
		units.append(go)
	elif kind == "boars":
		# 野猪：一只，技能「愤怒」无限次（用了当回合不能普攻）
		var bo := UnitData.new(&"boar", e_name, 1, [e_hp, e_atk, e_spd], Vector2i(28, 12))
		bo.kind = "boar"
		bo.move_range = int(encounter.get("move", MOVE_RANGE))
		bo.skill = "charge"
		bo.skill_charges = -1
		bo.skill_cd_max = 3
		units.append(bo)
	elif kind == "goblin_recruit":
		# 哥布林新兵：单个，站在中右
		var g := UnitData.new(&"goblin_recruit", e_name, 1, [e_hp, e_atk, e_spd],
			Vector2i(22, 12))
		g.kind = "goblin_recruit"
		g.move_range = int(encounter.get("move", MOVE_RANGE))
		units.append(g)
	elif kind == "wolves":
		# 野狼群：两只狼，一上一下包抄
		var count := clampi(int(encounter.get("count", 2)), 1, 4)
		var slots := [Vector2i(28, 11), Vector2i(28, 13), Vector2i(27, 12), Vector2i(29, 12)]
		for i in count:
			var w := UnitData.new(StringName("wolf_%d" % i), e_name, 1,
				[e_hp, e_atk, e_spd], slots[i % slots.size()])
			w.kind = "wolf"
			w.move_range = int(encounter.get("move", MOVE_RANGE))
			units.append(w)
	elif kind == "skeletons":
		# 四级普通战斗：三只骷髅战士，一字排开站在右侧（100 血 / 攻 10 / 速 10 / 移 3 / 射 1）
		var scount := clampi(int(encounter.get("count", 3)), 1, 4)
		var sslots := [Vector2i(22, 12), Vector2i(23, 10), Vector2i(23, 14), Vector2i(24, 12)]
		for i in scount:
			var sk := UnitData.new(StringName("skeleton_%d" % i), e_name, 1,
				[e_hp, e_atk, e_spd], sslots[i % sslots.size()])
			sk.kind = "skeleton"
			sk.move_range = int(encounter.get("move", MOVE_RANGE))
			sk.attack_range = int(encounter.get("range", 1))
			units.append(sk)
	else:
		var g := UnitData.new(&"goblin", e_name, 1, [e_hp, e_atk, e_spd], Vector2i(28, 12))
		g.kind = "goblin"
		g.move_range = int(encounter.get("move", MOVE_RANGE))
		# BOSS 哥布林将军：会「眩晕斩」
		if bool(encounter.get("boss", false)):
			g.skill = "stun"
			g.stun_cd_max = int(encounter.get("stun_cd", 2))
		units.append(g)
	_generate_obstacles()


func begin() -> void:
	# 冒险日志：精英战开场时精英只剩 80% 血
	if encounter_elite:
		var r := clampf(elite_hp_ratio, 0.1, 1.0)
		if r < 1.0:
			for u in units:
				if u.team == 1:
					u.hp = maxi(1, roundi(float(u.max_hp) * r))
	round_no = 1
	is_over = false
	moved_this_turn = false
	_build_queue()
	_qi = 0
	round_started.emit(round_no)
	current = _queue[_qi]
	turn_started.emit(current)


# ---- 查询 ----

func team_units(team: int) -> Array[UnitData]:
	var out: Array[UnitData] = []
	for u in units:
		if u.alive and u.team == team:
			out.append(u)
	return out


func unit_at(cell: Vector2i) -> UnitData:
	for u in units:
		if u.alive and occupies(u, cell):
			return u
	return null


## 单位占的所有格子（size = 1 就是它自己；size = 2 是以 cell 为左上角的 2×2）。
func cells_of(u: UnitData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if u == null:
		return out
	for dy in u.size:
		for dx in u.size:
			out.append(u.cell + Vector2i(dx, dy))
	return out


func occupies(u: UnitData, cell: Vector2i) -> bool:
	if u == null or not u.alive:
		return false
	if u.size <= 1:
		return u.cell == cell
	return cell.x >= u.cell.x and cell.x < u.cell.x + u.size \
		and cell.y >= u.cell.y and cell.y < u.cell.y + u.size


## 格子 c 到单位占位的最短曼哈顿距离（0 = 就在占位里）。
func dist_to_unit(c: Vector2i, u: UnitData) -> int:
	if u == null:
		return 99999
	if u.size <= 1:
		return distance(c, u.cell)
	var best := 99999
	for o in cells_of(u):
		best = mini(best, distance(c, o))
	return best


## 格子 c 到单位占位的最短切比雪夫距离（0 = 就在占位里）。
func cheb_to_unit(c: Vector2i, u: UnitData) -> int:
	if u == null:
		return 99999
	if u.size <= 1:
		return chebyshev(c, u.cell)
	var best := 99999
	for o in cells_of(u):
		best = mini(best, chebyshev(c, o))
	return best


## 两个单位占位之间的最短曼哈顿距离。
func dist_units(a: UnitData, b: UnitData) -> int:
	if a == null or b == null:
		return 99999
	var best := 99999
	for o in cells_of(a):
		best = mini(best, dist_to_unit(o, b))
	return best


## 两个单位占位之间的最短切比雪夫距离。
func cheb_units(a: UnitData, b: UnitData) -> int:
	if a == null or b == null:
		return 99999
	var best := 99999
	for o in cells_of(a):
		best = mini(best, cheb_to_unit(o, b))
	return best


## 单位占位里离格子 c 最近的格子。
func _nearest_cell(u: UnitData, c: Vector2i) -> Vector2i:
	if u == null:
		return c
	if u.size <= 1:
		return u.cell
	var best := u.cell
	var best_d := 99999
	for o in cells_of(u):
		var d := distance(o, c)
		if d < best_d:
			best_d = d
			best = o
	return best


## 把单位整块挪到 anchor（左上角）放得下吗：出界 / 障碍 / 别的单位都不行，自己原来的格子不算。
func _footprint_free(unit: UnitData, anchor: Vector2i) -> bool:
	for dy in unit.size:
		for dx in unit.size:
			var c := anchor + Vector2i(dx, dy)
			if not in_bounds(c) or obstacles.has(c):
				return false
			var other := unit_at(c)
			if other != null and other != unit:
				return false
	return true


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID_X and cell.y < GRID_Y


## 可移动到的格子：曼哈顿距离 1~MOVE_RANGE。
## 直线：中间每一格都必须空着（不能跳人）；斜向/马步：起点两侧的「肘部」都被占时不许挤过去。
## 目标格是否被占：单位或树（树只是移动障碍，不挡远程）。
func is_blocked(cell: Vector2i) -> bool:
	return obstacles.has(cell) or unit_at(cell) != null


func reachable_cells(unit: UnitData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit.size > 1:
		# 大单位：整块占位一格一格滑过去（每一步都要整块放得下），钻不过窄缝
		var seen := {unit.cell: 0}
		var queue: Array[Vector2i] = [unit.cell]
		while not queue.is_empty():
			var c: Vector2i = queue.pop_front()
			var d: int = seen[c]
			if d >= unit.move_now():
				continue
			for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + step
				if seen.has(n) or not _footprint_free(unit, n):
					continue
				seen[n] = d + 1
				queue.append(n)
				out.append(n)
		return out
	for off in move_offsets(unit.move_now()):
		var dest: Vector2i = unit.cell + off
		if not in_bounds(dest) or is_blocked(dest):
			continue
		if off.x == 0 or off.y == 0:
			var step := Vector2i(signi(off.x), signi(off.y))
			var c := unit.cell + step
			var blocked := false
			while c != dest:
				if is_blocked(c):
					blocked = true
					break
				c += step
			if blocked:
				continue
		elif is_blocked(unit.cell + Vector2i(off.x, 0)) \
				and is_blocked(unit.cell + Vector2i(0, off.y)):
			continue
		out.append(dest)
	return out


## 随机撒一些树：避开双方出生点附近，保证开局不被堵死。
func _generate_obstacles() -> void:
	obstacles.clear()
	rocks.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_place_obstacles(rng, TREE_COUNT, false)
	_place_obstacles(rng, ROCK_COUNT, true)


## 随机撒障碍：避开双方出生点附近，保证开局不被堵死。
func _place_obstacles(rng: RandomNumberGenerator, count: int, is_rock: bool) -> void:
	var tries := 0
	var placed := 0
	while placed < count and tries < 1500:
		tries += 1
		var c := Vector2i(rng.randi_range(2, GRID_X - 3),
			rng.randi_range(2, GRID_Y - 3))
		if obstacles.has(c) or unit_at(c) != null:
			continue
		var near := false
		for u in units:
			if cheb_to_unit(c, u) <= 2:
				near = true
				break
		if near:
			continue
		obstacles.append(c)
		if is_rock:
			rocks.append(c)
		placed += 1
func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## 选目标：没有偏好时「距离最近 → 血量最低」；弓手偏好后排时「血量上限最低」。
## only_attackable = true 时只考虑当前能打到的目标。
func best_target(unit: UnitData, only_attackable := false) -> UnitData:
	if unit == null:
		return null
	var best: UnitData = null
	var best_d := 99999
	var best_hp := 99999
	for u in units:
		if u == null or not u.alive or u.team == unit.team:
			continue
		if only_attackable and not can_attack(unit, u):
			continue
		if unit.prefer_backline:
			if best == null or u.max_hp < best.max_hp:
				best = u
			continue
		var d := dist_units(unit, u)
		if best == null or d < best_d or (d == best_d and u.hp < best_hp):
			best = u
			best_d = d
			best_hp = u.hp
	return best


func can_attack(attacker: UnitData, target: UnitData) -> bool:
	if attacker == null or target == null:
		return false
	if not attacker.alive or not target.alive or attacker.team == target.team:
		return false
	# 距离按「占位之间」算：大单位（2×2）贴着的 1 格单位同样算相邻
	var d := dist_units(attacker, target)
	if d == 0:
		return false
	if attacker.attack_range <= 1:
		if ATTACK_DIAGONAL:
			return cheb_units(attacker, target) <= 1
		return d == 1
	# 远程：曼哈顿距离内即可（射程 N = 一个菱形范围）
	return d <= attacker.attack_range


func attackable(unit: UnitData) -> Array[UnitData]:
	var out: Array[UnitData] = []
	for u in units:
		if can_attack(unit, u):
			out.append(u)
	return out


func first_attackable(unit: UnitData) -> UnitData:
	for u in units:
		if can_attack(unit, u):
			return u
	return null


## 该单位能打到的所有格子（空地与敌人；不含自己与队友），用于画攻击范围。
func attack_cells(unit: UnitData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or not unit.alive:
		return out
	for y in GRID_Y:
		for x in GRID_X:
			var c := Vector2i(x, y)
			if occupies(unit, c):
				continue
			var in_range := false
			if unit.attack_range <= 1:
				in_range = (cheb_to_unit(c, unit) <= 1) if ATTACK_DIAGONAL \
					else (dist_to_unit(c, unit) == 1)
			else:
				in_range = dist_to_unit(c, unit) <= unit.attack_range
			if not in_range:
				continue
			var occupant := unit_at(c)
			if occupant != null and occupant.team == unit.team:
				continue
			out.append(c)
	return out


## 把格子写成战棋坐标，例如 (2,12) -> C13，用于战报。
func coord_name(cell: Vector2i) -> String:
	var col := ""
	if cell.x < 26:
		col = String.chr(65 + cell.x)
	else:
		col = "A" + String.chr(65 + cell.x - 26)
	return "%s%d" % [col, GRID_Y - cell.y]


# ---- 行动 ----

func perform_move(unit: UnitData, to: Vector2i) -> void:
	if unit == null or not unit.alive:
		return
	if unit.size > 1:
		if not _footprint_free(unit, to):
			return
	elif is_blocked(to):
		return
	var from := unit.cell
	unit.cell = to
	moved_this_turn = true
	moved.emit(unit, from, to)


## 同一行/列的两格之间是否有其他单位（死亡单位不算）。斜向一律返回 false。
func has_unit_between(a: UnitData, b: UnitData) -> bool:
	if a == null or b == null:
		return false
	if a.size > 1 or b.size > 1:
		return false   # 大单位没有「一条直线」可言，远射加成不触发
	if a.cell.x != b.cell.x and a.cell.y != b.cell.y:
		return false
	var step := Vector2i(signi(b.cell.x - a.cell.x), signi(b.cell.y - a.cell.y))
	var c := a.cell + step
	while c != b.cell:
		# 中间隔着单位或树，都算「隔着东西」→ 远射 +50%
		if unit_at(c) != null or obstacles.has(c):
			return true
		c += step
	return false


## 野猪技能「愤怒」：攻击 +3，本回合不能再攻击（每场可用两次）。
## 野猪的主动技能「冲撞」：120% 攻击的伤害，并把目标往后退一格。
func use_charge(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or not unit.alive or target == null or not target.alive:
		return false
	if unit.skill != "charge" or unit.rage_locked:
		return false
	if unit.skill_charges == 0 or unit.skill_cd > 0:
		return false
	if not can_attack(unit, target):
		return false
	unit.rage_locked = true
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, roundi(float(unit.atk_now()) * 1.2))
	var real := _hit(target, incoming(dmg, target))
	var pushed := push_away(target, unit.cell)
	charge_cast.emit(unit, target, real, pushed)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


## 哥布林刀手的「劈砍」：120% 伤害，50% 几率让目标流血 3 回合（冷却 3 回合）。
func cast_slash(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or not unit.alive or target == null or not target.alive:
		return false
	if unit.skill != "slash" or unit.rage_locked:
		return false
	if unit.skill_cd > 0 or not can_attack(unit, target):
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, roundi(float(unit.atk_now()) * 1.2))
	var real := _hit(target, incoming(dmg, target))
	var bleeding := false
	if target.alive and randf() < 0.5:
		target.bleed_turns = 3
		target.bleed_pct = 3
		bleeding = true
	slash_cast.emit(unit, target, real, bleeding)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


## 哥布林飞斧手的「飞斧」：4 格内最近的两名敌人各吃 80% 伤害（冷却 3 回合）。
func cast_axe_throw(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "axe_throw" or unit.rage_locked or unit.skill_cd > 0:
		return false
	# 4 格内最近的敌人，最多两个
	var pool: Array = []
	for u in units:
		if u == null or not u.alive or u.team == unit.team:
			continue
		if dist_units(unit, u) > 4:
			continue
		pool.append(u)
	if pool.is_empty():
		return false
	pool.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		return dist_units(unit, a) < dist_units(unit, b))
	var picked: Array = []
	for i in mini(2, pool.size()):
		picked.append(pool[i])
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var targets: Array = []
	var damages: Array = []
	for target in picked:
		var dmg := maxi(1, roundi(float(unit.atk_now()) * 0.8))
		var real := _hit(target, incoming(dmg, target))
		targets.append(target)
		damages.append(real)
	axe_throw_cast.emit(unit, targets, damages)
	for target in picked:
		if target.hp <= 0 and target.alive:
			target.alive = false
			died.emit(target)
	_check_finished()
	return true


## 哥布林盾兵的「防御」：100% 伤害 + 自己获得 8 点护甲（冷却 3 回合）。
func cast_defend(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or not unit.alive or target == null or not target.alive:
		return false
	if unit.skill != "defend" or unit.rage_locked:
		return false
	if unit.skill_cd > 0 or not can_attack(unit, target):
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, unit.atk_now())
	var real := _hit(target, incoming(dmg, target))
	unit.shield += 8
	defend_cast.emit(unit, target, real, 8)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


## 哥布林狂战士的「狂暴」：接下来 3 回合伤害 +40%、速度 +3（冷却 4 回合）。
func cast_berserk(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "berserk" or unit.rage_locked:
		return false
	if unit.skill_cd > 0:
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	unit.berserk_turns = 3
	berserk_cast.emit(unit)
	return true


## 哥布林狼骑兵的「嚎叫」：5 格内的狼攻击 +3，持续 5 回合（冷却 4 回合）。
func cast_howl(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill2 != "howl" or unit.skill2_cd > 0:
		return false
	unit.skill2_cd = unit.skill2_cd_max
	unit.rage_locked = true
	var buffed: Array = []
	for u in units:
		if u == unit or not u.alive or u.team != unit.team:
			continue
		if u.kind != "wolf":
			continue
		if chebyshev(u.cell, unit.cell) > HOWL_RANGE:
			continue
		u.atk_buff = HOWL_ATK
		u.atk_buff_turns = HOWL_TURNS
		buffed.append(u)
	howl_cast.emit(unit, buffed)
	return true


## 石头人的「震撼」：对周围一圈（1 格单位是八格，2×2 单位是十二格）的敌人各造成 200% 伤害，冷却 5 回合。
func cast_quake(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "quake" or unit.rage_locked or unit.skill_cd > 0:
		return false
	var targets: Array[UnitData] = []
	for u in units:
		if u.alive and u.team != unit.team and cheb_units(u, unit) == 1:
			targets.append(u)
	if targets.is_empty():
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, roundi(float(unit.atk_now()) * float(unit.quake_pct) / 100.0))
	var hits: Array = []
	for u in targets:
		var real := _hit(u, incoming(dmg, u))
		hits.append({"unit": u, "damage": real})
		if u.hp <= 0:
			u.alive = false
			died.emit(u)
	quake_cast.emit(unit, hits)
	_note_skill_damage(unit)
	_check_finished()
	return true


## 森林石头人「化石」：把离自己最近的一块石头变成一只石头人，冷却 10 回合。
func cast_fossil(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill2 != "fossil" or unit.rage_locked or unit.skill2_cd > 0:
		return false
	var rock := _nearest_rock(unit)
	if rock.x < 0:
		return false
	var spec: Dictionary = unit.fossil_spec
	unit.skill2_cd = unit.skill2_cd_max
	unit.rage_locked = true
	obstacles.erase(rock)
	rocks.erase(rock)
	var g := UnitData.new(StringName("fossil_%d" % _spawn_seq),
		String(spec.get("name", "石头人")), unit.team,
		[int(spec.get("hp", 130)), int(spec.get("atk", 10)), int(spec.get("spd", 8))], rock)
	_spawn_seq += 1
	g.kind = String(spec.get("kind", "golem"))
	g.move_range = int(spec.get("move", 3))
	g.attack_range = int(spec.get("range", 1))
	g.skill = "quake"
	g.skill_charges = -1
	g.skill_cd_max = int(spec.get("cd", 5))
	g.quake_pct = int(spec.get("quake_pct", 200))
	g.crit = int(spec.get("crit", 0))
	units.append(g)
	obstacles_changed.emit()
	fossil_cast.emit(unit, g, rock)
	return true


## 离单位最近、且没被占住的石头（场上没有石头时返回 (-1, -1)）。
func _nearest_rock(unit: UnitData) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 99999
	for c in rocks:
		if unit_at(c) != null:
			continue
		var d := dist_to_unit(c, unit)
		if d < best_d:
			best_d = d
			best = c
	return best


## 森林石头人「苔藓」：周围一圈（2×2 时是十二格）里受伤的石头人各回复 15% 生命上限，冷却 4 回合。
func cast_moss(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill3 != "moss" or unit.rage_locked or unit.skill3_cd > 0:
		return false
	var targets: Array[UnitData] = []
	for u in units:
		if u == unit or not u.alive or u.team != unit.team:
			continue
		if u.kind != "golem":
			continue
		if cheb_units(u, unit) > 1:
			continue
		if u.hp >= u.max_hp:
			continue
		targets.append(u)
	if targets.is_empty():
		return false
	unit.skill3_cd = unit.skill3_cd_max
	unit.rage_locked = true
	var heals: Array = []
	for u in targets:
		var heal := maxi(1, roundi(float(u.max_hp) * float(unit.moss_pct) / 100.0))
		u.hp = mini(u.max_hp, u.hp + heal)
		heals.append(heal)
	moss_cast.emit(unit, targets, heals)
	return true


## 白虎「飞走」：接下来 4 回合闪避 +15%、移动 +2，冷却 6 回合；用了这回合不再普攻。
func cast_flee(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "flee" or unit.rage_locked or unit.skill_cd > 0:
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	unit.flee_turns = unit.flee_max
	flee_cast.emit(unit)
	return true


## 白虎「虎啸」：接下来 4 回合攻击 +4、暴击率 +15%，冷却 6 回合；用了这回合不再普攻。
func cast_tiger_roar(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill4 != "tiger_roar" or unit.rage_locked or unit.skill4_cd > 0:
		return false
	unit.skill4_cd = unit.skill4_cd_max
	unit.rage_locked = true
	unit.tiger_roar_turns = unit.tiger_roar_max
	tiger_roar_cast.emit(unit)
	return true


## 「震撼」/「苔藓」的范围：贴着占位外圈的一整圈（1 格单位 8 格、2×2 是 12 格、3×3 是 16 格），不含自己的占位。
func ring_cells(unit: UnitData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null:
		return out
	var own := cells_of(unit)
	for dy in range(-1, unit.size + 1):
		for dx in range(-1, unit.size + 1):
			var c := unit.cell + Vector2i(dx, dy)
			if own.has(c) or not in_bounds(c):
				continue
			out.append(c)
	return out


## 「嚎叫」/「战吼」的范围：以自身为中心、切比雪夫距离 ≤ r 的所有格子（不含自己的占位）。
func radius_cells(unit: UnitData, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null:
		return out
	var own := cells_of(unit)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := unit.cell + Vector2i(dx, dy)
			if own.has(c) or not in_bounds(c):
				continue
			out.append(c)
	return out


## 白虎「飞爪」打到的格子：贴着占位 dir 那一侧、与占位对齐的一整块（3×3 白虎就是 3×3）。
func claw_cells(unit: UnitData, dir: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or dir == Vector2i.ZERO or (dir.x != 0 and dir.y != 0):
		return out
	var n := unit.size
	for i in n:                      # 沿这一侧的边走
		for j in range(1, n + 1):    # 往外数 1..n 格
			var c := Vector2i.ZERO
			if dir.x != 0:
				c = Vector2i(unit.cell.x + (n - 1 + j if dir.x > 0 else -j), unit.cell.y + i)
			else:
				c = Vector2i(unit.cell.x + i, unit.cell.y + (n - 1 + j if dir.y > 0 else -j))
			if in_bounds(c):
				out.append(c)
	return out


## 「飞爪」该朝哪个方向放：四个方向里那块 3×3 敌人最多的；一个都没有就返回 ZERO。
func claw_best_dir(unit: UnitData) -> Vector2i:
	if unit == null or not unit.alive:
		return Vector2i.ZERO
	var best := Vector2i.ZERO
	var best_n := 0
	for dir in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var seen: Array[UnitData] = []
		for c in claw_cells(unit, dir):
			var u := unit_at(c)
			if u != null and u.team != unit.team and not seen.has(u):
				seen.append(u)
		if seen.size() > best_n:
			best_n = seen.size()
			best = dir
	return best


## 白虎「飞爪」：朝 dir 方向挥爪，贴着占位那一侧的 3×3 区域里每个敌人各吃 60% 伤害，
## 各有 35% 几率流血 3 回合；冷却 5 回合，用了这回合不再普攻。
func cast_claw(unit: UnitData, dir: Vector2i) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill3 != "claw" or unit.rage_locked or unit.skill3_cd > 0:
		return false
	var targets: Array[UnitData] = []
	for c in claw_cells(unit, dir):
		var u := unit_at(c)
		if u != null and u.team != unit.team and not targets.has(u):
			targets.append(u)
	if targets.is_empty():
		return false
	unit.skill3_cd = unit.skill3_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, roundi(float(unit.atk_now()) * float(CLAW_PCT) / 100.0))
	var hits: Array = []
	for u in targets:
		var real := _hit(u, incoming(dmg, u))
		var bleeding := false
		if u.hp > 0 and randf() * 100.0 < float(CLAW_BLEED):
			u.bleed_turns = CLAW_BLEED_TURNS
			u.bleed_pct = CLAW_BLEED_PCT
			bleeding = true
		hits.append({"unit": u, "damage": real, "bleeding": bleeding})
		if u.hp <= 0:
			u.alive = false
			died.emit(u)
	claw_cast.emit(unit, dir, hits)
	_note_skill_damage(unit)
	_check_finished()
	return true


## 哥布林斧兵的「力劈」：130% 伤害，30% 几率眩晕目标（冷却 4 回合）。
func cast_heavy_cleave(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or not unit.alive or target == null or not target.alive:
		return false
	if unit.skill != "heavy_cleave" or unit.rage_locked:
		return false
	if unit.skill_cd > 0 or not can_attack(unit, target):
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, roundi(float(unit.atk_now()) * 1.3))
	var real := _hit(target, incoming(dmg, target))
	var stunned := false
	if target.alive and randf() < 0.3:
		target.stunned = true
		stunned = true
	heavy_cleave_cast.emit(unit, target, real, stunned)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


## 黄金巨斧：造成技能伤害后，本场战斗攻击 +N%。
func _note_skill_damage(unit: UnitData) -> void:
	if unit == null or unit.skill_atk_growth <= 0:
		return
	unit.atk_mult += float(unit.skill_atk_growth) / 100.0
	skill_atk_gained.emit(unit, unit.atk_now())
	treasure_fx.emit("gold_axe")


## 流血：行动结束时扣 3% 最大生命，并减少 1 回合。
func tick_bleed(unit: UnitData) -> void:
	if unit == null or not unit.alive or unit.bleed_turns <= 0:
		return
	var dmg := maxi(1, roundi(float(unit.max_hp) * float(unit.bleed_pct) / 100.0))
	unit.hp = maxi(0, unit.hp - dmg)
	unit.bleed_turns -= 1
	bled.emit(unit, dmg)
	if unit.hp <= 0:
		unit.alive = false
		died.emit(unit)
		_check_finished()


## 哥布林将军「战吼」：4 格内所有哥布林攻击 +25%，持续 3 回合，冷却 4 回合。
func cast_warcry(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "warcry" or unit.skill_cd > 0:
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var buffed: Array = []
	for u in units:
		if u == unit or not u.alive or u.team != unit.team:
			continue
		if not u.kind.begins_with("goblin"):
			continue
		if chebyshev(u.cell, unit.cell) > WARCRY_RANGE:
			continue
		u.atk_pct = WARCRY_PCT
		u.atk_pct_turns = WARCRY_TURNS
		buffed.append(u)
	warcry_cast.emit(unit, buffed)
	return true


## 以 anchor 为左上角、边长 size 的占位，到单位 other 占位的最短曼哈顿距离。
func _footprint_dist(anchor: Vector2i, size: int, other: UnitData) -> int:
	var best := 99999
	for dy in size:
		for dx in size:
			best = mini(best, dist_to_unit(anchor + Vector2i(dx, dy), other))
	return best


## 跳劈的落点：目标身边一个空位（没有就返回 (-1,-1)）。
## 大单位要整块放得下、并且整块贴住目标；有几个落点时挑离自己最近的。
func _leap_landing(unit: UnitData, target: UnitData) -> Vector2i:
	if unit.size > 1:
		var best := Vector2i(-1, -1)
		var best_d := 99999
		for dy in range(-unit.size, unit.size + 1):
			for dx in range(-unit.size, unit.size + 1):
				var c := target.cell + Vector2i(dx, dy)
				if not _footprint_free(unit, c):
					continue
				if _footprint_dist(c, unit.size, target) != 1:
					continue
				var d := distance(c, unit.cell)
				if d < best_d:
					best_d = d
					best = c
		return best
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var c: Vector2i = target.cell + d
		if not in_bounds(c) or is_blocked(c):
			continue
		if c == unit.cell:
			return c
		return c
	return Vector2i(-1, -1)


## 跳劈的目标：4 格内血量最低、且有地方落脚的敌人。
func leap_target(unit: UnitData) -> UnitData:
	if unit == null or unit.skill2 != "leap" or unit.skill2_cd > 0:
		return null
	var best: UnitData = null
	for u in units:
		if not u.alive or u.team == unit.team:
			continue
		if dist_units(unit, u) > LEAP_RANGE:
			continue
		if _leap_landing(unit, u).x < 0:
			continue
		if best == null or u.hp < best.hp:
			best = u
	return best


## 「跳劈」：跳到 4 格内血量最低的敌人身边，造成 150% 伤害，冷却 4 回合（哥布林将军、白虎、森林石头人）。
func cast_leap(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or target == null:
		return false
	if not unit.alive or not target.alive:
		return false
	if unit.skill2 != "leap" or unit.skill2_cd > 0:
		return false
	if dist_units(unit, target) > LEAP_RANGE:
		return false
	var from_cell := unit.cell
	var landing := _leap_landing(unit, target)
	if landing.x < 0:
		return false
	unit.skill2_cd = unit.skill2_cd_max
	unit.rage_locked = true
	unit.cell = landing
	var dmg: int = maxi(1, roundi(float(unit.atk_now()) * LEAP_MULT))
	var real := _hit(target, incoming(dmg, target))
	leap_cast.emit(unit, target, from_cell, landing, real)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


## 寒冰宝石：每回合结束，把 3 格内的敌人减速 2 回合（速度 -30%）。
func _ice_slows() -> void:
	for u in units:
		if not u.alive or u.round_end_slow <= 0 or is_over:
			continue
		var hit := false
		for e in units:
			if not e.alive or e.team == u.team:
				continue
			if dist_units(u, e) > ICE_SLOW_RANGE:
				continue
			e.slow_turns = ICE_SLOW_TURNS
			e.slow_pct = ICE_SLOW_PCT
			slowed.emit(u, e, ICE_SLOW_TURNS)
			hit = true
		if hit:
			treasure_fx.emit("ice_gem")


## 地狱烈火：每回合结束，灼烧周围 8 格（含斜角）的敌人，伤害 = 攻击 × N%。
func _hellfire_burns() -> void:
	for u in units:
		if not u.alive or u.round_end_burn <= 0 or is_over:
			continue
		var dmg := maxi(1, roundi(float(u.atk_now()) * float(u.round_end_burn) / 100.0))
		var hit := false
		for e in units:
			if not e.alive or e.team == u.team:
				continue
			if cheb_units(u, e) > 1:
				continue
			var real := incoming(dmg, e)
			e.hp = maxi(0, e.hp - real)
			burned.emit(u, e, real)
			hit = true
			if e.hp <= 0:
				e.alive = false
				died.emit(e)
			if is_over:
				break
		if hit:
			treasure_fx.emit("hellfire")
		_check_finished()


## 黄金牙齿：每轮结束时，对攻击范围内血量最低的敌人补一刀。
func _gold_tooth_strikes() -> void:
	for u in units:
		if not u.alive or u.round_end_attack <= 0 or is_over:
			continue
		var best: UnitData = null
		for e in units:
			if not e.alive or e.team == u.team:
				continue
			if not can_attack(u, e):
				continue
			if best == null or e.hp < best.hp:
				best = e
		if best == null:
			continue
		round_strike.emit(u, best)
		treasure_fx.emit("gold_tooth")
		perform_attack(u, best)
		_check_finished()


## 戒指：技能伤害 +N%。
func _with_skill_bonus(unit: UnitData, dmg: int) -> int:
	if unit == null or unit.skill_dmg <= 0:
		return dmg
	return maxi(1, roundi(float(dmg) * (1.0 + float(unit.skill_dmg) / 100.0)))


## 黄金箭头：按曼哈顿距离，每 1 格 +N% 伤害。
func _with_range_bonus(unit: UnitData, target: UnitData, dmg: int) -> int:
	if unit == null or target == null or unit.range_dmg_per_tile <= 0:
		return dmg
	var dist := dist_units(unit, target)
	return maxi(1, roundi(float(dmg) * (1.0 + float(unit.range_dmg_per_tile) * float(dist) / 100.0)))


## 黄金箭头在当前距离下加了多少百分比。
func range_bonus_pct(unit: UnitData, target: UnitData) -> int:
	if unit == null or target == null or unit.range_dmg_per_tile <= 0:
		return 0
	return unit.range_dmg_per_tile * dist_units(unit, target)


## 河豚：场上只剩一个敌人时，这个单位的伤害有加成。
func has_last_one_bonus(unit: UnitData) -> bool:
	if unit == null or unit.last_one_dmg <= 0:
		return false
	var alive := 0
	for u in units:
		if u.alive and u.team != unit.team:
			alive += 1
			if alive > 1:
				return false
	return alive == 1


## 把「河豚」加成算进伤害。
func _with_last_one(unit: UnitData, dmg: int) -> int:
	if not has_last_one_bonus(unit):
		return dmg
	return maxi(1, roundi(float(dmg) * (1.0 + float(unit.last_one_dmg) / 100.0)))


## 闪避的落点：远离攻击者一格。不可用（出界 / 有单位 / 障碍）时返回 (-1, -1)。
func _escape_cell(attacker: UnitData, defender: UnitData) -> Vector2i:
	var from := _nearest_cell(attacker, defender.cell)
	var away := _nearest_cell(defender, from) - from   # 大单位按离攻击者最近的那格算方向
	var step := Vector2i(signi(away.x), signi(away.y))
	if step == Vector2i.ZERO:
		return Vector2i(-1, -1)
	var dest := defender.cell + step
	if not _footprint_free(defender, dest):
		return Vector2i(-1, -1)
	return dest


## 把目标沿「远离 origin」的方向推一格；被挡住 / 出界 / 有单位时推不动。
func push_away(target: UnitData, origin: Vector2i) -> bool:
	var d := _nearest_cell(target, origin) - origin   # 大单位按离推力来源最近的那格算方向
	var step := Vector2i(signi(d.x), signi(d.y))
	if step == Vector2i.ZERO:
		return false
	var dest := target.cell + step
	if not in_bounds(dest):
		return false
	if target.size > 1:
		if not _footprint_free(target, dest):
			return false
	elif is_blocked(dest):
		return false
	var from := target.cell
	target.cell = dest
	pushed.emit(target, from, dest)
	return true

## 熊的主动技能「咆哮」：下一次攻击额外 +30% 伤害，并有 30% 几率眩晕目标。
func use_roar(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "roar" or unit.skill_cd > 0 or unit.roar_ready:
		return false
	unit.roar_ready = true
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	roar_cast.emit(unit)
	return true

func cast_rend(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or not unit.alive or target == null or not target.alive:
		return false
	if unit.skill != "rend" or unit.rage_locked:
		return false
	if unit.skill_cd > 0 or not can_attack(unit, target):
		return false
	unit.skill_cd = unit.skill_cd_max
	unit.rage_locked = true
	var dmg := maxi(1, roundi(float(unit.atk_now()) * 1.2))
	var real := _hit(target, incoming(dmg, target))
	target.vulnerable = REND_VULN_TURNS
	rend_cast.emit(unit, target, real)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


func perform_attack(attacker: UnitData, defender: UnitData) -> void:
	if is_over or not can_attack(attacker, defender):
		return
	if attacker.rage_locked:
		return
	# 闪避：只有普通攻击会被闪开（技能必中）。
	# 必须真的能往后退一格才算闪避——退路被占住/顶到边界时闪不了，照常挨打。
	if not dodge_disabled and defender.dodge_now() > 0:
		var escape := _escape_cell(attacker, defender)
		if escape.x >= 0 and randf() * 100.0 < float(defender.dodge_now()):
			var from_cell := defender.cell
			defender.cell = escape
			dodged.emit(attacker, defender, from_cell, escape)
			return
	var dmg := attacker.atk_now()
	# 弓手天赋「远射」：直线隔着单位射击时必定暴击
	var forced_crit := attacker.talent == "longshot" and has_unit_between(attacker, defender)
	dmg += attacker.damage_bonus
	var dmg_bonus_berserk := 1.0
	if attacker.berserk_turns > 0:
		dmg_bonus_berserk = 1.4
	# 熊的「咆哮」：这一击额外 +30%，并有 30% 几率眩晕
	var roared := attacker.roar_ready
	var stunned := false
	if roared:
		attacker.roar_ready = false
		dmg = roundi(float(dmg) * 1.5)
		if randf() < 0.3:
			stunned = true
	if dmg_bonus_berserk != 1.0:
		dmg = roundi(float(dmg) * dmg_bonus_berserk)
	dmg = _with_range_bonus(attacker, defender, dmg)
	dmg = _with_skill_bonus(attacker, dmg)
	dmg = _with_last_one(attacker, dmg)
	var crit := forced_crit
	if not crit and not crit_disabled:
		crit = randf() * 100.0 < float(attacker.crit_now())
	if crit:
		dmg = roundi(float(dmg) * attacker.crit_mult)
	var real := _hit(defender, incoming(dmg, defender))
	if stunned and defender.alive:
		defender.stunned = true
	if crit:
		crit_hit.emit(attacker, defender, real)
	attacked.emit(attacker, defender, real)
	if roared:
		roar_hit.emit(attacker, defender, real, stunned)
	if defender.hp <= 0:
		defender.alive = false
		died.emit(defender)
	# 法师天赋「溅射」：命中后，对目标旁边 1 格的敌人造成 20% 伤害（法杖 → 35%）
	if attacker.talent == "splash":
		var pct := float(attacker.splash_pct if attacker.splash_pct > 0 else SPLASH_BASE) / 100.0
		var splash := roundi(float(dmg) * pct)
		if splash > 0:
			for u in units:
				if u == defender or not u.alive or u.team == attacker.team:
					continue
				if cheb_units(defender, u) > 1:
					continue
				var real_splash := incoming(splash, u)
				u.hp = maxi(0, u.hp - real_splash)
				splashed.emit(attacker, u, real_splash)
				if u.hp <= 0:
					u.alive = false
					died.emit(u)
	_check_finished()


## 哥布林将军「眩晕斩」：造成 50% 伤害并让目标跳过下一次行动，冷却 2 回合。
## 扣血：先吃护盾，返回真正掉的血量。
## 易伤：受到伤害时额外 +20%（向上取整）。
func incoming(dmg: int, target: UnitData) -> int:
	var out := dmg
	if target != null and target.vulnerable > 0:
		out = roundi(float(out) * 1.2)
	if target != null and target.damage_reduce > 0:
		out = maxi(1, roundi(float(out) * (1.0 - float(target.damage_reduce) / 100.0)))
	return out


func _hit(u: UnitData, dmg: int) -> int:
	var absorbed := mini(u.shield, dmg)
	u.shield -= absorbed
	var real := dmg - absorbed
	u.hp = maxi(0, u.hp - real)
	return real


## 盾兵「叠甲」：获得「攻击 × 70%」的护甲（可叠加），耗气 5；不造成伤害，身边有没有敌人都能放。
func use_fortify(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "fortify" or unit.mana < unit.skill_cost:
		return false
	unit.mana -= unit.skill_cost
	var gain := maxi(1, roundi(float(unit.atk_now()) * float(FORTIFY_PCT) / 100.0))
	unit.shield += gain
	fortify_cast.emit(unit, gain)
	return true


## 斧兵「旋风斩」：对周围八格（含斜角）的所有敌人各造成 150% 伤害，耗气 5；身边没有敌人时不发动、不耗气。
func use_whirlwind(unit: UnitData) -> bool:
	if is_over or unit == null or not unit.alive:
		return false
	if unit.skill != "whirlwind" or unit.mana < unit.skill_cost:
		return false
	var targets: Array[UnitData] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var u := unit_at(unit.cell + Vector2i(dx, dy))
			if u != null and u.team != unit.team and not targets.has(u):
				targets.append(u)
	if targets.is_empty():
		return false
	var dmg := roundi(float(unit.atk_now()) * 1.5) + unit.damage_bonus
	var hits: Array = []
	for u in targets:
		var real := _hit(u, incoming(_with_skill_bonus(unit, dmg), u))
		hits.append({"unit": u, "damage": real})
		if u.hp <= 0:
			u.alive = false
			died.emit(u)
	unit.mana -= unit.skill_cost
	whirlwind_cast.emit(unit, hits)
	_note_skill_damage(unit)
	_check_finished()
	return true


## 弩兵「速射」：对射程内最近的两个敌人各 100% 伤害，耗气 5。
func use_rapid(unit: UnitData) -> Array:
	var hits: Array = []
	if is_over or unit == null or not unit.alive:
		return hits
	if unit.skill != "rapid" or unit.mana < unit.skill_cost:
		return hits
	var targets: Array[UnitData] = []
	for u in units:
		if u.alive and u.team != unit.team and can_attack(unit, u):
			targets.append(u)
	if targets.is_empty():
		return hits
	var from := unit.cell
	targets.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		return dist_to_unit(from, a) < dist_to_unit(from, b))
	unit.mana -= unit.skill_cost
	for i in mini(2, targets.size()):
		var t: UnitData = targets[i]
		var shot := _with_range_bonus(unit, t, unit.atk_now() + unit.damage_bonus)
		shot = _with_skill_bonus(unit, shot)
		var real := _hit(t, incoming(_with_last_one(unit, shot), t))
		hits.append({"unit": t, "damage": real})
		if t.hp <= 0:
			t.alive = false
			died.emit(t)
	rapid_cast.emit(unit, hits)
	_note_skill_damage(unit)
	_check_finished()
	return hits


## 猎人「瞄准」：单体 150% 伤害，耗气 5。
func use_aim(unit: UnitData, target: UnitData) -> bool:
	if is_over or unit == null or target == null or not unit.alive or not target.alive:
		return false
	if unit.skill != "aim" or unit.mana < unit.skill_cost:
		return false
	if not can_attack(unit, target):
		return false
	unit.mana -= unit.skill_cost
	var dmg := roundi(float(unit.atk_now()) * 1.5) + unit.damage_bonus
	dmg = _with_range_bonus(unit, target, dmg)
	dmg = _with_skill_bonus(unit, dmg)
	dmg = _with_last_one(unit, dmg)
	var real := _hit(target, incoming(dmg, target))
	aim_cast.emit(unit, target, real)
	_note_skill_damage(unit)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


func cast_stun(attacker: UnitData, target: UnitData) -> bool:
	if is_over or attacker == null or target == null:
		return false
	if not attacker.alive or not target.alive or attacker.stun_cd > 0:
		return false
	if not can_attack(attacker, target):
		return false
	attacker.stun_cd = attacker.stun_cd_max
	var dmg: int = maxi(1, roundi(float(attacker.atk_now()) * 0.5))
	var real := _hit(target, incoming(dmg, target))
	target.stunned = true
	stun_cast.emit(attacker, target, real)
	if target.hp <= 0:
		target.alive = false
		died.emit(target)
	_check_finished()
	return true


func end_turn() -> void:
	if is_over or current == null:
		return
	# 黄金头冠：行动结束获得「攻击 × N%」的护甲
	if current.turn_end_shield > 0:
		var gain := maxi(1, roundi(float(current.atk_now()) * float(current.turn_end_shield) / 100.0))
		current.shield += gain
		shield_gained.emit(current, gain)
		treasure_fx.emit("gold_crown")
	current.rage_locked = false
	# 流血：行动结束时扣血
	tick_bleed(current)
	if is_over:
		return
	_qi += 1
	_advance_turn()

## 推进到下一个能行动的单位：跳过尸体，被眩晕的单位消耗眩晕并跳过。
func _advance_turn() -> void:
	while true:
		while _qi < _queue.size() and not _queue[_qi].alive:
			_qi += 1
		if _qi >= _queue.size():
			# 先结算这一轮结束时该衰减的状态（易伤 / 冷却 / 减速）
			_apply_round_talents()
			# 黄金牙齿：轮末额外攻击
			_gold_tooth_strikes()
			# 地狱烈火：轮末灼烧
			_hellfire_burns()
			# 寒冰宝石：轮末减速
			_ice_slows()
			if is_over:
				return
			round_no += 1
			_build_queue()
			round_started.emit(round_no)
			_qi = 0
			if _queue.is_empty():
				return
		var nxt: UnitData = _queue[_qi]
		if nxt.stunned:
			nxt.stunned = false
			stun_skipped.emit(nxt)
			_qi += 1
			continue
		current = nxt
		moved_this_turn = false
		turn_started.emit(current)
		return


# ---- 内部 ----

## 回合结束结算天赋：毅力（剑士）每回合 +10% 攻击，整场战斗内累积。
func _apply_round_talents() -> void:
	for u in units:
		if u.vulnerable > 0:
			u.vulnerable -= 1
		if u.skill_cd > 0:
			u.skill_cd -= 1
		if u.skill2_cd > 0:
			u.skill2_cd -= 1
		if u.skill3_cd > 0:
			u.skill3_cd -= 1
		if u.skill4_cd > 0:
			u.skill4_cd -= 1
		if u.tiger_roar_turns > 0:
			u.tiger_roar_turns -= 1
		if u.flee_turns > 0:
			u.flee_turns -= 1
		if u.berserk_turns > 0:
			u.berserk_turns -= 1
		if u.atk_buff_turns > 0:
			u.atk_buff_turns -= 1
			if u.atk_buff_turns == 0:
				u.atk_buff = 0
		if u.stun_cd > 0:
			u.stun_cd -= 1
		if u.slow_turns > 0:
			u.slow_turns -= 1
			if u.slow_turns == 0:
				u.slow_pct = 0
		if u.atk_pct_turns > 0:
			u.atk_pct_turns -= 1
			if u.atk_pct_turns == 0:
				u.atk_pct = 0
		if not u.alive or u.talent != "perseverance":
			continue
		u.atk_mult += 0.1
		talent_gained.emit(u, u.atk_now())


func _build_queue() -> void:
	var alive: Array[UnitData] = []
	for u in units:
		if u.alive:
			alive.append(u)
	alive.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		if a.spd_now() == b.spd_now():
			return a.team < b.team
		return a.spd_now() > b.spd_now())
	_queue = alive


func _check_finished() -> void:
	var allies := 0
	var enemies := 0
	for u in units:
		if not u.alive:
			continue
		if u.team == 0:
			allies += 1
		else:
			enemies += 1
	if enemies == 0:
		is_over = true
		finished.emit(true)
	elif allies == 0:
		is_over = true
		finished.emit(false)
