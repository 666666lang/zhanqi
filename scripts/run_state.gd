extends Node
## 一次远征的进度、队伍与路线数据。
## 作为 Autoload 注册（project.godot → [autoload] RunState），在场景切换间保持状态。

const NODE_COUNT := 16
const CHAPTER_COUNT := 2          # 目前有两关，每关一条全新的 16 站路线
const FORK_FROM := 7             # 第 8 站（索引 7）起分叉成上下两条路
const LANE_UP := 0                # 上路
const LANE_DOWN := 1              # 下路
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
const GOLD_BOSS_MIN := 100         # 关底 BOSS 战：100～120 金币，外加随机一件黄金系列宝物
const GOLD_BOSS_MAX := 120
const GOLD_ICON := "res://assets/ui/gold.png"

# 商店：4 列 × 2 行——第一行 4 格道具（随机摆，可能重复），第二行 4 件宝物；
# 普通宝物每件 120 金币，黄金系列每件 210 金币
const SHOP_STATION := 14          # 第 15 站固定是商店
const SHOP_STOCK := 4
const SHOP_ITEM_SLOTS := 4        # 第一行摆几格道具
const SHOP_PRICE := 120
const GOLD_SHOP_PRICE := 210      # 黄金系列宝物：只能在商店买
# 消耗品（小血瓶 / 大血瓶 / 小蓝瓶 / 大气瓶）：商店第一行随机摆，每样每家店只能买 1 次，买下存进背包随时用
const ITEM_IDS := ["small_potion", "big_potion", "small_mana_potion", "big_mana_potion"]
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
const ELITE3_STATIONS := [10, 11, 12, 13]  # 三级精英：第 11～14 站

# 地图节点的随机权重（百分比）：宝箱和商店各 15%，剩下的由战斗 / 事件平分
const CHEST_PCT := 15            # 宝箱出现概率
const SHOP_PCT := 15             # 商店出现概率
const ELITE_PCT := 25            # 第 2～4 站抽到一级精英（熊）的概率

# 二级精英：石头人（MiniRockGolem），技能「震撼」：周围八格各 200% 伤害，冷却 5 回合
const GOLEM_HP := 120
const GOLEM_ATK := 9
const GOLEM_SPD := 8
const GOLEM_MOVE := 3
const GOLEM_RANGE := 1
const GOLEM_QUAKE_PCT := 200      # 震撼：周围八格各 200% 攻击的伤害
const GOLEM_QUAKE_CD := 5         # 震撼：冷却 5 回合
const GOLEM_XP := 48

# 关底 BOSS（随机二选一）：森林石头人（MiniOvergrownGolem），2×2 占 4 格
const FOREST_GOLEM_HP := 260
const FOREST_GOLEM_ATK := 13
const FOREST_GOLEM_SPD := 7
const FOREST_GOLEM_MOVE := 4
const FOREST_GOLEM_CRIT := 15          # 暴击率 15%
const FOREST_GOLEM_QUAKE_CD := 5       # 震撼：周围 12 格，冷却 5 回合
const FOREST_GOLEM_FOSSIL_CD := 10     # 化石：把一块石头变成石头人，冷却 10 回合
const FOREST_GOLEM_MOSS_CD := 4        # 苔藓：周围 12 格的石头人回 15% 血，冷却 4 回合
const FOREST_GOLEM_MOSS_PCT := 15

# 关底 BOSS（随机三选一）：白虎（MiniWindTiger），3×3 占 9 格
const TIGER_HP := 300
const TIGER_ATK := 16
const TIGER_SPD := 15
const TIGER_MOVE := 3
const TIGER_RANGE := 1
const TIGER_DODGE := 10             # 闪避率 10%
const TIGER_CRIT := 20              # 暴击率 20%
const TIGER_FLEE_CD := 6            # 飞走：冷却 6 回合
const TIGER_FLEE_TURNS := 4         # 飞走：接下来 4 回合
const TIGER_FLEE_DODGE := 15        # 飞走：闪避 +15%
const TIGER_FLEE_MOVE := 2          # 飞走：移动 +2 格
const TIGER_CLAW_CD := 5            # 飞爪：冷却 5 回合
const TIGER_ROAR_ATK := 4           # 虎啸：攻击 +4
const TIGER_ROAR_CRIT := 15         # 虎啸：暴击率 +15%
const TIGER_ROAR_TURNS := 4         # 虎啸：接下来 4 回合
const TIGER_ROAR_CD := 6            # 虎啸：冷却 6 回合

# 三级精英：哥布林狼骑兵 + 3 条狼
const RIDER_HP := 80
const RIDER_ATK := 9
const RIDER_SPD := 12
const RIDER_XP := 64
const HOWL_ATK := 3               # 嚎叫：范围内狼 +3 攻（实际生效的数值在 battle.gd 的 HOWL_*）
const HOWL_TURNS := 5             # 持续 5 回合
const HOWL_RANGE := 5             # 范围 5 格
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
const GENERAL_HP := 110
const GENERAL_ATK := 12
const GENERAL_SPD := 10
const GENERAL_CRIT := 10           # 暴击率 10%
const WARCRY_RANGE := 4            # 战吼半径 4 格
const WARCRY_PCT := 25             # 哥布林攻击 +25%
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

# 等级与经验：满级 10，升到下一级分别需要 10 / 20 / 30 / 40 / 50 / 60 / 70 / 80 / 90
# （累计 10/30/60/100/150/210/280/360/450）。每升一级都在上一级的基础上再 ×1.1（复利）：
# 生命上限与攻击都是 基础值 × 1.1^(等级-1)，转职的 ×1.2 再乘在这个累计值上。
# 战斗经验按未满级的人数平分（阵亡的也分，满级的不参与）。
const MAX_LEVEL := 10
const LEVEL_XP := [10, 20, 30, 40, 50, 60, 70, 80, 90]
const TIER1_STATIONS := 4       # 第 1～4 站是一级普通战斗
const TIER2_FROM := 5           # 第 6～9 站（索引 5～8）是二级普通战斗
const TIER2_TO := 8
const TIER3_FROM := 10          # 第 11～14 站（索引 10～13）是三级普通战斗
const TIER3_TO := 13
const TIER3_XP := 42            # 三级战斗经验
const BOSS_XP := 90             # 关底 BOSS 战经验
const TIER1_XP := 12
const TIER2_XP := 24

