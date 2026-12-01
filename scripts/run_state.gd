extends Node
## 一次远征的进度、队伍与路线数据。
## 作为 Autoload 注册（project.godot → [autoload] RunState），在场景切换间保持状态。

const NODE_COUNT := 16
const MAX_PARTY := 4             # 剑士 + 最多 3 名招募成员
const TAVERN_HEAL_RATIO := 0.25  # 进入酒馆：全员回复 25% 生命上限
const BREAD_TAVERN_HEAL := 0.10   # 面包：进酒馆额外回复 10% 生命上限
const COOKIE_SHOP_HEAL := 0.15    # 曲奇：进商店时全队回复 15% 生命上限
const CAKE_BOSS_HEAL := 0.25     # 蛋糕：进 BOSS 战时全队回复 25% 生命上限
const PORTFOLIO_ELITE_HP := 0.8   # 冒险日志：精英敌人开战 80% 血

# 金币：普通战斗 / 精英战斗的掉落区间
const START_GOLD := 100            # 开局自带的金币

const GOLD_NORMAL_MIN := 25
const GOLD_NORMAL_MAX := 35
const GOLD_ELITE_MIN := 45
const GOLD_ELITE_MAX := 55
const GOLD_ICON := "res://assets/ui/gold.png"

# 商店：随机摆 6 件宝物，每件 150 金币
const SHOP_STATION := 14          # 第 15 站固定是商店
const SHOP_STOCK := 6
const SHOP_PRICE := 120
const TAVERN_STATIONS := [4, 9]   # 第 5 站和第 10 站固定是酒馆

# 职业表：剑士近战 1 格，弓手 5 格，法师 3 格且带溅射；行动范围都是 2 格。
const JOBS := {
	"swordsman": {"name": "剑士", "hp": 70, "atk": 10, "spd": 10, "range": 1},
	"archer": {"name": "弓手", "hp": 40, "atk": 8, "spd": 9, "range": 5},
	"mage": {"name": "法师", "hp": 40, "atk": 15, "spd": 8, "range": 3},
}

# 一级普通战斗（第 1～4 站）：两只野狼
# 一级精英（只在第 2～4 站出现，每局最多一次）：一只熊
const BEAR_HP := 70
const BEAR_ATK := 9
const BEAR_SPD := 7
const BEAR_ROAR_MULT := 0.5       # 咆哮：下一次攻击额外 +50% 伤害
const BEAR_ROAR_STUN := 30        # 并且 30% 几率眩晕目标
const BEAR_ROAR_CD := 4           # 咆哮冷却 4 回合
const BEAR_XP := 24
const ELITE_STATIONS := [1, 2, 3] # 一级精英：第 2～4 站
const ELITE2_STATIONS := [5, 6, 7, 8]  # 二级精英：第 6～9 站

# 二级精英：哥布林狼骑兵 + 3 条狼
const RIDER_HP := 80
const RIDER_ATK := 9
const RIDER_SPD := 12
const RIDER_XP := 36
const HOWL_ATK := 2               # 嚎叫：范围内狼 +2 攻
const HOWL_TURNS := 3             # 持续 3 回合
const HOWL_RANGE := 3             # 范围 3 格
const HOWL_CD := 4                # 冷却 4 回合

# 三级普通战斗：哥布林狂战士 + 2 个哥布林新兵
const BERSERK_HP := 80
const BERSERK_ATK := 10
const BERSERK_SPD := 9
const BERSERK_XP := 36
const BERSERK_MULT := 0.4         # 狂暴：额外 40% 伤害
const BERSERK_SPD_BONUS := 3      # 狂暴：+3 速度
const BERSERK_TURNS := 3          # 持续 3 回合
const BERSERK_CD := 4             # 冷却 4 回合

# 三级普通战斗的另一套：哥布林盾兵 + 3 个刺客
const SHIELD_HP := 70
const SHIELD_ATK := 8
const SHIELD_SPD := 8
const DEFEND_SHIELD := 8          # 防御：获得 8 点护甲
const DEFEND_CD := 3              # 冷却 3 回合

# 三级阵容之三：飞斧手（远程 3 格，会「飞斧」）
const THROWER_HP := 60
const THROWER_ATK := 9
const THROWER_SPD := 9
const THROWER_RANGE := 3
const AXE_MULT := 0.8             # 飞斧：80% 伤害
const AXE_RANGE := 4              # 掷斧范围 4 格
const AXE_TARGETS := 2            # 打最近的两名敌人
const AXE_CD := 3                 # 冷却 3 回合

const BOAR_HP := 40                # 一级普通战斗：一只野猪（会「冲撞」）
const BOAR_ATK := 6
const BOAR_SPD := 10
const BOAR_COUNT := 1
const GOBLIN_RECRUIT_HP := 55     # 一级普通战斗的另一种：一只哥布林新兵
const GOBLIN_RECRUIT_ATK := 5
const GOBLIN_RECRUIT_SPD := 9
const WOLF_HP := 25
const WOLF_ATK := 5
const WOLF_SPD := 14
const WOLF_COUNT := 2

# 二级普通战斗（第 6～9 站）：一个哥布林新兵 + 一个哥布林刺客
const THIEF_HP := 40
const THIEF_ATK := 8
const THIEF_SPD := 11
const THIEF_MOVE := 3
const BLADE_HP := 60              # 哥布林刀手（挥砍 + 流血）
const BLADE_ATK := 8
const BLADE_SPD := 10
# 关底 BOSS：哥布林将军（战吼 / 跳劈）
const WARRIOR_HP := 45              # 哥布林战士（BOSS 护卫）
const WARRIOR_ATK := 5
const WARRIOR_SPD := 11