# 四级普通战斗：第二关第 1～5 站（索引 0～4），三只骷髅战士
const TIER4_FROM := 0
const TIER4_TO := 4
const TIER4_XP := 60             # 四级战斗经验
const SKELETON_HP := 100
const SKELETON_ATK := 10
const SKELETON_SPD := 10
const SKELETON_MOVE := 3
const SKELETON_COUNT := 3
# 四级普通战斗的第二种阵容：1 只骷髅战士 + 2 只骷髅弓箭手
const SKELETON_ARCHER_HP := 70
const SKELETON_ARCHER_ATK := 16
const SKELETON_ARCHER_SPD := 9
const SKELETON_ARCHER_MOVE := 3
const SKELETON_ARCHER_RANGE := 4
const SKELETON_ARCHER_DODGE := 10
const SKELETON_ARCHER_COUNT := 2

# 事件（篝火 / 冒险者日志 / 荆棘金币）
const CAMPFIRE_HEAL := 0.3    # 取暖：全队回复 30% 生命上限
const CAMPFIRE_HP := 5        # 加个菜：全队生命上限 +5
const JOURNAL_XP := 25        # 日志：全队 +25 经验
const THORN_HP := 10          # 荆棘金币：全队各 -10 生命（最低留 1 血）
const THORN_GOLD := 110       # 荆棘金币：全队 +110 金币
const PRIEST_GOLD := 50        # 路过的牧师：付 50 金币
const PRIEST_HEAL := 0.5       # 路过的牧师：全队回复 50% 生命上限

# 宝物：id -> {name, desc, color, icon, job}；job = "" 是通用宝物，
# 其余只有队伍里有这个职业时才会出现在掉落 / 商店里。
const TREASURES := {
	"iron_sword": {"name": "铁剑", "desc": "剑士暴击率 +10%", "color": "d8d8e0",
		"job": "swordsman", "icon": "res://assets/treasures/iron_sword.png"},
	"chestplate": {"name": "胸甲", "desc": "剑士受到的伤害 -10%", "color": "b8b8a8",
		"job": "swordsman", "icon": "res://assets/treasures/chestplate.png"},
	"big_meat": {"name": "大肉", "desc": "剑士生命值 +15%", "color": "f07a7a",
		"job": "swordsman", "icon": "res://assets/treasures/big_meat.png"},
	"watermelon": {"name": "西瓜", "desc": "剑士每场战斗结束回复 10% 血量", "color": "6ad06a",
		"job": "swordsman", "icon": "res://assets/treasures/watermelon.png"},
	"gold_crown": {"name": "黄金头冠", "desc": "剑士每回合结束获得攻击 15% 的护甲", "color": "f0c040",
		"job": "swordsman", "icon": "res://assets/treasures/gold_crown.png"},
	"gold_axe": {"name": "黄金巨斧", "desc": "剑士每次造成技能伤害，本场战斗攻击 +10%", "color": "f5b840",
		"job": "swordsman", "icon": "res://assets/treasures/gold_axe.png"},
	"longbow": {"name": "长弓", "desc": "弓手暴击伤害 +30%", "color": "c08050",
		"job": "archer", "icon": "res://assets/treasures/longbow.png"},
	"boots": {"name": "长靴", "desc": "弓手闪避率 +15%", "color": "a8b8d0",
		"job": "archer", "icon": "res://assets/treasures/boots.png"},
	"crossbow_gear": {"name": "弩机", "desc": "弓手射程 +1 格", "color": "b06a50",
		"job": "archer", "icon": "res://assets/treasures/crossbow_gear.png"},
	"pufferfish": {"name": "河豚", "desc": "只剩一个敌人时弓手伤害 +20%", "color": "f08a3a",
		"job": "archer", "icon": "res://assets/treasures/pufferfish.png"},
	"gold_tooth": {"name": "黄金牙齿", "desc": "弓手每轮结束时攻击范围内血量最低的敌人一次",
		"color": "f5d060", "job": "archer", "icon": "res://assets/treasures/gold_tooth.png"},
	"gold_arrowhead": {"name": "黄金箭头", "desc": "弓手每相隔 1 格，伤害 +5%",
		"color": "f0c860", "job": "archer", "icon": "res://assets/treasures/gold_arrowhead.png"},
	"cane": {"name": "拐杖", "desc": "法师暴击率 +10%", "color": "7ab0e0",
		"job": "mage", "icon": "res://assets/treasures/cane.png"},
	"magic_hat": {"name": "魔法帽", "desc": "法师攻击力 +15%", "color": "d06ac0",
		"job": "mage", "icon": "res://assets/treasures/magic_hat.png"},
	"ring": {"name": "戒指", "desc": "法师技能伤害 +20%", "color": "f0a860",
		"job": "mage", "icon": "res://assets/treasures/ring.png"},
	"staff": {"name": "法杖", "desc": "法师天赋溅射伤害提高到 35%", "color": "8a9ad0",
		"job": "mage", "icon": "res://assets/treasures/staff.png"},
	"hellfire": {"name": "地狱烈火", "desc": "法师每回合结束灼烧周围 8 格的敌人", "color": "e0502a",
		"job": "mage", "icon": "res://assets/treasures/hellfire.png"},
	"ice_gem": {"name": "寒冰宝石", "desc": "法师每回合结束减速 3 格内敌人 2 回合", "color": "7ad0e8",
		"job": "mage", "icon": "res://assets/treasures/ice_gem.png"},
	"bread": {"name": "面包", "desc": "进酒馆额外回复 10% 血量", "color": "d8a060",
		"job": "", "icon": "res://assets/treasures/bread.png"},
	"cookie": {"name": "曲奇", "desc": "进入商店时全队回复 15% 血量", "color": "d0a060",
		"job": "", "icon": "res://assets/treasures/cookie.png"},
	"cake": {"name": "蛋糕", "desc": "进入 BOSS 战全队回复 25% 血量", "color": "f0e0d0",
		"job": "", "icon": "res://assets/treasures/cake.png"},
	"portfolio": {"name": "冒险日志", "desc": "精英战开始时精英只有 80% 血量", "color": "b0a080",
		"job": "", "icon": "res://assets/treasures/portfolio.png"},
	"quail_egg": {"name": "鹌鹑蛋", "desc": "离开商店时，金币 +40%", "color": "e8dcc0",
		"job": "", "icon": "res://assets/treasures/quail_egg.png"},
	"goose_egg": {"name": "鹅蛋", "desc": "战斗胜利获得的经验 +15%", "color": "e8e4d8",
		"job": "", "icon": "res://assets/treasures/goose_egg.png"},
	"lizard_egg": {"name": "蜥蜴蛋", "desc": "每次进入事件，队伍每名角色获得 30 点经验",
		"color": "b8d078", "job": "", "icon": "res://assets/treasures/lizard_egg.png"},
	"ptero_egg": {"name": "翼龙蛋", "desc": "商店所有宝物半价", "color": "a8c8e0",
		"job": "", "icon": "res://assets/treasures/ptero_egg.png"},
}

## 锁住的宝物：功能依赖还没做出来的系统，暂时不放进宝箱池。
const LOCKED_TREASURES := []              # 暂时没有锁住的宝物（曲奇已随商店开放）

## 特殊宝物：只能通过专门渠道（事件 / 赠礼 / 章节奖励等）获得，
## 不会出现在商店、宝箱、精英掉落、BOSS 黄金掉落里。加 id 到这里即可。
const SPECIAL_TREASURES := ["quail_egg", "goose_egg", "lizard_egg", "ptero_egg"]  # 鹌鹑蛋 / 鹅蛋 / 蜥蜴蛋 / 翼龙蛋

## 黄金系列：宝箱和精英掉落都抽不到，只能在商店买（售价 GOLD_SHOP_PRICE）。
const GOLD_TREASURES := ["gold_crown", "gold_axe", "gold_tooth", "gold_arrowhead"]

## 消耗品（不是宝物，不进宝物栏）：id -> {name, desc, color, icon, price, effect, ratio}
## effect = "heal_hp"（回复生命上限的 ratio）或 "heal_mana"（回复气上限的 ratio）
const ITEMS := {
	"small_potion": {"name": "小血瓶", "desc": "一名角色回复 25% 生命上限", "color": "e0505a",
		"icon": "res://assets/items/small_potion.png", "price": 25,
		"effect": "heal_hp", "ratio": 0.25},
	"big_potion": {"name": "大血瓶", "desc": "一名角色回复 50% 生命上限", "color": "c8384a",
		"icon": "res://assets/items/big_potion.png", "price": 50,
		"effect": "heal_hp", "ratio": 0.5},
	"small_mana_potion": {"name": "小蓝瓶", "desc": "一名角色回复 50% 的气", "color": "5a8ae0",
		"icon": "res://assets/items/small_mana_potion.png", "price": 15,
		"effect": "heal_mana", "ratio": 0.5},
	"big_mana_potion": {"name": "大气瓶", "desc": "一名角色回复 100% 的气", "color": "3a6ad0",
		"icon": "res://assets/items/big_mana_potion.png", "price": 30,
		"effect": "heal_mana", "ratio": 1.0},
}

## 精英战开始时，敌人血量打几折（有「冒险日志」时为 0.8，否则 1.0）。
func elite_start_hp_ratio() -> float:
	return PORTFOLIO_ELITE_HP if has_treasure("portfolio") else 1.0
const IRON_SWORD_CRIT := 10        # 铁剑：剑士暴击率 +10%
const CHESTPLATE_DR := 10          # 胸甲：剑士受到伤害 -10%
const BIG_MEAT_HP_MULT := 1.15     # 大肉：剑士生命上限 +15%
const WATERMELON_HEAL := 0.1       # 西瓜：剑士战后回复 10% 生命上限
const GOOSE_EGG_XP_PCT := 15        # 鹅蛋：战斗胜利获得的经验 +15%
const LIZARD_EGG_XP := 30           # 蜥蜴蛋：每次进入事件，每人 +30 经验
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

# 转职：剑士满 5 级时二选一（盾兵 / 斧兵），当前血上限与攻击 ×1.2，并获得 12 点气。
const PROMO_LEVEL := 5
const PROMO_HP_MULT := 1.2
const PROMO_ATK_MULT := 1.2
const PROMO_MANA := 12
const PROMO_SKILL_COST := 5
const PROMO_NAMES := {"shield": "盾兵", "axe": "斧兵", "crossbow": "弩兵", "hunter": "猎人"}

var treasures: Array = []   # 已获得的宝物 id
var gold := START_GOLD      # 金币（开局自带 100）
var last_gold_gain := 0     # 上一场战斗的金币收入（给界面提示用）
var pending_gold := 0             # 这一场已经摇出来、还没入账的金币（战利品弹窗用）
var pending_gold_claimed := false # 玩家是否已经在弹窗里点过金币那一行
var pending_treasure := ""          # 这一场精英战摇出来的宝物 id（还没入账）
var pending_treasure_claimed := false # 玩家是否已经在弹窗里点过宝物那一行
var pending_fx: Array = []   # 机制刚生效、界面还没播特效的宝物 id（切场景时用）
var shop_stock: Array = []  # 本次商店第二行摆出来的宝物 id
var shop_bought: Array = [] # 本次商店已买走的宝物 id
var shop_items: Array = []  # 本次商店第一行摆出来的道具 id（随机，可能重复）
var items: Dictionary = {}      # 背包：消耗品 id → 数量
var shop_items_bought: Array = [] # 本次商店已买走的道具 id（每样只能买 1 次）
var elite_used := false           # 本局是否已经出过一级精英
var elite2_used := false          # 本局是否已经出过二级精英
var elite3_used := false          # 本条路是否已经出过三级精英
var pending_promotion := -1  # 需要转职的队员下标（-1 = 无）

var nodes: Array = []          # 上路（第 1～7 站两条路共用同一份）
var nodes_alt: Array = []      # 下路（第 8 站起与上路各自生成）
var lane := -1                 # 选定的路：-1 = 还没选；LANE_UP / LANE_DOWN
var progress := 0
var chapter := 1                 # 第几关（第二关的第 1～5 站是四级普通战斗）
var party: Array = []          # [{job: String, hp: int, xp: float, level: int}]
var failed := false
var last_level_ups: Array = [] # 最近一次战斗后的升级提示，给地图用


func _ready() -> void:
	reset()


func reset(random_encounters := true) -> void:
	progress = 0
	chapter = 1
	failed = false
	last_level_ups = []
	treasures = []
	gold = START_GOLD
	last_gold_gain = 0
	pending_gold = 0
	pending_gold_claimed = false
	pending_treasure = ""
	pending_treasure_claimed = false
	shop_stock = []
	shop_bought = []
	shop_items = []
	items = {}
	shop_items_bought = []
	pending_promotion = -1
	elite_used = false
	elite2_used = false
	elite3_used = false
	lane = -1
	party = [{"job": "swordsman", "hp": int(JOBS["swordsman"]["hp"]), "xp": 0.0,
		"level": 1, "hp_bonus": 0}]
	var lanes: Array = _build_nodes(random_encounters)
	nodes = lanes[0]
	nodes_alt = lanes[1]


func job_info(job: String) -> Dictionary:
	return JOBS.get(job, JOBS["swordsman"])


func level_of(m: Dictionary) -> int:
	return int(m.get("level", 1))


func xp_of(m: Dictionary) -> float:
	return float(m.get("xp", 0.0))


## 从 1 级升到 level+1 级所需的累计经验；满级时返回升到满级所需的累计值。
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