const GENERAL_HP := 110
const GENERAL_ATK := 12
const GENERAL_SPD := 10
const GENERAL_CRIT := 10           # 暴击率 10%
const WARCRY_RANGE := 3            # 战吼半径 3 格
const WARCRY_PCT := 20             # 哥布林攻击 +20%
const WARCRY_TURNS := 3
const WARCRY_CD := 4
const LEAP_RANGE := 4              # 跳劈范围 4 格
const LEAP_MULT := 1.5             # 150% 伤害
const LEAP_CD := 4

const AXE_HP := 70                 # 哥布林斧兵（力劈 + 30% 眩晕）
const AXE_ATK := 7
const AXE_SPD := 9
const BLEED_TURNS := 3            # 流血持续回合
const BLEED_PCT := 3              # 每次行动结束扣 3% 最大生命

# 等级与经验：满级 5，升到下一级分别需要 10 / 20 / 30 / 40（累计 10/30/60/100）。
# 每升一级：生命上限 +10%、攻击 +10%。经验按存活人数平分。
const MAX_LEVEL := 5
const LEVEL_XP := [10, 20, 30, 40]
const TIER1_STATIONS := 4       # 第 1～4 站是一级普通战斗
const TIER2_FROM := 5           # 第 6～9 站（索引 5～8）是二级普通战斗
const TIER2_TO := 8
const TIER3_FROM := 10          # 第 11～14 站（索引 10～13）是三级普通战斗
const TIER3_TO := 13
const TIER3_XP := 36            # 三级战斗经验
const TIER1_XP := 12
const TIER2_XP := 24

# 事件（篝火 / 冒险者日志）
const CAMPFIRE_HEAL := 0.3    # 取暖：全队回复 30% 生命上限
const CAMPFIRE_HP := 5        # 加个菜：全队生命上限 +5
const JOURNAL_XP := 25        # 日志：全队 +25 经验

# 宝物：id -> {name, desc, color}
const TREASURES := {
	"iron_sword": {"name": "铁剑", "desc": "剑士暴击率 +10%", "color": "d8d8e0",
		"icon": "res://assets/treasures/iron_sword.png"},
	"chestplate": {"name": "胸甲", "desc": "剑士受到的伤害 -10%", "color": "b8b8a8",
		"icon": "res://assets/treasures/chestplate.png"},
	"big_meat": {"name": "大肉", "desc": "剑士生命值 +15%", "color": "f07a7a",
		"icon": "res://assets/treasures/big_meat.png"},
	"watermelon": {"name": "西瓜", "desc": "剑士每场战斗结束回复 10% 血量", "color": "6ad06a",
		"icon": "res://assets/treasures/watermelon.png"},
	"gold_crown": {"name": "黄金头冠", "desc": "剑士每回合结束获得攻击 15% 的护甲", "color": "f0c040",
		"icon": "res://assets/treasures/gold_crown.png"},
	"gold_axe": {"name": "黄金巨斧", "desc": "剑士每次造成技能伤害，本场战斗攻击 +10%", "color": "f5b840",
		"icon": "res://assets/treasures/gold_axe.png"},
	"longbow": {"name": "长弓", "desc": "弓手暴击伤害 +30%", "color": "c08050",
		"icon": "res://assets/treasures/longbow.png"},
	"boots": {"name": "长靴", "desc": "弓手闪避率 +15%", "color": "a8b8d0",
		"icon": "res://assets/treasures/boots.png"},
	"crossbow_gear": {"name": "弩机", "desc": "弓手射程 +1 格", "color": "b06a50",
		"icon": "res://assets/treasures/crossbow_gear.png"},
	"pufferfish": {"name": "河豚", "desc": "只剩一个敌人时弓手伤害 +20%", "color": "f08a3a",
		"icon": "res://assets/treasures/pufferfish.png"},
	"gold_tooth": {"name": "黄金牙齿", "desc": "弓手每轮结束时攻击范围内血量最低的敌人一次",
		"color": "f5d060", "icon": "res://assets/treasures/gold_tooth.png"},
	"gold_arrowhead": {"name": "黄金箭头", "desc": "弓手每相隔 1 格，伤害 +5%",
		"color": "f0c860", "icon": "res://assets/treasures/gold_arrowhead.png"},
	"cane": {"name": "拐杖", "desc": "法师暴击率 +10%", "color": "7ab0e0",
		"icon": "res://assets/treasures/cane.png"},
	"magic_hat": {"name": "魔法帽", "desc": "法师攻击力 +15%", "color": "d06ac0",
		"icon": "res://assets/treasures/magic_hat.png"},
	"ring": {"name": "戒指", "desc": "法师技能伤害 +20%", "color": "f0a860",
		"icon": "res://assets/treasures/ring.png"},
	"staff": {"name": "法杖", "desc": "法师天赋溅射伤害提高到 35%", "color": "8a9ad0",
		"icon": "res://assets/treasures/staff.png"},
	"hellfire": {"name": "地狱烈火", "desc": "法师每回合结束灼烧周围 8 格的敌人", "color": "e0502a",
		"icon": "res://assets/treasures/hellfire.png"},
	"ice_gem": {"name": "寒冰宝石", "desc": "法师每回合结束减速 3 格内敌人 2 回合", "color": "7ad0e8",
		"icon": "res://assets/treasures/ice_gem.png"},
	"bread": {"name": "面包", "desc": "进酒馆额外回复 10% 血量", "color": "d8a060",
		"icon": "res://assets/treasures/bread.png"},
	"cookie": {"name": "曲奇", "desc": "进入商店时全队回复 15% 血量", "color": "d0a060",
		"icon": "res://assets/treasures/cookie.png"},
	"cake": {"name": "蛋糕", "desc": "进入 BOSS 战全队回复 25% 血量", "color": "f0e0d0",
		"icon": "res://assets/treasures/cake.png"},
	"portfolio": {"name": "冒险日志", "desc": "精英战开始时精英只有 80% 血量", "color": "b0a080",
		"icon": "res://assets/treasures/portfolio.png"},
}