## 等级加成（复利）：每升一级在上一级的基础上再 ×1.1，1 级就是基础值。
## 转职的 ×1.2、大肉 / 魔法帽的 ×1.15 也都乘在累计值上（见 member_max_hp / member_atk）。
func scale_stat(base: int, level: int) -> int:
	return int(round(float(base) * pow(1.1, float(maxi(1, level) - 1))))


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


## 固定路线表：[类型, 名字, 生命, 攻击, 速度]（随机站的内容会被各自的生成器覆盖）。
const RAW_NODES := [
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


## 一次远征的两条路：返回 [上路, 下路]。
## 第 1～7 站（索引 0～6）两条路共用同一份节点；
## 第 8 站起（索引 FORK_FROM 起）两条路各自随机生成，并保证分叉口那两站长得不一样。
## random_encounters = false 时退回固定的旧路线（战斗 + 酒馆），方便无头测试复现。
func _build_nodes(random_encounters := true) -> Array:
	var up: Array = []
	var down: Array = []
	for i in FORK_FROM:
		var shared := _make_node(i, random_encounters)
		up.append(shared)
		down.append(shared)
	# 精英标记回到分叉前的状态：两条路各最多出一次
	var used1 := elite_used
	var used2 := elite2_used
	var used3 := elite3_used
	for i in range(FORK_FROM, NODE_COUNT):
		up.append(_make_node(i, random_encounters))
	# 下路重抽到分叉口那两站长得不一样为止（玩家在分叉口要能看出区别）
	var tries := 0
	while true:
		elite_used = used1
		elite2_used = used2
		elite3_used = used3
		down = down.slice(0, FORK_FROM)
		for i in range(FORK_FROM, NODE_COUNT):
			down.append(_make_node(i, random_encounters))
		tries += 1
		if not random_encounters or tries >= 24 or _fork_face(down) != _fork_face(up):
			break
	elite_used = used1
	elite2_used = used2
	elite3_used = used3
	return [up, down]


## 分叉口那一站在地图上长什么样（事件看不出具体种类，所以只比类型和是否精英）。
func _fork_face(lane_nodes: Array) -> String:
	var n: Dictionary = lane_nodes[FORK_FROM]
	return String(n["type"]) + ("+" if bool(n.get("elite", false)) else "")


## 第 i 站的节点：固定站（酒馆 / 商店 / BOSS）之外，按档位随机抽内容。
func _make_node(i: int, random_encounters: bool) -> Dictionary:
	var row: Array = RAW_NODES[i]
	var node := {
		"index": i,
		"type": "battle",
		"name": String(row[1]),
		"hp": int(row[2]),
		"atk": int(row[3]),
		"spd": int(row[4]),
		"boss": i == NODE_COUNT - 1,
		"kind": "goblin",
		"count": 1,
		"xp": 0,
	}
	if i == 0:
		# 第 1 站固定普通战斗（第二关的第 1 站是四级：骷髅战士）
		if random_encounters:
			if chapter >= 2:
				_make_tier4(node)
			else:
				_make_tier1(node)
		else:
			node["xp"] = TIER4_XP if chapter >= 2 else TIER1_XP
	elif TAVERN_STATIONS.has(i):
		# 第 5 / 10 站固定是酒馆
		_make_tavern(node)
	elif i == SHOP_STATION:
		# 第 15 站固定是商店（进 BOSS 前最后一个补给点）
		_make_shop(node)
	elif node["boss"]:
		# 关底 BOSS 随机三选一：哥布林将军带一队哥布林 / 森林石头人（2×2）+ 一只石头人 / 白虎（3×3）
		if random_encounters:
			match randi() % 3:
				1:
					_make_forest_golem_boss(node)
					return node
				2:
					_make_white_tiger_boss(node)
					return node
		# 关底：哥布林将军（战吼 / 跳劈）+ 狂战士 + 飞斧手 + 刺客 + 2 刀手
		node["kind"] = "goblins"
		node["name"] = "哥布林将军"
		node["xp"] = BOSS_XP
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
			{"kind": "goblin_thief", "name": "哥布林刺客", "hp": THIEF_HP,
				"atk": THIEF_ATK, "spd": THIEF_SPD, "range": 1, "move": THIEF_MOVE,
				"count": 1},
			{"kind": "goblin_blade", "name": "哥布林刀手", "hp": BLADE_HP,
				"atk": BLADE_ATK, "spd": BLADE_SPD, "range": 1, "count": 2},
		]
	elif not random_encounters:
		# 确定性模式：除固定酒馆外一律普通战斗（方便测试复现）
		node["xp"] = TIER1_XP if i < TIER1_STATIONS else TIER2_XP
	else:
		_randomize_node(node, i)
	return node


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


## 给节点随机抽类型：普通战斗 / 事件 / 宝箱 / 商店（酒馆只在第 5、10 站）。
## 宝箱和商店各 15%，剩下的概率由战斗和事件平分。
func _randomize_node(node: Dictionary, i: int) -> void:
	# 第一关的三种精英（熊 / 石头人 / 狼骑兵）只在第一关出现；第二关的精英还没定义
	var ch1 := chapter <= 1
	# 第 2～4 站：熊 25% / 战斗 30% / 事件 30% / 宝箱 15%（精英每局最多一次；这一段没有商店）
	if ch1 and ELITE_STATIONS.has(i) and not elite_used:
		var bear_roll := randi() % 100
		var bear_half := int((100 - ELITE_PCT - CHEST_PCT) * 0.5)  # 战斗 / 事件各 30%
		if bear_roll < ELITE_PCT:
			_make_bear_elite(node)
			elite_used = true
		elif bear_roll < ELITE_PCT + bear_half:
			_make_station_battle(node, i)
		elif bear_roll < ELITE_PCT + bear_half * 2:
			_make_event(node)
		else:
			_make_chest(node)
		return
	# 第 6～9 站：先有 1/4 概率换成「二级精英」（每局最多一次），没抽到就照旧四选一
	if ch1 and ELITE2_STATIONS.has(i) and not elite2_used and randi() % 4 == 0:
		_make_golem_elite(node)
		return
	# 第 11～14 站：先有 1/4 概率换成「三级精英」（每条路最多一次），没抽到就照旧四选一
	if ch1 and ELITE3_STATIONS.has(i) and not elite3_used and randi() % 4 == 0:
		_make_wolf_elite(node)
		return
	# 其余站点：有对应档位战斗的 → 战斗 / 事件 / 商店 / 宝箱；
	# 没有对应档位的（第 10 站以后的普通站）→ 只有事件 / 商店 / 宝箱
	if battle_tier(i) == 0:
		var plain_roll := randi() % 100
		if plain_roll < 100 - CHEST_PCT - SHOP_PCT:
			_make_event(node)
		elif plain_roll < 100 - CHEST_PCT:
			_make_shop(node)
		else:
			_make_chest(node)
		return
	# 战斗 35% / 事件 35% / 商店 15% / 宝箱 15%
	var roll := randi() % 100
	var half := int((100 - CHEST_PCT - SHOP_PCT) * 0.5)  # 战斗 / 事件各 35%
	if roll < half:
		_make_station_battle(node, i)
	elif roll < half * 2:
		_make_event(node)
	elif roll < half * 2 + SHOP_PCT:
		_make_shop(node)
	else:
		_make_chest(node)


## 这一站如果抽到战斗，应该是几级：1 = 一级（第 1～4 站）、2 = 二级（第 6～9 站）、
## 4 = 四级（第二关第 1～5 站），0 = 没有战斗。
func battle_tier(i: int) -> int:
	if chapter >= 2:
		# 第二关：第 1～5 站是四级普通战斗（骷髅战士）
		# 6～14 站的五级 / 六级敌人还没定义，先也刷四级
		if (i >= TIER4_FROM and i <= TIER4_TO) \
				or (i >= TIER2_FROM and i <= TIER2_TO) \
				or (i >= TIER3_FROM and i <= TIER3_TO):
			return 4
		return 0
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
		4:
			_make_tier4(node)
		_:
			_make_tier3(node)

## 二级精英（第 6～9 站，每局最多一次）：一只石头人。
func _make_golem_elite(node: Dictionary) -> void:
	elite2_used = true
	node["type"] = "battle"
	node["elite"] = true
	node["kind"] = "golem_elite"
	node["name"] = "石头人"
	node["hp"] = GOLEM_HP
	node["atk"] = GOLEM_ATK
	node["spd"] = GOLEM_SPD
	node["move"] = GOLEM_MOVE
	node["range"] = GOLEM_RANGE
	node["quake_pct"] = GOLEM_QUAKE_PCT
	node["cd"] = GOLEM_QUAKE_CD
	node["count"] = 1
	node["xp"] = GOLEM_XP


## 关底 BOSS（随机二选一）：森林石头人（2×2 占 4 格）+ 一只石头人。
func _make_forest_golem_boss(node: Dictionary) -> void:
	node["type"] = "battle"
	node["kind"] = "forest_golem"
	node["name"] = "森林石头人"
	node["count"] = 2
	node["hp"] = FOREST_GOLEM_HP
	node["atk"] = FOREST_GOLEM_ATK
	node["spd"] = FOREST_GOLEM_SPD
	node["xp"] = BOSS_XP
	node["units"] = [
		{"kind": "forest_golem", "name": "森林石头人", "hp": FOREST_GOLEM_HP,
			"atk": FOREST_GOLEM_ATK, "spd": FOREST_GOLEM_SPD, "range": 1,
			"move": FOREST_GOLEM_MOVE, "crit": FOREST_GOLEM_CRIT, "size": 2,
			"cell": [24, 11], "count": 1,
			"quake_pct": GOLEM_QUAKE_PCT, "quake_cd": FOREST_GOLEM_QUAKE_CD,
			"fossil_cd": FOREST_GOLEM_FOSSIL_CD,
			"moss_cd": FOREST_GOLEM_MOSS_CD, "moss_pct": FOREST_GOLEM_MOSS_PCT,
			"fossil": {"name": "石头人", "hp": GOLEM_HP, "atk": GOLEM_ATK,
				"spd": GOLEM_SPD, "move": GOLEM_MOVE, "range": GOLEM_RANGE,
				"quake_pct": GOLEM_QUAKE_PCT, "cd": GOLEM_QUAKE_CD}},
		{"kind": "golem", "name": "石头人", "hp": GOLEM_HP, "atk": GOLEM_ATK,
			"spd": GOLEM_SPD, "range": GOLEM_RANGE, "move": GOLEM_MOVE,
			"quake_pct": GOLEM_QUAKE_PCT, "cd": GOLEM_QUAKE_CD, "count": 1,
			"cell": [23, 13]},
	]


## 关底 BOSS（随机三选一）：白虎（3×3 占 9 格），技能「飞走」「跳劈」「飞爪」。
func _make_white_tiger_boss(node: Dictionary) -> void:
	node["type"] = "battle"
	node["kind"] = "white_tiger"
	node["name"] = "白虎"
	node["count"] = 1
	node["hp"] = TIGER_HP
	node["atk"] = TIGER_ATK
	node["spd"] = TIGER_SPD
	node["xp"] = BOSS_XP
	node["units"] = [
		{"kind": "white_tiger", "name": "白虎", "hp": TIGER_HP, "atk": TIGER_ATK,
			"spd": TIGER_SPD, "range": TIGER_RANGE, "move": TIGER_MOVE,
			"dodge": TIGER_DODGE, "crit": TIGER_CRIT, "size": 3,
			"cell": [23, 11], "count": 1,
			"flee_cd": TIGER_FLEE_CD, "flee_turns": TIGER_FLEE_TURNS,
			"flee_dodge": TIGER_FLEE_DODGE, "flee_move": TIGER_FLEE_MOVE,
			"claw_cd": TIGER_CLAW_CD,
			"tiger_roar_cd": TIGER_ROAR_CD, "tiger_roar_turns": TIGER_ROAR_TURNS,
			"tiger_roar_atk": TIGER_ROAR_ATK, "tiger_roar_crit": TIGER_ROAR_CRIT},
	]


## 三级精英（第 11～14 站，每条路最多一次）：一只哥布林狼骑兵 + 5 条狼。
func _make_wolf_elite(node: Dictionary) -> void:
	elite3_used = true
	node["type"] = "battle"
	node["elite"] = true
	node["kind"] = "wolf_rider"
	node["name"] = "狼骑兵小队"
	node["hp"] = RIDER_HP
	node["atk"] = RIDER_ATK
	node["spd"] = RIDER_SPD
	node["count"] = 6
	node["xp"] = RIDER_XP
	node["units"] = [
		{"kind": "wolf_rider", "name": "哥布林狼骑兵", "hp": RIDER_HP, "atk": RIDER_ATK,
			"spd": RIDER_SPD, "range": 1, "count": 1, "cell": [22, 12]},
		{"kind": "wolf", "name": "狼", "hp": WOLF_HP, "atk": WOLF_ATK, "spd": WOLF_SPD,
			"range": 1, "count": 5, "cells": [[23, 12], [22, 10], [22, 14], [21, 11], [21, 13]]},
	]