## 锁住的宝物：功能依赖还没做出来的系统，暂时不放进宝箱池。
const LOCKED_TREASURES := []              # 暂时没有锁住的宝物（曲奇已随商店开放）

## 精英战开始时，敌人血量打几折（有「冒险日志」时为 0.8，否则 1.0）。
func elite_start_hp_ratio() -> float:
	return PORTFOLIO_ELITE_HP if has_treasure("portfolio") else 1.0
const IRON_SWORD_CRIT := 10        # 铁剑：剑士暴击率 +10%
const CHESTPLATE_DR := 10          # 胸甲：剑士受到伤害 -10%
const BIG_MEAT_HP_MULT := 1.15     # 大肉：剑士生命上限 +15%
const WATERMELON_HEAL := 0.1       # 西瓜：剑士战后回复 10% 生命上限
const CROWN_SHIELD_PCT := 15       # 黄金头冠：回合结束获得攻击 15% 的护甲
const GOLD_AXE_ATK_GROWTH := 10    # 黄金巨斧：每次技能伤害后本场攻击 +10%
const LONGBOW_CRIT_DMG := 30       # 长弓：弓手暴击伤害 +30%（1.5 → 1.8 倍）
const BOOTS_DODGE := 15           # 长靴：弓手闪避率 +15%
const CROSSBOW_GEAR_RANGE := 1     # 弩机：弓手射程 +1 格
const PUFFERFISH_DMG := 20        # 河豚：只剩一个敌人时弓手伤害 +20%
const GOLD_TOOTH_STRIKE := 1      # 黄金牙齿：每轮结束额外攻击一次
const GOLD_ARROWHEAD_PER_TILE := 5  # 黄金箭头：每 1 格距离伤害 +5%
const CANE_CRIT := 10             # 拐杖：法师暴击率 +10%
const MAGIC_HAT_ATK_MULT := 1.15  # 魔法帽：法师攻击力 +15%
const RING_SKILL_DMG := 20        # 戒指：技能伤害 +20%
const STAFF_SPLASH_PCT := 35      # 法杖：法师溅射伤害 35%（基础 20%）
const HELLFIRE_PCT := 50          # 地狱烈火：回合结束对周围 8 格造成攻击 50% 的伤害
const ICE_SLOW_RANGE := 3         # 寒冰宝石：减速半径 3 格
const ICE_SLOW_PCT := 30          # 减速：速度 -30%
const ICE_SLOW_TURNS := 2         # 持续 2 回合

# 转职：剑士满 5 级时二选一（盾兵 / 斧兵），血上限与攻击再 +20%，并获得 12 点气。
const PROMO_LEVEL := 5
const PROMO_HP_MULT := 1.2
const PROMO_ATK_MULT := 1.2
const PROMO_MANA := 12
const PROMO_SKILL_COST := 5
const PROMO_NAMES := {"shield": "盾兵", "axe": "斧兵", "crossbow": "弩兵", "hunter": "猎人"}

var treasures: Array = []   # 已获得的宝物 id
var gold := START_GOLD      # 金币（开局自带 100）
var last_gold_gain := 0     # 上一场战斗的金币收入（给界面提示用）
var shop_stock: Array = []  # 本次商店摆出来的宝物 id
var shop_bought: Array = [] # 本次商店已买走的 id
var elite_used := false           # 本局是否已经出过一级精英
var elite2_used := false          # 本局是否已经出过二级精英
var pending_promotion := -1  # 需要转职的队员下标（-1 = 无）

var nodes: Array = []
var progress := 0
var party: Array = []          # [{job: String, hp: int, xp: float, level: int}]
var failed := false
var last_level_ups: Array = [] # 最近一次战斗后的升级提示，给地图用


func _ready() -> void:
	reset()


func reset(random_encounters := true) -> void:
	progress = 0
	failed = false
	last_level_ups = []
	treasures = []
	gold = START_GOLD
	last_gold_gain = 0
	shop_stock = []
	shop_bought = []
	pending_promotion = -1
	elite_used = false
	elite2_used = false
	party = [{"job": "swordsman", "hp": int(JOBS["swordsman"]["hp"]), "xp": 0.0,
		"level": 1, "hp_bonus": 0}]
	nodes = _build_nodes(random_encounters)


func job_info(job: String) -> Dictionary:
	return JOBS.get(job, JOBS["swordsman"])


func level_of(m: Dictionary) -> int:
	return int(m.get("level", 1))


func xp_of(m: Dictionary) -> float:
	return float(m.get("xp", 0.0))


## 从 1 级升到 level+1 级所需的累计经验；满级返回累计到 5 级的值。
func xp_needed(level: int) -> int:
	var total := 0
	for i in mini(level, LEVEL_XP.size()):
		total += int(LEVEL_XP[i])
	return total


## (当前等级内的经验, 升到下一级需要的经验)；满级时返回 (0, 0)。
func xp_progress(m: Dictionary) -> Vector2:
	var lv := level_of(m)
	if lv >= MAX_LEVEL:
		return Vector2.ZERO
	var prev := 0 if lv <= 1 else xp_needed(lv - 1)
	return Vector2(maxf(0.0, xp_of(m) - float(prev)), float(xp_needed(lv) - prev))


## 等级加成：每级 +10%，1 级就是基础值。
func scale_stat(base: int, level: int) -> int:
	return int(round(float(base) * (1.0 + 0.1 * float(maxi(1, level) - 1))))


func member_max_hp(m: Dictionary) -> int:
	var v := scale_stat(int(job_info(String(m["job"]))["hp"]), level_of(m)) \
		+ int(m.get("hp_bonus", 0))
	if is_promoted(m):
		v = int(round(float(v) * PROMO_HP_MULT))
	# 宝物「大肉」：剑士生命上限 +15%
	if String(m["job"]) == "swordsman" and has_treasure("big_meat"):
		v = int(round(float(v) * BIG_MEAT_HP_MULT))
	return v


func member_atk(m: Dictionary) -> int:
	var v := scale_stat(int(job_info(String(m["job"]))["atk"]), level_of(m))
	if is_promoted(m):
		v = int(round(float(v) * PROMO_ATK_MULT))
	# 宝物「魔法帽」：法师攻击力 +15%
	if String(m["job"]) == "mage" and has_treasure("magic_hat"):
		v = int(round(float(v) * MAGIC_HAT_ATK_MULT))
	return v


func is_promoted(m: Dictionary) -> bool:
	return String(m.get("promo", "")) != ""


## 队员显示名：转职后叫盾兵 / 斧兵。
func member_name(m: Dictionary) -> String:
	var promo := String(m.get("promo", ""))
	if PROMO_NAMES.has(promo):
		return String(PROMO_NAMES[promo])
	return String(job_info(String(m["job"]))["name"])


## 给战斗用的队伍快照（含职业、等级、当前生命、攻速射程）。
func party_units() -> Array:
	var out: Array = []
	for m in party:
		var info := job_info(String(m["job"]))
		out.append({
			"job": String(m["job"]),
			"name": member_name(m),
			"level": level_of(m),
			"promo": String(m.get("promo", "")),
			"mana_max": int(m.get("mana_max", 0)),
			"mana": int(m.get("mana", int(m.get("mana_max", 0)))),
			"xp": xp_of(m),
			"hp": int(m["hp"]),
			"max_hp": member_max_hp(m),
			"atk": member_atk(m),
			"spd": int(info["spd"]),
			"range": int(info["range"]),
			"crit_bonus": _treasure_crit_bonus(m),
			"damage_reduce": CHESTPLATE_DR \
				if (String(m["job"]) == "swordsman" and has_treasure("chestplate")) else 0,
			"turn_end_shield": CROWN_SHIELD_PCT \
				if (String(m["job"]) == "swordsman" and has_treasure("gold_crown")) else 0,
			"skill_atk_growth": GOLD_AXE_ATK_GROWTH \
				if (String(m["job"]) == "swordsman" and has_treasure("gold_axe")) else 0,
			"crit_dmg_bonus": LONGBOW_CRIT_DMG \
				if (String(m["job"]) == "archer" and has_treasure("longbow")) else 0,
			"dodge": BOOTS_DODGE \
				if (String(m["job"]) == "archer" and has_treasure("boots")) else 0,
			"range_bonus": CROSSBOW_GEAR_RANGE \
				if (String(m["job"]) == "archer" and has_treasure("crossbow_gear")) else 0,
			"last_one_dmg": PUFFERFISH_DMG \
				if (String(m["job"]) == "archer" and has_treasure("pufferfish")) else 0,
			"round_end_attack": GOLD_TOOTH_STRIKE \
				if (String(m["job"]) == "archer" and has_treasure("gold_tooth")) else 0,
			"range_dmg_per_tile": GOLD_ARROWHEAD_PER_TILE \
				if (String(m["job"]) == "archer" and has_treasure("gold_arrowhead")) else 0,
			"skill_dmg": RING_SKILL_DMG \
				if (String(m["job"]) == "mage" and has_treasure("ring")) else 0,
			"splash_pct": STAFF_SPLASH_PCT \
				if (String(m["job"]) == "mage" and has_treasure("staff")) else 0,
			"round_end_burn": HELLFIRE_PCT \
				if (String(m["job"]) == "mage" and has_treasure("hellfire")) else 0,
			"round_end_slow": 1 \
				if (String(m["job"]) == "mage" and has_treasure("ice_gem")) else 0,
		})
	return out


## 宝物给的暴击率加成：剑士吃铁剑，法师吃拐杖。
func _treasure_crit_bonus(m: Dictionary) -> int:
	var job := String(m["job"])
	if job == "swordsman" and has_treasure("iron_sword"):
		return IRON_SWORD_CRIT
	if job == "mage" and has_treasure("cane"):
		return CANE_CRIT
	return 0