## 三级普通战斗（第 11～14 站）：一个哥布林狂战士 + 两个哥布林新兵。
## 四级普通战斗（第二关）：两种阵容各 1/2
##   A 三只骷髅战士（100 血 / 攻 10 / 速 10 / 移 3 / 射 1）
##   B 一只骷髅战士 + 两只骷髅弓箭手（70 血 / 攻 16 / 速 9 / 移 3 / 射 4 / 闪避 10%）
func _make_tier4(node: Dictionary) -> void:
	node["type"] = "battle"
	node["xp"] = TIER4_XP
	match randi() % 2:
		0:
			node["kind"] = "skeletons"
			node["name"] = "骷髅战士"
			node["hp"] = SKELETON_HP
			node["atk"] = SKELETON_ATK
			node["spd"] = SKELETON_SPD
			node["count"] = SKELETON_COUNT
			node["move"] = SKELETON_MOVE
			node["range"] = 1
			node.erase("units")
		_:
			node["kind"] = "skeletons"
			node["name"] = "骷髅弓队"
			node["hp"] = SKELETON_HP
			node["atk"] = SKELETON_ATK
			node["spd"] = SKELETON_SPD
			node["count"] = 3
			node["move"] = SKELETON_MOVE
			node["range"] = 1
			node["units"] = [
				{"kind": "skeleton", "name": "骷髅战士", "hp": SKELETON_HP,
					"atk": SKELETON_ATK, "spd": SKELETON_SPD, "range": 1,
					"move": SKELETON_MOVE, "count": 1, "cell": [22, 12]},
				{"kind": "skeleton_archer", "name": "骷髅弓箭手",
					"hp": SKELETON_ARCHER_HP, "atk": SKELETON_ARCHER_ATK,
					"spd": SKELETON_ARCHER_SPD, "range": SKELETON_ARCHER_RANGE,
					"move": SKELETON_ARCHER_MOVE, "dodge": SKELETON_ARCHER_DODGE,
					"count": SKELETON_ARCHER_COUNT,
					"cells": [[24, 10], [24, 14]]},
			]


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
	match randi() % 4:
		0:
			node["kind"] = "campfire"
		1:
			node["kind"] = "journal"
		2:
			node["kind"] = "thorns"
		_:
			node["kind"] = "priest"


func _make_chest(node: Dictionary) -> void:
	node["type"] = "chest"
	node["kind"] = "chest"
	node["name"] = "宝箱"


## 第 i 站、第 lane_of 条路的节点；分叉前只有一条路，lane_of 传什么都一样。
func node_at(i: int, lane_of: int) -> Dictionary:
	if i >= FORK_FROM and lane_of == LANE_DOWN and i < nodes_alt.size():
		return nodes_alt[i]
	return nodes[i]


func current_node() -> Dictionary:
	return node_at(mini(progress, NODE_COUNT - 1), lane)


## 站在分叉口：第 8 站还没选路，两条路都能走。
func at_fork() -> bool:
	return progress == FORK_FROM and lane < 0


## 在分叉口选一条路并锁定；选过之后、或不在分叉口时无效。
func choose_lane(lane_of: int) -> void:
	if not at_fork() or (lane_of != LANE_UP and lane_of != LANE_DOWN):
		return
	lane = lane_of


func is_complete() -> bool:
	return progress >= NODE_COUNT


## 通关当前关之后，后面还有没有下一关。
func can_enter_next_chapter() -> bool:
	return is_complete() and chapter < CHAPTER_COUNT


## 进入下一关：保留队伍（等级 / 转职）、宝物、物品、金币，全队回满血满气，
## 重新生成一条全新的 16 站路线；进度回到第 1 站。
func next_chapter() -> bool:
	if not can_enter_next_chapter():
		return false
	chapter += 1
	progress = 0
	lane = -1
	failed = false
	last_level_ups = []
	pending_gold = 0
	pending_gold_claimed = false
	pending_treasure = ""
	pending_treasure_claimed = false
	shop_stock = []
	shop_bought = []
	shop_items = []
	shop_items_bought = []
	elite_used = false
	elite2_used = false
	elite3_used = false
	# 到新一关：全队回满血、满气
	for m in party:
		m["hp"] = member_max_hp(m)
		var mmax := int(m.get("mana_max", 0))
		if mmax > 0:
			m["mana"] = mmax
	var lanes: Array = _build_nodes(true)
	nodes = lanes[0]
	nodes_alt = lanes[1]
	return true


## 当前站点该进哪个界面：tavern / chest / journal / campfire / thorns / priest / battle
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
		var k := String(node.get("kind", ""))
		if k == "journal" or k == "thorns" or k == "priest":
			return k
		return "campfire"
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
	if has_treasure("bread"):
		queue_fx("bread")
	var ratio := TAVERN_HEAL_RATIO + (BREAD_TAVERN_HEAL if has_treasure("bread") else 0.0)
	for m in party:
		var mx := member_max_hp(m)
		m["hp"] = mini(mx, int(m["hp"]) + int(round(mx * ratio)))


## 进入事件站（篝火 / 冒险者日志 / 荆棘金币 / 路过的牧师）：有「蜥蜴蛋」时队伍每人 +30 经验。
func on_enter_event() -> void:
	if not has_treasure("lizard_egg"):
		return
	add_xp_all(LIZARD_EGG_XP)
	queue_fx("lizard_egg")


## 进入战斗前的增益：有「蛋糕」时，BOSS 战开打前全队回 25% 生命上限。
func on_enter_battle(node: Dictionary) -> void:
	if not bool(node.get("boss", false)):
		return
	if has_treasure("cake"):
		heal_party(CAKE_BOSS_HEAL)
		queue_fx("cake")


## 商店摆货：第一行从道具里随机抽 4 格（有放回，同一样可能出现好几格）；
## 第二行从还没拿到、且队伍里有对应职业的宝物（通用宝物也算）里随机抽 4 件，
## 黄金系列也只在商店出，所以这里连它们一起抽。
func roll_shop() -> void:
	shop_bought = []
	shop_items_bought = []
	shop_items = []
	for i in SHOP_ITEM_SLOTS:
		shop_items.append(String(ITEM_IDS[randi() % ITEM_IDS.size()]))
	var pool := _treasure_pool(true, true)
	pool.shuffle()
	shop_stock = pool.slice(0, mini(SHOP_STOCK, pool.size()))


## 这件货在商店卖多少：消耗品按 ITEMS 里的 price，黄金系列 GOLD_SHOP_PRICE，其余 SHOP_PRICE。
## 有「翼龙蛋」时所有宝物半价（120 → 60、210 → 105），消耗品原价。
func shop_price(id: String) -> int:
	if ITEMS.has(id):
		return int(ITEMS[id]["price"])
	var base := GOLD_SHOP_PRICE if GOLD_TREASURES.has(id) else SHOP_PRICE
	if has_treasure("ptero_egg"):
		base = int(base / 2)
	return base


## 这个 id 是不是消耗品。
func is_item(id: String) -> bool:
	return ITEMS.has(id)