## 15 个站点：战斗与酒馆交替排布，最后一场是哥布林王。
## 普通战斗 50% 是哥布林、50% 是两只野狗；BOSS 固定为哥布林王。
## 15 个站点：第 1 站固定普通战斗，第 15 站固定 BOSS；
## 其余站点从「普通战斗 / 事件 / 宝箱」里等概率抽取（酒馆固定在第 5、10 站）。
## random_encounters = false 时退回固定的旧路线（战斗 + 酒馆），方便无头测试复现。
func _build_nodes(random_encounters := true) -> Array:
	var raw := [
		["battle", "哥布林斥候", 35, 4, 11],
		["battle", "哥布林", 40, 4, 11],
		["tavern", "酒馆", 0, 0, 0],
		["battle", "哥布林", 40, 4, 11],
		["battle", "哥布林战士", 45, 5, 11],
		["tavern", "酒馆", 0, 0, 0],
		["battle", "哥布林战士", 45, 5, 11],
		["battle", "哥布林精锐", 50, 5, 11],
		["tavern", "酒馆", 0, 0, 0],
		["battle", "哥布林精锐", 50, 5, 12],
		["battle", "哥布林卫兵", 50, 5, 12],
		["tavern", "酒馆", 0, 0, 0],
		["battle", "哥布林统领", 50, 5, 12],
		["tavern", "酒馆", 0, 0, 0],
		["tavern", "酒馆", 0, 0, 0],
		["battle", "哥布林将军", 100, 12, 10],
	]
	var out: Array = []
	for i in raw.size():
		var row: Array = raw[i]
		var node := {
			"index": i,
			"type": "battle",
			"name": String(row[1]),
			"hp": int(row[2]),
			"atk": int(row[3]),
			"spd": int(row[4]),
			"boss": i == raw.size() - 1,
			"kind": "goblin",
			"count": 1,
			"xp": 0,
		}
		if i == 0:
			# 第 1 站固定普通战斗
			if random_encounters:
				_make_tier1(node)
			else:
				node["xp"] = TIER1_XP
		elif TAVERN_STATIONS.has(i):
			# 第 5 / 10 站固定是酒馆
			_make_tavern(node)
		elif i == SHOP_STATION:
			# 第 15 站固定是商店（进 BOSS 前最后一个补给点）
			_make_shop(node)
		elif node["boss"]:
			# 关底：哥布林将军（战吼 / 跳劈）+ 一只哥布林狂战士
			node["kind"] = "goblins"
			node["name"] = "哥布林将军"
			node["count"] = 6
			node["hp"] = GENERAL_HP
			node["atk"] = GENERAL_ATK
			node["spd"] = GENERAL_SPD
			node["units"] = [
				{"kind": "goblin_general", "name": "哥布林将军", "hp": GENERAL_HP,
					"atk": GENERAL_ATK, "spd": GENERAL_SPD, "range": 1, "count": 1,
					"boss": true},
				{"kind": "goblin_berserk", "name": "哥布林狂战士", "hp": BERSERK_HP,
					"atk": BERSERK_ATK, "spd": BERSERK_SPD, "range": 1, "count": 1},
				{"kind": "goblin_thrower", "name": "哥布林飞斧手", "hp": THROWER_HP,
					"atk": THROWER_ATK, "spd": THROWER_SPD, "range": THROWER_RANGE,
					"count": 1, "backline": true},
				{"kind": "goblin_warrior", "name": "哥布林战士", "hp": WARRIOR_HP,
					"atk": WARRIOR_ATK, "spd": WARRIOR_SPD, "range": 1, "count": 2},
				{"kind": "goblin_thief", "name": "哥布林刺客", "hp": THIEF_HP,
					"atk": THIEF_ATK, "spd": THIEF_SPD, "range": 1, "move": THIEF_MOVE,
					"count": 1},
			]
		elif not random_encounters:
			# 确定性模式：除固定酒馆外一律普通战斗（方便测试复现）
			node["xp"] = TIER1_XP if i < TIER1_STATIONS else TIER2_XP
		else:
			_randomize_node(node, i)
		out.append(node)

	return out


func _blank_node(i: int, row: Array) -> Dictionary:
	return {
		"index": i,
		"type": "battle",
		"name": String(row[1]),
		"hp": WOLF_HP,
		"atk": WOLF_ATK,
		"spd": WOLF_SPD,
		"boss": i == NODE_COUNT - 1,
		"kind": "goblin",
		"count": 1,
		"xp": 0,
	}


## 给节点随机抽类型：普通战斗 / 事件 / 宝箱（酒馆只在第 5、10 站）。
func _randomize_node(node: Dictionary, i: int) -> void:
	# 第 2～4 站：战斗 / 精英 / 事件 / 宝箱 各 1/4（精英每局最多一次）
	if ELITE_STATIONS.has(i) and not elite_used:
		match randi() % 4:
			0:
				_make_bear_elite(node)
				elite_used = true
				return
			1:
				_make_station_battle(node, i)
				return
			2:
				_make_event(node)
				return
			_:
				_make_chest(node)
				return
	# 第 6～9 站：战斗 / 二级精英 / 事件 / 宝箱 各 1/4（精英每局最多一次）
	if ELITE2_STATIONS.has(i) and not elite2_used:
		match randi() % 4:
			0:
				_make_wolf_elite(node)
				return
			1:
				_make_station_battle(node, i)
				return
			2:
				_make_event(node)
				return
			_:
				_make_chest(node)
				return
	# 其余站点：有对应档位战斗的 → 战斗 / 事件 / 宝箱 三选一；
	# 没有对应档位的（第 10 站以后的普通站）→ 只有事件 / 宝箱
	if battle_tier(i) == 0:
		match randi() % 3:
			0:
				_make_event(node)
			1:
				_make_shop(node)
			_:
				_make_chest(node)
		return
	match randi() % 4:
		0:
			_make_station_battle(node, i)
		1:
			_make_event(node)
		2:
			_make_shop(node)
		_:
			_make_chest(node)


## 这一站如果抽到战斗，应该是几级：1 = 一级（第 1～4 站）、2 = 二级（第 6～9 站）、0 = 没有战斗。
func battle_tier(i: int) -> int:
	if i < TIER1_STATIONS:
		return 1
	if i >= TIER2_FROM and i <= TIER2_TO:
		return 2
	if i >= TIER3_FROM and i <= TIER3_TO:
		return 3
	return 0


func _make_tavern(node: Dictionary) -> void:
	node["type"] = "tavern"
	node["kind"] = "tavern"
	node["name"] = "酒馆"


## 商店站点：随机卖 6 件宝物。
func _make_shop(node: Dictionary) -> void:
	node["type"] = "shop"
	node["kind"] = "shop"
	node["name"] = "商店"
	node["xp"] = 0


func _make_station_battle(node: Dictionary, i: int) -> void:
	match battle_tier(i):
		1:
			_make_tier1(node)
		2:
			_make_tier2(node)
		_:
			_make_tier3(node)

## 二级精英（第 6～9 站，每局最多一次）：一只哥布林狼骑兵 + 3 条狼。
func _make_wolf_elite(node: Dictionary) -> void:
	elite2_used = true
	node["type"] = "battle"
	node["elite"] = true
	node["kind"] = "wolf_rider"
	node["name"] = "狼骑兵小队"
	node["hp"] = RIDER_HP
	node["atk"] = RIDER_ATK
	node["spd"] = RIDER_SPD
	node["count"] = 4
	node["xp"] = RIDER_XP
	node["units"] = [
		{"kind": "wolf_rider", "name": "哥布林狼骑兵", "hp": RIDER_HP, "atk": RIDER_ATK,
			"spd": RIDER_SPD, "range": 1, "count": 1, "cell": [22, 12]},
		{"kind": "wolf", "name": "狼", "hp": WOLF_HP, "atk": WOLF_ATK, "spd": WOLF_SPD,
			"range": 1, "count": 3, "cells": [[23, 12], [22, 10], [22, 14]]},
	]


## 三级普通战斗（第 11～14 站）：一个哥布林狂战士 + 两个哥布林新兵。
func _make_tier3(node: Dictionary) -> void:
	node["type"] = "battle"
	node["xp"] = TIER3_XP
	node["kind"] = "goblins"
	node["count"] = 3
	# 三套阵容：狂战士+2 新兵 / 盾兵+3 刺客 / 狂战士+新兵+飞斧手
	match randi() % 3:
		0:
			node["name"] = "哥布林战团"
			node["hp"] = GOBLIN_RECRUIT_HP
			node["atk"] = BERSERK_ATK
			node["spd"] = BERSERK_SPD
			node["count"] = 3
			node["units"] = [
				{"kind": "goblin_berserk", "name": "哥布林狂战士", "hp": BERSERK_HP,
					"atk": BERSERK_ATK, "spd": BERSERK_SPD, "range": 1, "count": 1,
					"cell": [22, 12]},
				{"kind": "goblin_recruit", "name": "哥布林新兵", "hp": GOBLIN_RECRUIT_HP,
					"atk": GOBLIN_RECRUIT_ATK, "spd": GOBLIN_RECRUIT_SPD, "range": 1,
					"count": 2, "cells": [[21, 12], [23, 12]]},
			]
		1:
			node["name"] = "哥布林盾队"
			node["hp"] = SHIELD_HP
			node["atk"] = SHIELD_ATK
			node["spd"] = SHIELD_SPD
			node["units"] = [
				{"kind": "goblin_shield", "name": "哥布林盾兵", "hp": SHIELD_HP,
					"atk": SHIELD_ATK, "spd": SHIELD_SPD, "range": 1, "count": 1,
					"cell": [22, 12]},
				{"kind": "goblin_thief", "name": "哥布林刺客", "hp": THIEF_HP,
					"atk": THIEF_ATK, "spd": THIEF_SPD, "range": 1, "move": THIEF_MOVE,
					"count": 3, "cells": [[23, 12], [22, 10], [22, 14]]},
			]
		_:
			node["name"] = "哥布林飞斧队"
			node["hp"] = GOBLIN_RECRUIT_HP
			node["atk"] = BERSERK_ATK
			node["spd"] = BERSERK_SPD
			node["units"] = [
				{"kind": "goblin_berserk", "name": "哥布林狂战士", "hp": BERSERK_HP,
					"atk": BERSERK_ATK, "spd": BERSERK_SPD, "range": 1, "count": 1,
					"cell": [22, 12]},
				{"kind": "goblin_recruit", "name": "哥布林新兵", "hp": GOBLIN_RECRUIT_HP,
					"atk": GOBLIN_RECRUIT_ATK, "spd": GOBLIN_RECRUIT_SPD, "range": 1,
					"count": 1, "cell": [21, 12]},
				{"kind": "goblin_thrower", "name": "哥布林飞斧手", "hp": THROWER_HP,
					"atk": THROWER_ATK, "spd": THROWER_SPD, "range": THROWER_RANGE,
					"count": 1, "cell": [23, 12]},
			]

func _make_bear_elite(node: Dictionary) -> void:
	elite_used = true
	node["type"] = "battle"
	node["elite"] = true
	node["kind"] = "bear_elite"
	node["name"] = "熊"
	node["hp"] = BEAR_HP
	node["atk"] = BEAR_ATK
	node["spd"] = BEAR_SPD
	node["count"] = 1
	node["xp"] = BEAR_XP


## 一级普通战斗（第 1～4 站）三选一：两只野狼 / 一只哥布林新兵 / 一只野猪。
func _make_tier1(node: Dictionary) -> void:
	node["type"] = "battle"
	node["xp"] = TIER1_XP
	match randi() % 3:
		0:
			node["kind"] = "wolves"
			node["name"] = "野狼"
			node["hp"] = WOLF_HP
			node["atk"] = WOLF_ATK
			node["spd"] = WOLF_SPD
			node["count"] = WOLF_COUNT
		1:
			node["kind"] = "goblin_recruit"
			node["name"] = "哥布林新兵"
			node["hp"] = GOBLIN_RECRUIT_HP
			node["atk"] = GOBLIN_RECRUIT_ATK
			node["spd"] = GOBLIN_RECRUIT_SPD
			node["count"] = 1
		_:
			node["kind"] = "boars"
			node["name"] = "野猪"
			node["hp"] = BOAR_HP
			node["atk"] = BOAR_ATK
			node["spd"] = BOAR_SPD
			node["count"] = BOAR_COUNT


## 二级普通战斗：哥布林卫兵 + 哥布林弓手（弓手偏好后排）
func _make_tier2(node: Dictionary) -> void:
	node["type"] = "battle"
	node["xp"] = TIER2_XP
	node["kind"] = "goblins"
	node["count"] = 2
	# 三套二人组随机：新兵+刺客 / 刀手+刺客 / 新兵+斧兵
	var thief := {"kind": "goblin_thief", "name": "哥布林刺客", "hp": THIEF_HP,
		"atk": THIEF_ATK, "spd": THIEF_SPD, "range": 1, "move": THIEF_MOVE,
		"count": 1, "back": true}
	var recruit := {"kind": "goblin_recruit", "name": "哥布林新兵", "hp": GOBLIN_RECRUIT_HP,
		"atk": GOBLIN_RECRUIT_ATK, "spd": GOBLIN_RECRUIT_SPD, "range": 1, "count": 1}
	var blade := {"kind": "goblin_blade", "name": "哥布林刀手", "hp": BLADE_HP,
		"atk": BLADE_ATK, "spd": BLADE_SPD, "range": 1, "count": 1}
	var axe := {"kind": "goblin_axe", "name": "哥布林斧兵", "hp": AXE_HP,
		"atk": AXE_ATK, "spd": AXE_SPD, "range": 1, "count": 1, "back": true}
	match randi() % 3:
		0:
			node["name"] = "哥布林二人组"
			node["units"] = [recruit, thief]
		1:
			node["name"] = "哥布林刀队"
			node["units"] = [blade, thief]
		_:
			node["name"] = "哥布林斧队"
			node["units"] = [recruit, axe]
	node["hp"] = int((node["units"] as Array)[0]["hp"])
	node["atk"] = int((node["units"] as Array)[0]["atk"])
	node["spd"] = int((node["units"] as Array)[0]["spd"])