## 买一件道具：得是这家店第一行摆出来的，且每家商店每样只能买 1 次；买下存进背包（不进宝物栏）。
func shop_buy_item(id: String) -> bool:
	if not ITEMS.has(id) or not shop_items.has(id) or shop_items_bought.has(id):
		return false
	var price := int(ITEMS[id]["price"])
	if gold < price:
		return false
	gold -= price
	items[id] = item_count(id) + 1
	shop_items_bought.append(id)
	return true


## 背包里某件消耗品有多少个。
func item_count(id: String) -> int:
	return int(items.get(id, 0))


## 用掉一件消耗品：数量不够返回 false。
func consume_item(id: String) -> bool:
	if item_count(id) <= 0:
		return false
	items[id] = item_count(id) - 1
	return true


## 买一件：金币够、还没买过、还没拥有才成功。
func shop_buy(id: String) -> bool:
	if ITEMS.has(id):
		return shop_buy_item(id)
	if SPECIAL_TREASURES.has(id):
		return false          # 特殊宝物不上架
	if not shop_stock.has(id) or shop_bought.has(id) or treasures.has(id):
		return false
	var price := shop_price(id)
	if gold < price:
		return false
	gold -= price
	treasures.append(id)
	shop_bought.append(id)
	return true


## 离开商店：推进路线；有「鹌鹑蛋」时金币 +40%（四舍五入）。
## 返回这次拿到的加成金币（没有触发就是 0）。
func leave_shop() -> int:
	var bonus := 0
	if has_treasure("quail_egg"):
		bonus = int(round(float(gold) * 0.4))
		gold += bonus
		queue_fx("quail_egg")
	progress += 1
	return bonus


## 进入商店：有「曲奇」时全队回复 15% 生命上限。
## （商店站点还没做，这个函数先留着给以后用。）
func enter_shop() -> void:
	if not has_treasure("cookie"):
		return
	heal_party(COOKIE_SHOP_HEAL)
	queue_fx("cookie")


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


## 荆棘金币：全队各掉 THORN_HP 血（最低留 1 血，不会有人倒在路上），换 THORN_GOLD 金币。
func thorn_gold() -> void:
	for m in party:
		m["hp"] = maxi(1, int(m["hp"]) - THORN_HP)
	gold += THORN_GOLD


## 路过的牧师「接受馈赠」：白得一件消耗品——70% 小血瓶，30% 其他道具（其余道具等概率）。
## 返回得到的道具 id。
func priest_gift() -> String:
	var got := "small_potion"
	if randi() % 100 >= 70:
		var others: Array = []
		for id in ITEMS.keys():
			if String(id) != "small_potion":
				others.append(String(id))
		if not others.is_empty():
			got = String(others[randi() % others.size()])
	items[got] = item_count(got) + 1
	return got


## 路过的牧师：钱够不够付 PRIEST_GOLD。
func can_pay_priest() -> bool:
	return gold >= PRIEST_GOLD


## 路过的牧师：付 PRIEST_GOLD 金币，全队回复 PRIEST_HEAL 的生命上限；钱不够就什么都不做，返回 false。
func priest_heal() -> bool:
	if not can_pay_priest():
		return false
	gold -= PRIEST_GOLD
	heal_party(PRIEST_HEAL)
	return true


## 事件结算：choice = "heal" / "max_hp" / "chest" / "journal" / "thorns" / "priest" / "leave"。
## "leave" 什么都不做，只推进；宝箱返回拿到的宝物 id；宝物全都拿过了就是空箱，返回 ""。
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
	elif choice == "thorns":
		thorn_gold()
	elif choice == "priest":
		if not priest_heal():
			return got          # 金币不够：什么都不发生，也不推进
	elif choice == "priest_gift":
		got = priest_gift()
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


## 这一场战斗实际能拿到的总经验（含宝物加成：鹅蛋 +15%，四舍五入）。
func battle_xp_total() -> int:
	var base := int(current_node().get("xp", 0))
	if base <= 0:
		return 0
	if has_treasure("goose_egg"):
		return base + (base * GOOSE_EGG_XP_PCT + 50) / 100
	return base


## 这一场经验平摊的人数：满级的队员不参与，阵亡的照常参与。
func xp_share_count(records: Array) -> int:
	var n := 0
	for r in records:
		var idx := int(r.get("index", -1))
		if idx < 0 or idx >= party.size():
			continue
		if level_of(party[idx]) < MAX_LEVEL:
			n += 1
	return maxi(1, n)


## 单个队员的升级结算（补上生命上限的差值）。
## 只算不写：预测这场战斗结算后谁会升级（给战斗内的升级特效用）。
func preview_level_ups(records: Array) -> Array:
	var out: Array = []
	var xp_total := battle_xp_total()
	if xp_total <= 0:
		return out
	var share_count := xp_share_count(records)
	for r in records:
		var idx := int(r.get("index", -1))
		if idx < 0 or idx >= party.size():
			continue
		var m: Dictionary = party[idx]
		var lv := level_of(m)
		if lv >= MAX_LEVEL:
			continue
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


## 宝物机制生效了，但界面还没播特效（比如正好在切场景）：先记下来。
func queue_fx(id: String) -> void:
	if id != "" and not pending_fx.has(id):
		pending_fx.append(id)


## 界面取走这些待播的特效（取完就清空）。
func take_fx() -> Array:
	var out := pending_fx.duplicate()
	pending_fx.clear()
	return out


func has_treasure(id: String) -> bool:
	return treasures.has(id)


## 直接给一件宝物（事件 / 特殊渠道用）：不经过商店 / 宝箱 / 掉落的随机池。
## 已有或 id 不存在时返回 false。
func grant_treasure(id: String) -> bool:
	if not TREASURES.has(id) or treasures.has(id):
		return false
	treasures.append(id)
	queue_fx(id)
	return true


## 还没拥有、没锁住的宝物池。match_party = true 时再按队伍职业过滤：
## 只留队伍里有的职业的宝物 + 通用宝物（比方只有剑士时，弓手 / 法师宝物不会出现）。
## with_gold = false（默认）时不含黄金系列 —— 宝箱和精英掉落抽不到，只有商店传 true。
func _treasure_pool(match_party := true, with_gold := false) -> Array:
	var pool: Array = []
	for id in TREASURES:
		var tid := String(id)
		if LOCKED_TREASURES.has(tid) or SPECIAL_TREASURES.has(tid) or treasures.has(tid):
			continue
		if not with_gold and GOLD_TREASURES.has(tid):
			continue
		if match_party:
			var job := String((TREASURES[tid] as Dictionary).get("job", ""))
			if job != "" and not has_job(job):
				continue
		pool.append(tid)
	return pool