func _make_event(node: Dictionary) -> void:
	node["type"] = "event"
	# 事件对玩家隐藏：地图上只是个「?」，进去才知道是哪张卡
	node["name"] = "?"
	match randi() % 2:
		0:
			node["kind"] = "campfire"
		_:
			node["kind"] = "journal"


func _make_chest(node: Dictionary) -> void:
	node["type"] = "chest"
	node["kind"] = "chest"
	node["name"] = "宝箱"


func current_node() -> Dictionary:
	return nodes[mini(progress, NODE_COUNT - 1)]


func is_complete() -> bool:
	return progress >= NODE_COUNT


## 当前站点该进哪个界面：tavern / chest / journal / campfire / battle
func current_screen() -> String:
	var node := current_node()
	var t := String(node["type"])
	if t == "tavern":
		return "tavern"
	if t == "chest":
		return "chest"
	if t == "shop":
		return "shop"
	if t == "event":
		return "journal" if String(node.get("kind", "")) == "journal" else "campfire"
	return "battle"


func is_current_tavern() -> bool:
	return String(current_node()["type"]) == "tavern"


func party_full() -> bool:
	return party.size() >= MAX_PARTY


# ---- 酒馆 ----

## 三名候选人只从「队伍里还没有的职业」里抽；全都招齐时返回空数组。
func recruit_candidates() -> Array:
	var pool: Array = []
	for job in JOBS:
		if not has_job(String(job)):
			pool.append(String(job))
	var out: Array = []
	if pool.is_empty():
		return out
	for i in 3:
		out.append(pool[randi() % pool.size()])
	return out


func has_job(job: String) -> bool:
	for m in party:
		if String(m["job"]) == job:
			return true
	return false


## 还有空位、且还有没招过的职业才能招募。
func can_recruit() -> bool:
	if party_full():
		return false
	for job in JOBS:
		if not has_job(String(job)):
			return true
	return false


func recruit(job: String) -> void:
	if party_full() or not JOBS.has(job) or has_job(job):
		return
	party.append({"job": job, "hp": int(JOBS[job]["hp"]), "xp": 0.0,
		"level": 1, "hp_bonus": 0})
	progress += 1


## 酒馆休息：每人回复自身生命上限的 40%。
## 进入酒馆：全员回复 25% 生命上限（只回复这一次），之后只能招募或离开。
func enter_tavern() -> void:
	# 宝物「面包」：进酒馆额外多回 10%
	var ratio := TAVERN_HEAL_RATIO + (BREAD_TAVERN_HEAL if has_treasure("bread") else 0.0)
	for m in party:
		var mx := member_max_hp(m)
		m["hp"] = mini(mx, int(m["hp"]) + int(round(mx * ratio)))


## 进入战斗前的增益：有「蛋糕」时，BOSS 战开打前全队回 25% 生命上限。
func on_enter_battle(node: Dictionary) -> void:
	if not bool(node.get("boss", false)):
		return
	if has_treasure("cake"):
		heal_party(CAKE_BOSS_HEAL)


## 商店摆货：从还没拿到的宝物里随机抽 6 件（锁住的不卖）。
func roll_shop() -> void:
	shop_bought = []
	var pool: Array = []
	for id in TREASURES:
		var tid := String(id)
		if LOCKED_TREASURES.has(tid) or treasures.has(tid):
			continue
		pool.append(tid)
	pool.shuffle()
	shop_stock = pool.slice(0, mini(SHOP_STOCK, pool.size()))


## 买一件：金币够、还没买过、还没拥有才成功。
func shop_buy(id: String) -> bool:
	if not shop_stock.has(id) or shop_bought.has(id) or treasures.has(id):
		return false
	if gold < SHOP_PRICE:
		return false
	gold -= SHOP_PRICE
	treasures.append(id)
	shop_bought.append(id)
	return true


## 离开商店：推进路线。
func leave_shop() -> void:
	progress += 1


## 进入商店：有「曲奇」时全队回复 15% 生命上限。
## （商店站点还没做，这个函数先留着给以后用。）
func enter_shop() -> void:
	if not has_treasure("cookie"):
		return
	heal_party(COOKIE_SHOP_HEAL)


## 酒馆不休息，直接上路。
func leave_tavern() -> void:
	progress += 1


func is_current_event() -> bool:
	return String(current_node()["type"]) == "event"


## 篝火「取暖」：全员回复自身生命上限的 30%。
func heal_party(ratio: float) -> void:
	for m in party:
		var mx := member_max_hp(m)
		m["hp"] = mini(mx, int(m["hp"]) + int(round(float(mx) * ratio)))


## 篝火「加固行囊」：全员生命上限 +amount，当前生命同步补上。
func boost_max_hp(amount: int) -> void:
	for m in party:
		m["hp_bonus"] = int(m.get("hp_bonus", 0)) + amount
		m["hp"] = mini(member_max_hp(m), int(m["hp"]) + amount)