## 从宝物池里随机抽一件；池子空了返回 ""。
func _roll_treasure(match_party := true) -> String:
	var pool := _treasure_pool(match_party)
	if pool.is_empty():
		return ""
	return String(pool[randi() % pool.size()])


## 从还没拿过、且队伍里有对应职业的宝物（通用宝物也算）里随机开一个；全拿过了就是空箱。
func open_chest() -> String:
	var got := _roll_treasure()
	if got != "":
		treasures.append(got)
	return got


# ---- 战斗结算 ----

## 这一场是不是关底 BOSS 战。
func is_boss_fight() -> bool:
	return bool(current_node().get("boss", false))


## 这一场战斗的金币区间：BOSS 战 100～120 / 精英战 45～55 / 普通战 25～35。
func battle_gold_range() -> Vector2i:
	if is_boss_fight():
		return Vector2i(GOLD_BOSS_MIN, GOLD_BOSS_MAX)
	if bool(current_node().get("elite", false)):
		return Vector2i(GOLD_ELITE_MIN, GOLD_ELITE_MAX)
	return Vector2i(GOLD_NORMAL_MIN, GOLD_NORMAL_MAX)


## 随机一件还没拥有、且队伍里有对应职业的黄金系列宝物（只在商店和 BOSS 战出）；
## 没有符合条件的返回 ""。
func roll_gold_treasure() -> String:
	var pool: Array = []
	for id in GOLD_TREASURES:
		var tid := String(id)
		if treasures.has(tid) or SPECIAL_TREASURES.has(tid):
			continue
		var job := String((TREASURES[tid] as Dictionary).get("job", ""))
		if job != "" and not has_job(job):
			continue
		pool.append(tid)
	if pool.is_empty():
		return ""
	return String(pool[randi() % pool.size()])


## 这一场战斗的金币数额（只算不写）：先摇出来记在 pending_gold，
## 玩家在战利品弹窗里点了金币那一行才入账。
func roll_battle_gold() -> int:
	var r := battle_gold_range()
	pending_gold = randi_range(r.x, r.y)
	pending_gold_claimed = false
	return pending_gold


## 玩家点了战利品弹窗的金币行：把这一场的金币入账。返回入账数额（没得领就 0）。
func claim_battle_gold() -> int:
	if pending_gold <= 0 or pending_gold_claimed:
		return 0
	pending_gold_claimed = true
	gold += pending_gold
	last_gold_gain = pending_gold
	return pending_gold


## 这一场战斗掉落的宝物（只算不写），记在 pending_treasure，玩家在弹窗里点了宝物那一行
## 才入账。BOSS 战：随机一件还没拥有、且队伍里有对应职业的黄金系列宝物；精英战：从还没拥有、且队伍里有
## 对应职业的宝物（通用宝物也算）里随机抽一件；普通战没有。
func roll_battle_treasure() -> String:
	pending_treasure = ""
	pending_treasure_claimed = false
	if is_boss_fight():
		pending_treasure = roll_gold_treasure()
	elif bool(current_node().get("elite", false)):
		pending_treasure = _roll_treasure()
	return pending_treasure


## 玩家点了战利品弹窗的宝物行：把这一场掉落的宝物放进宝物栏。返回宝物 id（没得领就 ""）。
func claim_battle_treasure() -> String:
	if pending_treasure == "" or pending_treasure_claimed:
		return ""
	pending_treasure_claimed = true
	treasures.append(pending_treasure)
	return pending_treasure


## 战利品清单（只算不写，给战斗结束的战利品弹窗用）：金币一行；
## 精英战多一件宝物一行，BOSS 战多一件黄金系列宝物一行。经验和升级不进清单，照常在离开战斗时结算。
func preview_loot() -> Array:
	var out: Array = []
	out.append({"kind": "gold", "name": "金币", "text": "+%d" % roll_battle_gold(),
		"note": "点击这一行领取"})
	var tid := roll_battle_treasure()
	if tid != "":
		var info: Dictionary = TREASURES.get(tid, {})
		out.append({"kind": "treasure", "id": tid, "name": String(info.get("name", tid)),
			"text": "", "note": String(info.get("desc", "")),
			"icon": String(info.get("icon", "")), "color": String(info.get("color", "f06a80"))})
	return out


## records: [{index, hp, alive?, mana?}] —— 队伍里每个人都要有一条。
## 活着的人按残血写回；**阵亡的人下一场仍然出战，但只有 1 血、一半气**。
## 经验按未满级的人数平分（阵亡也拿，满级的不参与），够经验就升级（生命上限 ×1.1、攻击 ×1.1）。
## auto_loot = false：战利品交给弹窗处理（玩家点了那一行才入账），这里不再自动发。
func finish_battle(won: bool, records: Array, auto_loot := true) -> void:
	var claimed := pending_gold if (not auto_loot and pending_gold_claimed) else 0
	last_gold_gain = 0
	pending_gold = 0
	pending_gold_claimed = false
	pending_treasure = ""
	pending_treasure_claimed = false
	if not won:
		failed = true
		return
	var is_elite := bool(current_node().get("elite", false))
	if auto_loot:
		# 金币：普通战 25～35，精英战 45～55，BOSS 战 100～120
		var r := battle_gold_range()
		last_gold_gain = randi_range(r.x, r.y)
		gold += last_gold_gain
		# 精英战：随机掉落一件还没拥有、队伍里有对应职业的宝物；BOSS 战：随机一件黄金系列
		var drop := ""
		if is_boss_fight():
			drop = roll_gold_treasure()
		elif is_elite:
			drop = _roll_treasure()
		if drop != "":
			treasures.append(drop)
	else:
		# 弹窗里点过才入账；没点就一分没有（宝物同理，点的时候已经进了宝物栏）
		last_gold_gain = claimed

	var xp_total := battle_xp_total()
	var share_count := xp_share_count(records)
	last_level_ups = []
	if xp_total > 0 and has_treasure("goose_egg"):
		queue_fx("goose_egg")        # 回到地图时宝物栏图标闪一下（不弹提示）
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
			if xp_total > 0 and level_of(m) < MAX_LEVEL:
				m["xp"] = xp_of(m) + float(xp_total) / float(share_count)
			_level_up(m)
			break
	# 宝物「西瓜」：剑士每场胜利后回复 10% 生命上限
	if has_treasure("watermelon"):
		for m in party:
			if String(m["job"]) == "swordsman":
				var heal := int(round(float(member_max_hp(m)) * WATERMELON_HEAL))
				m["hp"] = mini(member_max_hp(m), int(m["hp"]) + heal)
				queue_fx("watermelon")
	# 剑士满 5 级 → 等一次转职选择
	_check_promotion()

	progress += 1


## 失败：本次远征结束，等玩家在路线图上重开。
func mark_failed() -> void:
	failed = true