## 事件结算：choice = "heal" / "max_hp" / "chest"。
## 宝箱返回拿到的宝物 id；宝物全都拿过了就是空箱，返回 ""。
func finish_event(choice: String) -> String:
	var got := ""
	if choice == "heal":
		heal_party(CAMPFIRE_HEAL)
	elif choice == "max_hp":
		boost_max_hp(CAMPFIRE_HP)
	elif choice == "chest":
		got = open_chest()
	elif choice == "journal":
		add_xp_all(JOURNAL_XP)
	progress += 1
	return got


## 转职：kind = "shield"（盾兵）/ "axe"（斧兵）。
func promote(index: int, kind: String) -> void:
	if index < 0 or index >= party.size() or not PROMO_NAMES.has(kind):
		return
	var m: Dictionary = party[index]
	if is_promoted(m):
		return
	var job := String(m["job"])
	if job == "swordsman":
		if kind != "shield" and kind != "axe":
			return
	elif job == "archer":
		if kind != "crossbow" and kind != "hunter":
			return
	else:
		return
	var before := member_max_hp(m)
	m["promo"] = kind
	m["mana_max"] = PROMO_MANA
	var after := member_max_hp(m)
	m["hp"] = mini(after, int(m["hp"]) + (after - before))
	pending_promotion = -1


## 单个队员的升级结算（补上生命上限的差值）。
## 只算不写：预测这场战斗结算后谁会升级（给战斗内的升级特效用）。
func preview_level_ups(records: Array) -> Array:
	var out: Array = []
	var xp_total := int(current_node().get("xp", 0))
	if xp_total <= 0:
		return out
	var share_count := maxi(1, records.size())
	for r in records:
		var idx := int(r.get("index", -1))
		if idx < 0 or idx >= party.size():
			continue
		var m: Dictionary = party[idx]
		var lv := level_of(m)
		var xp := xp_of(m) + float(xp_total) / float(share_count)
		var nlv := lv
		while nlv < MAX_LEVEL and xp >= float(xp_needed(nlv)):
			nlv += 1
		if nlv > lv:
			out.append({"index": idx, "name": member_name(m), "from": lv, "to": nlv})
	return out


func _level_up(m: Dictionary) -> void:
	while level_of(m) < MAX_LEVEL and xp_of(m) >= float(xp_needed(level_of(m))):
		var before := member_max_hp(m)
		m["level"] = level_of(m) + 1
		var after := member_max_hp(m)
		m["hp"] = mini(after, int(m["hp"]) + (after - before))
		last_level_ups.append("%s → Lv.%d" % [member_name(m), int(m["level"])])


## 剑士满 5 级且还没转职 → 记下要转职的队员。
func _check_promotion() -> void:
	pending_promotion = -1
	for i in party.size():
		var m: Dictionary = party[i]
		var job := String(m["job"])
		if (job == "swordsman" or job == "archer") and not is_promoted(m) \
				and level_of(m) >= PROMO_LEVEL:
			pending_promotion = i
			return


## 全队每人 +amount 经验（冒险者日志）。
func add_xp_all(amount: int) -> void:
	last_level_ups = []
	for m in party:
		m["xp"] = xp_of(m) + float(amount)
		_level_up(m)
	_check_promotion()


func has_treasure(id: String) -> bool:
	return treasures.has(id)


## 从还没拿过的宝物里随机开一个；全拿过了就是空箱。
func open_chest() -> String:
	var pool: Array = []
	for id in TREASURES:
		var tid := String(id)
		if LOCKED_TREASURES.has(tid):
			continue
		if not treasures.has(tid):
			pool.append(tid)
	if pool.is_empty():
		return ""
	var got := String(pool[randi() % pool.size()])
	treasures.append(got)
	return got


# ---- 战斗结算 ----

## records: [{index, hp, alive?, mana?}] —— 队伍里每个人都要有一条。
## 活着的人按残血写回；**阵亡的人下一场仍然出战，但只有 1 血、一半气**。
## 经验按队伍人数平分（阵亡也拿），够经验就升级（生命上限 +10%、攻击 +10%）。
func finish_battle(won: bool, records: Array) -> void:
	last_gold_gain = 0
	if not won:
		failed = true
		return
	# 金币：普通战 25～35，精英战 45～55
	var is_elite := bool(current_node().get("elite", false))
	var lo := GOLD_ELITE_MIN if is_elite else GOLD_NORMAL_MIN
	var hi := GOLD_ELITE_MAX if is_elite else GOLD_NORMAL_MAX
	last_gold_gain = randi_range(lo, hi)
	gold += last_gold_gain

	var xp_total := int(current_node().get("xp", 0))
	var share_count := maxi(1, records.size())
	last_level_ups = []
	for i in party.size():
		for r in records:
			if int(r.get("index", -1)) != i:
				continue
			var m: Dictionary = party[i]
			if bool(r.get("alive", true)):
				m["hp"] = clampi(int(r.get("hp", 1)), 1, member_max_hp(m))
				var mmax := int(m.get("mana_max", 0))
				if mmax > 0:
					m["mana"] = clampi(int(r.get("mana", mmax)), 0, mmax)
			else:
				# 阵亡：下一场带 1 血、一半气回归
				m["hp"] = 1
				var mmax2 := int(m.get("mana_max", 0))
				m["mana"] = int(floor(float(mmax2) * 0.5)) if mmax2 > 0 else 0
			if xp_total > 0:
				m["xp"] = xp_of(m) + float(xp_total) / float(share_count)
			_level_up(m)
			break
	# 宝物「西瓜」：剑士每场胜利后回复 10% 生命上限
	if has_treasure("watermelon"):
		for m in party:
			if String(m["job"]) == "swordsman":
				var heal := int(round(float(member_max_hp(m)) * WATERMELON_HEAL))
				m["hp"] = mini(member_max_hp(m), int(m["hp"]) + heal)
	# 剑士满 5 级 → 等一次转职选择
	_check_promotion()

	progress += 1


## 失败：本次远征结束，等玩家在路线图上重开。
func mark_failed() -> void:
	failed = true
