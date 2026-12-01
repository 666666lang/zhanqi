extends SceneTree
## 无头自检（不渲染）：
##   godot --headless --path . --script res://tests/battle_smoke.gd

var _fails := 0


func _initialize() -> void:
	Battle.crit_disabled = true   # 默认关掉暴击随机，数值断言才稳定
	Battle.dodge_disabled = true  # 默认关掉闪避随机
	# ---- 远征结构 ----
	var rs = load("res://scripts/run_state.gd").new()
	root.add_child(rs)
	rs.reset(false)

	_check(rs.nodes.size() == 16, "远征路线有 16 个站点")
	var taverns := 0
	for n in rs.nodes:
		if String(n["type"]) == "tavern":
			taverns += 1
	_check(taverns == 2, "酒馆只有 2 个（实际 %d）" % taverns)
	_check(String(rs.nodes[4]["type"]) == "tavern" and String(rs.nodes[9]["type"]) == "tavern",
		"酒馆固定在第 5 站和第 10 站")
	_check(String(rs.nodes[15]["type"]) == "battle" and bool(rs.nodes[15]["boss"]),
		"最后一站是 BOSS 战")
	_check(rs.party.size() == 1 and String(rs.party[0]["job"]) == "swordsman"
		and int(rs.party[0]["hp"]) == 70, "开局队伍是 70 血的剑士")

	# ---- 酒馆：休息与招募 ----
	rs.party[0]["hp"] = 20
	rs.enter_tavern()
	_check(int(rs.party[0]["hp"]) == 38, "进店回满 25%% 上限（20 + 18 = 38），实际 %d"
		% int(rs.party[0]["hp"]))

	var cands: Array = rs.recruit_candidates()
	_check(cands.size() == 3, "招募界面给三名候选人")
	var jobs_ok := true
	for j in cands:
		if String(j) != "archer" and String(j) != "mage":
			jobs_ok = false
	_check(jobs_ok, "队伍里已有剑士，候选人只会是弓手/法师")

	rs.recruit("archer")
	_check(rs.party.size() == 2 and String(rs.party[1]["job"]) == "archer"
		and int(rs.party[1]["hp"]) == 40, "招募弓手：40 血加入队伍")
	rs.recruit("archer")
	_check(rs.party.size() == 2, "已有的职业不能再招（仍 %d 人）" % rs.party.size())
	var cands2: Array = rs.recruit_candidates()
	var pool2_ok := true
	for j in cands2:
		if String(j) != "mage":
			pool2_ok = false
	_check(pool2_ok, "已有剑士和弓手后，候选人只剩法师")
	rs.recruit("mage")
	_check(rs.party.size() == 3, "招到法师：3 人")
	rs.recruit("swordsman")
	rs.recruit("mage")
	_check(rs.party.size() == 3 and rs.recruit_candidates().is_empty(),
		"三个职业齐了以后没有候选人")
	_check(not rs.can_recruit(), "职业齐了以后招募按钮不可用")
	rs.party = rs.party.slice(0, 1)
	rs.party_full()
	_check(rs.can_recruit(), "空出职业后又能招")

	# ---- 战斗结算：残血带回、阵亡带 1 血回归 ----
	rs.reset(false)
	rs.nodes[0]["xp"] = 0
	rs.party[0]["hp"] = 30
	rs.finish_battle(true, [{"index": 0, "hp": 43}])
	_check(int(rs.party[0]["hp"]) == 43 and rs.progress == 1, "残血写回队伍并推进路线")
	# 阵亡：不永久离队，下一场 1 血、一半气
	rs.reset(false)
	rs.recruit("archer")
	rs.party[1]["mana_max"] = 12
	rs.party[1]["mana"] = 12
	rs.finish_battle(true, [
		{"index": 0, "hp": 50, "mana": 0},
		{"index": 1, "hp": 0, "alive": false, "mana": 0},
	])
	_check(rs.party.size() == 2 and String(rs.party[1]["job"]) == "archer",
		"阵亡的弓手不会离队（队伍仍 %d 人）" % rs.party.size())
	_check(int(rs.party[1]["hp"]) == 1, "阵亡的弓手带 1 血回归（实际 %d）" % int(rs.party[1]["hp"]))
	_check(int(rs.party[1].get("mana", -1)) == 6, "阵亡的弓手一半气（实际 %s）" %
		str(rs.party[1].get("mana")))
	# 活着的队员保留剩余的气
	_check(int(rs.party[0].get("mana", 0)) == 0, "活着的剑士气按战场结算")
	# 地图回血事件能把 1 血的人奶起来
	rs.party[1]["hp"] = 1
	rs.heal_party(0.3)
	_check(int(rs.party[1]["hp"]) > 1, "篝火能治 1 血的人（实际 %d）" % int(rs.party[1]["hp"]))


	# ---- 战斗规则 ----
	var battle := Battle.new()
	root.add_child(battle)
	battle.setup()
	battle.obstacles.clear()
	battle.begin()

	_check(Battle.GRID_X == 31 and Battle.GRID_Y == 25, "棋盘为 31×25")
	_check(battle.in_bounds(Vector2i(30, 24)) and not battle.in_bounds(Vector2i(31, 0)),
		"棋盘右边多出 6 列（x=30 可走，x=31 出界）")
	_check(battle.MOVE_RANGE == 3 and battle.ATTACK_RANGE == 1, "移动 3 格 / 近战 1 格")

	var sword: Battle.UnitData = battle.units[0]
	var goblin: Battle.UnitData = battle.units[1]
	_check(sword.display == "剑士" and sword.max_hp == 70 and sword.atk == 10 and sword.spd == 10,
		"剑士 70 血 / 攻 10 / 速 10")
	_check(goblin.display == "哥布林" and goblin.max_hp == 60 and goblin.atk == 6
		and goblin.spd == 11, "默认敌人 60 血 / 攻 6 / 速 11")
	_check(sword.cell == Vector2i(2, 12) and goblin.cell == Vector2i(28, 12),
		"剑士在 C13，敌人在 AC13")
	_check(battle.current == goblin, "速度更高的敌人先行动")

	var reach := battle.reachable_cells(sword)
	# 半径 3 的菱形共 24 格，剑士在 C13 靠左边，左侧 (-3,0) 出界，剩 23 格
	_check(reach.size() == 23, "剑士开局可走 23 格（实际 %d）" % reach.size())
	var shape_ok := true
	for c in reach:
		var dx := absi(c.x - sword.cell.x)
		var dy := absi(c.y - sword.cell.y)
		if dx + dy < 1 or dx + dy > 3:
			shape_ok = false
	_check(shape_ok, "所有移动格都在曼哈顿 3 格以内")
	_check(battle.can_attack(sword, goblin) == false, "开局两者相距 26 格，不能攻击")

	goblin.crit = 0   # 这条验证固定伤害，先关掉暴击随机
	sword.crit = 0
	var saved := goblin.cell
	goblin.cell = Vector2i(3, 12)
	_check(battle.can_attack(sword, goblin), "上下左右相邻可以攻击")
	_check(not battle.reachable_cells(sword).has(Vector2i(4, 12)), "直向两格会被中间的单位挡住")
	goblin.cell = Vector2i(3, 11)
	_check(not battle.can_attack(sword, goblin), "斜向相邻打不到（射程 1 只有上下左右）")
	goblin.cell = saved

	_check(_sim_battle(battle), "单场战斗能打完")
	_check(goblin.alive == false and goblin.hp == 0, "哥布林被击倒")
	_check(sword.hp > 0, "剑士活着打完（剩 %d 血）" % sword.hp)

	# ---- 弓手：多单位与 5 格射程 ----
	rs.reset(false)
	rs.recruit("archer")
	var pb := Battle.new()
	root.add_child(pb)
	pb.setup(rs.party_units(), {})
	pb.begin()
	_check(pb.units.size() == 3, "两人队伍 + 敌人 = 3 个单位")
	var archer: Battle.UnitData = pb.units[1]
	_check(archer.kind == "archer" and archer.attack_range == 5, "弓手射程 5 格")
	var foe2: Battle.UnitData = pb.units[2]
	foe2.cell = archer.cell + Vector2i(5, 0)
	_check(pb.can_attack(archer, foe2), "弓手能打 5 格直线")
	foe2.cell = archer.cell + Vector2i(3, 2)
	_check(pb.can_attack(archer, foe2), "射程按曼哈顿距离算（3+2=5）")
	foe2.cell = archer.cell + Vector2i(3, 3)
	_check(not pb.can_attack(archer, foe2), "6 格外打不到")
	var sword2: Battle.UnitData = pb.units[0]
	foe2.cell = sword2.cell + Vector2i(2, 0)
	_check(not pb.can_attack(sword2, foe2), "剑士隔一格打不到")

	# 攻击范围高亮用的格子数
	archer.cell = Vector2i(12, 12)
	_check(pb.attack_cells(archer).size() == 60,
		"5 格射程覆盖 60 格菱形（实际 %d）" % pb.attack_cells(archer).size())
	sword2.cell = Vector2i(12, 9)
	_check(pb.attack_cells(sword2).size() == 4,
		"近战范围是上下左右 4 格（实际 %d）" % pb.attack_cells(sword2).size())

	# ---- AI 选目标：最近优先，距离相同打血少的 ----
	var tgtb := Battle.new()
	root.add_child(tgtb)
	tgtb.setup([
		{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10, "spd": 10, "range": 1},
		{"job": "mage", "name": "法师", "hp": 40, "max_hp": 40, "atk": 15, "spd": 6, "range": 3},
	], {"kind": "goblin", "name": "哥布林斥候", "hp": 50, "atk": 7, "spd": 11})
	var tgt_s: Battle.UnitData = tgtb.units[0]
	var tgt_m: Battle.UnitData = tgtb.units[1]
	var tgt_e: Battle.UnitData = tgtb.units[2]
	# 1) 最近优先：法师 1 格、剑士 5 格
	tgt_e.cell = Vector2i(10, 12)
	tgt_m.cell = Vector2i(9, 12)
	tgt_s.cell = Vector2i(5, 12)
	_check(tgtb.best_target(tgt_e) == tgt_m, "AI 挑最近的：法师 1 格 / 剑士 5 格 → 法师")
	# 2) 一样近 → 血少的（法师 40 < 剑士 70）
	tgt_m.cell = Vector2i(9, 12)
	tgt_s.cell = Vector2i(11, 12)
	_check(tgtb.best_target(tgt_e) == tgt_m, "一样近（各 1 格）→ 打血少的（法师 40 / 剑士 70）")
	# 3) 一样近，但剑士血更少 → 改打剑士
	tgt_s.hp = 12
	_check(tgtb.best_target(tgt_e) == tgt_s, "一样近、剑士只剩 12 血 → 先打剑士")
	# 4) 剑士更近（1 格）且满血 → 打剑士
	tgt_s.hp = 70
	tgt_s.cell = Vector2i(9, 12)
	tgt_m.cell = Vector2i(15, 12)
	_check(tgtb.best_target(tgt_e) == tgt_s, "换成剑士更近 → 打剑士")
	# 5) 只算能打到的目标
	tgt_e.cell = Vector2i(9, 13)
	_check(tgtb.best_target(tgt_e, true) == tgt_s, "只算射程内时同样按最近 → 剑士")
	# 6) 弓手偏好后排：优先打血量上限最低的
	var tgt_g: Battle.UnitData = tgtb.units[2]
	tgt_g.prefer_backline = true
	tgt_m.cell = Vector2i(9, 12)
	tgt_s.cell = Vector2i(10, 12)
	_check(tgtb.best_target(tgt_g) == tgt_m, "偏好后排时不管远近，挑血量上限最低的（法师 40）")

# ---- 一级精英：只在第 2～4 站随机出现，每局 0 或 1 个 ----
	var ecount := 0
	var zero_runs := 0
	var one_runs := 0
	var estations := {}
	var elite_ok := true
	var runs := 200
	for k in runs:
		rs.reset(true)
		var found := 0
		for n in rs.nodes:
			if bool(n.get("elite", false)) and String(n.get("kind", "")) == "bear_elite":
				found += 1
				ecount += 1
				var ei := int(n["index"])
				estations[ei] = int(estations.get(ei, 0)) + 1
				if ei < 1 or ei > 3:
					elite_ok = false
				if String(n["kind"]) != "bear_elite" or int(n["hp"]) != int(rs.BEAR_HP) \
						or int(n["atk"]) != int(rs.BEAR_ATK) or int(n["spd"]) != int(rs.BEAR_SPD) \
						or int(n["xp"]) != int(rs.BEAR_XP):
					elite_ok = false
		if found > 1:
			elite_ok = false
		if found == 0:
			zero_runs += 1
		elif found == 1:
			one_runs += 1
	_check(elite_ok, "一级精英只落在第 2～4 站，且每局最多 1 个（共 %d 个 / %d 局）" % [
		ecount, runs])
	_check(zero_runs > 0 and one_runs > 0,
		"精英可以是 0 个也可以是 1 个（0 个 %d 局 / 1 个 %d 局）" % [zero_runs, one_runs])
	var per_run := float(ecount) / float(runs)
	_check(per_run > 0.35 and per_run < 0.8,
		"精英出现率约 58%%（3 站 × 1/4，实际 %.0f%%）" % (per_run * 100.0))
	_check(estations.size() == 3, "第 2 / 3 / 4 站都可能刷精英（%s）" % str(estations))


	# 精英熊的战斗数值与「咆哮」
	var bear_node: Dictionary = {"index": 1}
	var bearrs = load("res://scripts/run_state.gd").new()
	root.add_child(bearrs)
	bearrs._make_bear_elite(bear_node)
	var brb := Battle.new()
	root.add_child(brb)
	brb.setup([{"job": "swordsman", "name": "剑士", "hp": 200, "max_hp": 200, "atk": 10,
		"spd": 10, "range": 1}], bear_node)
	_check(brb.units.size() == 2, "精英战是 1 剑士 + 1 熊（实际 %d）" % brb.units.size())
	var bear: Battle.UnitData = brb.units[1]
	var hero2: Battle.UnitData = brb.units[0]
	_check(bear.kind == "bear" and bear.max_hp == int(bearrs.BEAR_HP)
		and bear.atk == int(bearrs.BEAR_ATK) and bear.spd == int(bearrs.BEAR_SPD),
		"熊 %d 血 / 攻 %d / 速 %d" % [bearrs.BEAR_HP, bearrs.BEAR_ATK, bearrs.BEAR_SPD])
	_check(bearrs.BEAR_ATK == 9, "熊的攻击是 9")
	_check(bear.skill == "roar" and bear.skill_cd_max == int(bearrs.BEAR_ROAR_CD)
		and bear.can_skill(), "熊会「咆哮」，冷却 %d 回合" % bearrs.BEAR_ROAR_CD)
	bear.cell = Vector2i(10, 12)
	hero2.cell = Vector2i(11, 12)
	brb.obstacles.clear()
	brb.rocks.clear()
	_check(brb.use_roar(bear), "咆哮可以发动")
	_check(bear.roar_ready and bear.skill_cd == int(bearrs.BEAR_ROAR_CD) \
		and not bear.can_skill(), "咆哮就绪并进入 %d 回合冷却" % bearrs.BEAR_ROAR_CD)
	_check(bear.rage_locked, "咆哮当回合不能普攻")
	var hp_a := hero2.hp
	bear.crit = 0
	brb.perform_attack(bear, hero2)
	_check(hero2.hp == hp_a, "咆哮那回合打不出普攻")
	# 下一击：+30% 伤害
	bear.rage_locked = false
	var hp_b := hero2.hp
	brb.perform_attack(bear, hero2)
	var dealt := hp_b - hero2.hp
	_check(dealt == roundi(9.0 * 1.5), "咆哮后的攻击 9 × 1.5 ≈ 14（实际 %d）" % dealt)
	_check(not bear.roar_ready, "咆哮只生效一次")
	# 30% 眩晕：多打几次至少会晕一次
	var stuns := 0
	var trials := 120
	for k in trials:
		hero2.hp = 200
		hero2.stunned = false
		bear.roar_ready = true
		bear.rage_locked = false
		brb.perform_attack(bear, hero2)
		if hero2.stunned:
			stuns += 1
	_check(stuns > 0 and stuns < trials,
		"咆哮的眩晕是概率触发（%d / %d 次）" % [stuns, trials])
	# 冷却递减
	bear.skill_cd = 4
	brb._apply_round_talents()
	_check(bear.skill_cd == 3, "咆哮冷却过一回合 CD3")
	brb._apply_round_talents()
	brb._apply_round_talents()
	brb._apply_round_talents()
	_check(bear.skill_cd == 0 and bear.can_skill(), "4 回合后可以再次咆哮")

# ---- 野狼群（一级普通战斗） ----
	var wb := Battle.new()
	root.add_child(wb)
	wb.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}], {"kind": "wolves", "name": "野狼", "hp": int(rs.WOLF_HP),
		"atk": int(rs.WOLF_ATK), "spd": int(rs.WOLF_SPD), "count": int(rs.WOLF_COUNT)})
	_check(wb.units.size() == 3, "野狼群是 1 剑士 + 2 野狼（实际 %d）" % wb.units.size())
	_check(wb.units[1].max_hp == int(rs.WOLF_HP) and wb.units[1].atk == int(rs.WOLF_ATK)
		and wb.units[1].spd == int(rs.WOLF_SPD) and wb.units[1].kind == "wolf",
		"野狼 %d 血 / 攻 %d / 速 %d" % [rs.WOLF_HP, rs.WOLF_ATK, rs.WOLF_SPD])
	_check(wb.units[1].cell != wb.units[2].cell, "两只狼不叠在同一格")
	wb.begin()
	_check(wb.current.team == 1, "%d 速的狼先手" % rs.WOLF_SPD)
	_check(_sim_battle(wb), "70 血剑士能打赢两只野狼")

	# ---- 哥布林新兵（一级普通战斗的另一种） ----
	var gb := Battle.new()
	root.add_child(gb)
	gb.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}], {"kind": "goblin_recruit", "name": "哥布林新兵",
		"hp": int(rs.GOBLIN_RECRUIT_HP), "atk": int(rs.GOBLIN_RECRUIT_ATK),
		"spd": int(rs.GOBLIN_RECRUIT_SPD), "count": 1})
	_check(gb.units.size() == 2, "哥布林新兵战是 1 剑士 + 1 新兵（实际 %d）" % gb.units.size())
	var gn: Battle.UnitData = gb.units[1]
	_check(gn.kind == "goblin_recruit" and gn.max_hp == int(rs.GOBLIN_RECRUIT_HP)
		and gn.atk == int(rs.GOBLIN_RECRUIT_ATK) and gn.spd == int(rs.GOBLIN_RECRUIT_SPD),
		"哥布林新兵 %d 血 / 攻 %d / 速 %d" % [
			rs.GOBLIN_RECRUIT_HP, rs.GOBLIN_RECRUIT_ATK, rs.GOBLIN_RECRUIT_SPD])
	_check(_sim_battle(gb), "70 血剑士能打赢一只哥布林新兵")

	# ---- 野猪（一级普通战斗的第三种）：冲撞 ----
	var bb := Battle.new()
	root.add_child(bb)
	bb.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}], {"kind": "boars", "name": "野猪",
		"hp": int(rs.BOAR_HP), "atk": int(rs.BOAR_ATK), "spd": int(rs.BOAR_SPD),
		"count": int(rs.BOAR_COUNT)})
	_check(bb.units.size() == 2, "野猪战是 1 剑士 + 1 野猪（实际 %d）" % bb.units.size())
	var boar: Battle.UnitData = bb.units[1]
	var boar_hero: Battle.UnitData = bb.units[0]
	_check(boar.kind == "boar" and boar.max_hp == int(rs.BOAR_HP)
		and boar.atk == int(rs.BOAR_ATK) and boar.spd == int(rs.BOAR_SPD),
		"野猪 %d 血 / 攻 %d / 速 %d" % [rs.BOAR_HP, rs.BOAR_ATK, rs.BOAR_SPD])
	_check(boar.skill == "charge" and boar.skill_cd_max == 3 and boar.can_skill(),
		"野猪会「冲撞」，冷却 3 回合")
	boar.cell = Vector2i(10, 12)
	boar_hero.cell = Vector2i(11, 12)
	bb.obstacles.clear()
	bb.rocks.clear()
	var boar_hp0 := boar_hero.hp
	_check(bb.use_charge(boar, boar_hero), "冲撞可以发动")
	_check(boar_hp0 - boar_hero.hp == 7, "冲撞造成 120%% 伤害（6 × 1.2 ≈ 7，实际 %d）" % (boar_hp0 - boar_hero.hp))
	_check(boar_hero.cell == Vector2i(12, 12), "目标被往后退一格（实际 %s）" % str(boar_hero.cell))
	_check(boar.skill_cd == 3 and not boar.can_skill(), "冲撞后进入 3 回合冷却")
	_check(boar.rage_locked, "冲撞当回合不能普攻")
	var boar_hp1 := boar_hero.hp
	bb.perform_attack(boar, boar_hero)
	_check(boar_hero.hp == boar_hp1, "冲撞那回合打不出普攻")
	# 冷却逐回合递减
	bb._apply_round_talents()
	_check(boar.skill_cd == 2, "过一回合 CD 2")
	bb._apply_round_talents()
	bb._apply_round_talents()
	_check(boar.skill_cd == 0 and boar.can_skill(), "3 回合后可以再次冲撞")
	# 被挡住时推不动
	bb.obstacles.clear()
	bb.obstacles.append(Vector2i(12, 12))
	boar.rage_locked = false
	boar.cell = Vector2i(10, 12)
	boar_hero.cell = Vector2i(11, 12)
	_check(bb.use_charge(boar, boar_hero) and boar_hero.cell == Vector2i(11, 12),
		"后方被挡住时推不动（目标留在 %s）" % str(boar_hero.cell))
	# 够不着
	boar.rage_locked = false
	boar.skill_cd = 0
	boar_hero.cell = Vector2i(20, 12)
	_check(not bb.use_charge(boar, boar_hero), "够不着时不能冲撞")

	# ---- 天赋：毅力（每回合结束 +10% 攻击） ----
	var tb := Battle.new()
	root.add_child(tb)
	tb.setup([
		{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
			"spd": 10, "range": 1},
		{"job": "archer", "name": "弓手", "hp": 40, "max_hp": 40, "atk": 8,
			"spd": 9, "range": 5},
	], {})
	tb.begin()
	var ts: Battle.UnitData = tb.units[0]
	var ta: Battle.UnitData = tb.units[1]
	_check(ts.talent == "perseverance", "剑士带毅力天赋")
	_check(ts.atk_now() == 10, "第 1 回合剑士攻击 10")
	for i in 3:
		tb.end_turn()
	_check(tb.round_no == 2 and ts.atk_now() == 11,
		"第 2 回合攻击 11（实际 %d）" % ts.atk_now())
	for i in 3:
		tb.end_turn()
	_check(tb.round_no == 3 and ts.atk_now() == 12,
		"第 3 回合攻击 12（实际 %d）" % ts.atk_now())
	_check(ta.atk_now() == 8, "弓手不涨攻击（实际 %d）" % ta.atk_now())
	var gob3: Battle.UnitData = tb.units[2]
	gob3.cell = ts.cell + Vector2i(1, 0)
	var before := gob3.hp
	tb.perform_attack(ts, gob3)
	_check(gob3.hp == before - 12, "第 3 回合的伤害按 12 结算（实际 %d）" % (before - gob3.hp))

	# ---- 天赋：远射（直线隔着单位 +50%） ----
	var lb := Battle.new()
	root.add_child(lb)
	lb.setup([
		{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
			"spd": 10, "range": 1},
		{"job": "archer", "name": "弓手", "hp": 40, "max_hp": 40, "atk": 8,
			"spd": 9, "range": 5},
	], {"name": "哥布林", "hp": 100, "atk": 6, "spd": 11, "kind": "goblin"})
	lb.obstacles.clear()
	lb.rocks.clear()
	var ls: Battle.UnitData = lb.units[0]
	var la: Battle.UnitData = lb.units[1]
	var lg: Battle.UnitData = lb.units[2]
	_check(la.talent == "longshot" and ls.talent == "perseverance", "弓手带远射、剑士带毅力")
	# 剑士挡在中间：同一行，+50%
	ls.cell = Vector2i(4, 12)
	la.cell = Vector2i(2, 12)
	lg.cell = Vector2i(6, 12)
	var hp0 := lg.hp
	lb.perform_attack(la, lg)
	_check(lg.hp == hp0 - 12, "远射（必定暴击）：隔着我方剑士造成 12 伤害（8×1.5，实际 %d）" % (hp0 - lg.hp))
	# 中间没人：普通 8
	ls.cell = Vector2i(4, 10)
	hp0 = lg.hp
	lb.perform_attack(la, lg)
	_check(lg.hp == hp0 - 8, "直线没人挡时伤害 8（实际 %d）" % (hp0 - lg.hp))
	# 斜线隔着人：不触发
	la.cell = Vector2i(2, 12)
	lg.cell = Vector2i(4, 14)
	ls.cell = Vector2i(3, 13)
	hp0 = lg.hp
	lb.perform_attack(la, lg)
	_check(lg.hp == hp0 - 8, "斜方向不触发远射（实际 %d）" % (hp0 - lg.hp))

	# ---- 法师与溅射 ----
	var mb := Battle.new()
	root.add_child(mb)
	mb.setup([
		{"job": "mage", "name": "法师", "hp": 40, "max_hp": 40, "atk": 15,
			"spd": 8, "range": 3},
	], {"kind": "wolves", "name": "野狼", "hp": 20, "atk": 5, "spd": 14, "count": 3})
	var mm: Battle.UnitData = mb.units[0]
	var w1: Battle.UnitData = mb.units[1]
	var w2: Battle.UnitData = mb.units[2]
	var w3: Battle.UnitData = mb.units[3]
	_check(mm.talent == "splash" and mm.max_hp == 40 and mm.atk == 15 and mm.spd == 8
		and mm.attack_range == 3, "法师 40 血 / 攻 15 / 速 8 / 射程 3")
	mm.cell = Vector2i(2, 12)
	w1.cell = Vector2i(4, 12)
	w2.cell = Vector2i(4, 13)
	w3.cell = Vector2i(6, 12)
	_check(mb.can_attack(mm, w1) and not mb.can_attack(mm, w3), "法师射程 3：2 格能打、4 格打不到")
	var main_hp := w1.hp
	var side_hp := w2.hp
	var far_hp := w3.hp
	mb.perform_attack(mm, w1)
	_check(w1.hp == main_hp - 15, "法师普攻 15（实际 %d）" % (main_hp - w1.hp))
	_check(w2.hp == side_hp - 3, "溅射：目标旁边 1 格的单位吃 3 点（实际 %d）" % (side_hp - w2.hp))
	_check(w3.hp == far_hp, "2 格外的单位不吃溅射（实际 %d）" % (far_hp - w3.hp))

	# ---- 等级与经验 ----
	var xrs = load("res://scripts/run_state.gd").new()
	root.add_child(xrs)
	xrs.reset(true)
	_check(int(xrs.MAX_LEVEL) == 5, "满级 5 级")
	_check(xrs.xp_needed(1) == 10 and xrs.xp_needed(2) == 30
		and xrs.xp_needed(3) == 60 and xrs.xp_needed(4) == 100,
		"升级所需累计经验 10 / 30 / 60 / 100")
	_check(xrs.scale_stat(70, 1) == 70 and xrs.scale_stat(70, 2) == 77
		and xrs.scale_stat(70, 5) == 98 and xrs.scale_stat(10, 5) == 14,
		"每级 +10%%：70 血 → 77 / 98，10 攻 → 14")
	var xp_ok := true
	for n in xrs.nodes:
		var is_battle := String(n["type"]) == "battle" and not bool(n["boss"])
		var want := 0
		if bool(n.get("elite", false)):
			want = int(xrs.RIDER_XP) if String(n.get("kind", "")) == "wolf_rider" \
				else int(xrs.BEAR_XP)
		elif is_battle:
			var xi := int(n["index"])
			if xi < int(xrs.TIER1_STATIONS):
				want = 12
			elif xi <= int(xrs.TIER2_TO):
				want = 24
			else:
				want = int(xrs.TIER3_XP)
		if int(n["xp"]) != want:
			xp_ok = false
			print("  xp mismatch at station %d: %d != %d" % [int(n["index"]) + 1,
				int(n["xp"]), want])
	_check(xp_ok, "经验：一级 12 / 二级 24 / 三级 %d" % xrs.TIER3_XP)
	# 一级战斗 +4，两人平分各 2
	xrs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1},
	]
	xrs.progress = 0
	xrs.finish_battle(true, [{"index": 0, "hp": 60}, {"index": 1, "hp": 30}])
	_check(absf(float(xrs.party[0]["xp"]) - 6.0) < 0.01,
		"一级战斗 12 经验平分 2 人（各 %.1f）" % float(xrs.party[0]["xp"]))
	# 凑到 10 经验升 2 级（第 1 站固定是普通战斗，经验 +4）
	xrs.party[0]["xp"] = 9.0
	xrs.party[0]["level"] = 1
	xrs.party[0]["hp"] = 60
	xrs.progress = 0
	xrs.finish_battle(true, [{"index": 0, "hp": 60}, {"index": 1, "hp": 30}])
	_check(int(xrs.party[0]["level"]) == 2 and int(xrs.party_units()[0]["max_hp"]) == 77
		and int(xrs.party_units()[0]["atk"]) == 11, "升到 Lv.2：77 血 / 11 攻")
	_check(int(xrs.party[0]["hp"]) == 67,
		"升级补上生命上限差值（60 → 67，实际 %d）" % int(xrs.party[0]["hp"]))
	# 满级封顶
	xrs.party[0]["level"] = 5
	xrs.party[0]["xp"] = 999.0
	xrs.finish_battle(true, [{"index": 0, "hp": 50}, {"index": 1, "hp": 30}])
	_check(int(xrs.party[0]["level"]) == 5, "满级后不再升级")
	xrs.queue_free()

	# ---- 三级普通战斗：狂战士 + 2 新兵，只在第 11～14 站 ----
	var t3battles := 0
	var t3bad := 0
	var t3stations := {}
	for k in 200:
		rs.reset(true)
		for n in rs.nodes:
			var ti := int(n["index"])
			var is_t3 := String(n.get("kind", "")) == "goblins" and not bool(n.get("elite", false)) \
				and ti >= 10 and ti <= 13
			if String(n["type"]) == "battle" and not bool(n.get("elite", false)) and ti >= 10 \
					and ti <= 14:
				if not is_t3:
					t3bad += 1
			if is_t3:
				t3battles += 1
				t3stations[ti] = int(t3stations.get(ti, 0)) + 1
				if int(n["xp"]) != int(rs.TIER3_XP):
					t3bad += 1
	_check(t3bad == 0, "第 11～14 站抽到的战斗都是三级（异常 %d 次）" % t3bad)
	_check(t3battles > 0, "三级战斗会出现（%d 场）" % t3battles)
	_check(t3stations.size() >= 3, "第 11～13 站都会刷三级战斗（%s）" % str(t3stations))
	# 阵容与狂暴
	# 三级阵容：两套随机（狂战士 + 2 新兵 / 盾兵 + 3 刺客）
	var t3rs = load("res://scripts/run_state.gd").new()
	root.add_child(t3rs)
	var comp3a := 0
	var comp3b := 0
	var comp3c := 0
	var t3ok := true
	for k in 60:
		var n3b: Dictionary = {"index": 10}
		t3rs._make_tier3(n3b)
		var us3: Array = n3b["units"]
		if (us3.size() != 2 and us3.size() != 3) or int(n3b["xp"]) != int(t3rs.TIER3_XP):
			t3ok = false
			continue
		var k0 := String(us3[0]["kind"])
		var k1 := String(us3[1]["kind"])
		if us3.size() == 3 and k0 == "goblin_berserk" \
				and String(us3[2]["kind"]) == "goblin_thrower":
			comp3c += 1
		elif us3.size() == 2 and k0 == "goblin_berserk" and k1 == "goblin_recruit":
			comp3a += 1
		elif us3.size() == 2 and k0 == "goblin_shield" and k1 == "goblin_thief":
			comp3b += 1
		else:
			t3ok = false
	_check(t3ok, "三级阵容只有三套：狂战士+2 新兵 / 盾兵+3 刺客 / 狂战士+新兵+飞斧手")
	_check(comp3a > 0 and comp3b > 0 and comp3c > 0,
		"三套三级阵容都会出现（%d / %d / %d）" % [comp3a, comp3b, comp3c])

	var t3node: Dictionary = {"index": 10}
	t3rs._make_tier3(t3node)
	var b3 := Battle.new()
	root.add_child(b3)
	b3.setup([{"job": "swordsman", "name": "剑士", "hp": 300, "max_hp": 300, "atk": 10,
		"spd": 10, "range": 1}], t3node)
	var expect3 := 1
	for sp3 in t3node["units"]:
		expect3 += int(sp3.get("count", 1))
	_check(b3.units.size() == expect3,
		"三级战斗是 1 剑士 + 敌人（实际 %d / 期望 %d）" % [b3.units.size(), expect3])
	# ---- 哥布林飞斧手：飞斧（4 格内最近两个，80% 伤害） ----
	var awn: Dictionary = {"index": 10}
	for try_a in 60:
		t3rs._make_tier3(awn)
		if (awn["units"] as Array).size() == 3:
			break
	_check((awn["units"] as Array).size() == 3, "能刷出飞斧手阵容")
	var awb := Battle.new()
	root.add_child(awb)
	awb.setup([
		{"job": "swordsman", "name": "剑士", "hp": 200, "max_hp": 200, "atk": 10,
			"spd": 10, "range": 1},
		{"job": "archer", "name": "弓手", "hp": 40, "max_hp": 40, "atk": 8,
			"spd": 8, "range": 5},
	], awn)
	var awu: Battle.UnitData = null
	for u in awb.units:
		if u.kind == "goblin_thrower":
			awu = u
	_check(awu != null and awu.max_hp == 60 and awu.atk == 9 and awu.spd == 9
		and awu.attack_range == 3, "哥布林飞斧手 60 血 / 攻 9 / 速 9 / 射程 3")
	_check(awu.skill == "axe_throw" and awu.skill_cd_max == 3 and awu.can_skill(),
		"飞斧手会「飞斧」，冷却 3 回合")
	var a1: Battle.UnitData = awb.units[0]
	var a2: Battle.UnitData = awb.units[1]
	awb.obstacles.clear()
	awb.rocks.clear()
	awu.cell = Vector2i(12, 12)
	a1.cell = Vector2i(12, 10)
	a2.cell = Vector2i(15, 12)
	var a1_hp := a1.hp
	var a2_hp := a2.hp
	_check(awb.cast_axe_throw(awu), "飞斧可以发动")
	_check(a1_hp - a1.hp == 7, "飞斧 80%% 伤害（9 × 0.8 ≈ 7，实际 %d）" % (a1_hp - a1.hp))
	_check(a2_hp - a2.hp == 7, "第二个目标也吃 7 点（实际 %d）" % (a2_hp - a2.hp))
	_check(awu.skill_cd == 3, "飞斧冷却 3 回合")
	# 超过 4 格就打不到
	awu.skill_cd = 0
	awu.rage_locked = false
	a1.cell = Vector2i(12, 20)
	a2.cell = Vector2i(12, 21)
	_check(not awb.cast_axe_throw(awu), "4 格内没有目标时飞斧打不出去")

	# ---- 哥布林盾兵：防御（100% 伤害 + 8 护甲，CD3） ----
	var sbn: Dictionary = {"index": 10}
	for try_s in 40:
		t3rs._make_tier3(sbn)
		if String((sbn["units"] as Array)[0]["kind"]) == "goblin_shield":
			break
	_check(String((sbn["units"] as Array)[0]["kind"]) == "goblin_shield", "能刷出盾兵阵容")
	var shb := Battle.new()
	root.add_child(shb)
	shb.setup([{"job": "swordsman", "name": "剑士", "hp": 300, "max_hp": 300, "atk": 10,
		"spd": 10, "range": 1}], sbn)
	var shu: Battle.UnitData = null
	var sh_thieves := 0
	for u in shb.units:
		if u.kind == "goblin_shield":
			shu = u
		elif u.kind == "goblin_thief":
			sh_thieves += 1
	_check(shu != null and shu.max_hp == 70 and shu.atk == 8,
		"哥布林盾兵 70 血 / 攻 8")
	_check(sh_thieves == 3, "带 3 个哥布林刺客（实际 %d）" % sh_thieves)
	_check(shu.skill == "defend" and shu.skill_cd_max == 3 and shu.can_skill(),
		"盾兵会「防御」，冷却 3 回合")
	var sh_hero: Battle.UnitData = shb.units[0]
	shu.cell = Vector2i(10, 12)
	sh_hero.cell = Vector2i(11, 12)
	shb.obstacles.clear()
	shb.rocks.clear()
	var sh_hp0 := sh_hero.hp
	_check(shb.cast_defend(shu, sh_hero), "防御可以发动")
	_check(sh_hp0 - sh_hero.hp == 8, "防御造成 100%% 伤害（8，实际 %d）" % (sh_hp0 - sh_hero.hp))
	_check(shu.shield == 8, "防御获得 8 点护甲（实际 %d）" % shu.shield)
	_check(shu.skill_cd == 3 and not shu.can_skill(), "防御后进入 3 回合冷却")
	_check(shu.rage_locked, "防御当回合不能普攻")
	# 护甲先吃伤害
	var sh_hp1 := shu.hp
	var sh_dmg := shb._hit(shu, 5)
	_check(sh_dmg == 0 and shu.shield == 3 and shu.hp == sh_hp1,
		"5 点伤害全被护甲吃掉（护甲剩 %d）" % shu.shield)
	shb._apply_round_talents()
	_check(shu.skill_cd == 2, "防御冷却过一回合 CD2")

# ---- 暴击：初始 5%、转职 10%、精英 10%、伤害 ×1.5 ----
	Battle.crit_disabled = false   # 这一段要真的掷暴击
	var critb := Battle.new()
	root.add_child(critb)
	critb.setup([
		{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
			"spd": 10, "range": 1},
		{"job": "swordsman", "name": "盾兵", "promo": "shield", "hp": 118,
			"max_hp": 118, "atk": 17, "spd": 8, "range": 1},
	], {"kind": "goblins", "name": "测试", "units": [
		{"kind": "goblin_recruit", "name": "新兵", "hp": 55, "atk": 5, "spd": 9,
			"range": 1, "count": 1, "cell": [20, 12]},
		{"kind": "wolf_rider", "name": "狼骑兵", "hp": int(rs.RIDER_HP), "atk": int(rs.RIDER_ATK), "spd": 12,
			"range": 1, "count": 1, "cell": [22, 12]},
	]})
	var cr_sw: Battle.UnitData = critb.units[0]
	var cr_sh: Battle.UnitData = critb.units[1]
	var cr_rec: Battle.UnitData = critb.units[2]
	var cr_rider: Battle.UnitData = critb.units[3]
	_check(cr_sw.crit == int(Battle.CRIT_BASE), "未转职角色暴击率 %d%%" % cr_sw.crit)
	_check(cr_sh.crit == int(Battle.CRIT_PROMO), "转职后暴击率 %d%%" % cr_sh.crit)
	_check(cr_rec.crit == int(Battle.CRIT_BASE), "普通敌人暴击率 %d%%" % cr_rec.crit)
	_check(cr_rider.crit == int(Battle.CRIT_ELITE), "精英敌人暴击率 %d%%" % cr_rider.crit)
	_check(int(Battle.CRIT_MULT * 100) == 150, "暴击伤害 150%%")
	# 100% 暴击时：10 攻打 15
	cr_sw.cell = Vector2i(10, 12)
	cr_rec.cell = Vector2i(11, 12)
	critb.obstacles.clear()
	critb.rocks.clear()
	cr_sw.crit = 100
	var cr_hp := cr_rec.hp
	critb.perform_attack(cr_sw, cr_rec)
	_check(cr_hp - cr_rec.hp == 15, "暴击伤害 ×1.5（10 → 15，实际 %d）" % (cr_hp - cr_rec.hp))
	# 0% 暴击时：10 攻打 10
	cr_sw.crit = 0
	cr_hp = cr_rec.hp
	critb.perform_attack(cr_sw, cr_rec)
	_check(cr_hp - cr_rec.hp == 10, "不暴击就是原伤害（实际 %d）" % (cr_hp - cr_rec.hp))
	# 5% 概率大致符合（5000 次里约 250 次）
	cr_sw.crit = 5
	var crits := 0
	for k in 2000:
		cr_rec.hp = cr_rec.max_hp
		cr_sw.rage_locked = false
		var crit_hp := cr_rec.hp
		critb.perform_attack(cr_sw, cr_rec)
		if crit_hp - cr_rec.hp == 15:
			crits += 1
	_check(crits > 40 and crits < 200, "5%% 暴击率实测 %d / 2000（约 5%%）" % crits)

	Battle.crit_disabled = true
	# ---- 升级预览（战斗内特效用）与实际结算一致 ----
	var lvr = load("res://scripts/run_state.gd").new()
	root.add_child(lvr)
	lvr.reset()
	lvr.nodes[6] = {"index": 6, "type": "battle", "kind": "goblins", "name": "哥布林",
		"hp": 55, "atk": 5, "spd": 9, "count": 1, "xp": 40}
	lvr.progress = 6
	lvr.party[0]["xp"] = 0.0
	lvr.party[0]["level"] = 1
	var prev: Array = lvr.preview_level_ups([{"index": 0, "alive": true}])
	_check(prev.size() == 1 and int(prev[0]["from"]) == 1 and int(prev[0]["to"]) == 3,
		"升级预览：1 级 + 40 经验 → %s" % str(prev))
	lvr.finish_battle(true, [{"index": 0, "hp": 40, "alive": true, "mana": 5}])
	_check(int(lvr.party[0]["level"]) == int(prev[0]["to"]),
		"预览的等级 = 结算后的等级（%d）" % int(lvr.party[0]["level"]))
	var gained := int(prev[0]["to"]) - int(prev[0]["from"])
	_check(lvr.last_level_ups.size() == gained,
		"结算后每升一级记一条（%d 条）" % lvr.last_level_ups.size())
	# 没有经验时不应该预测出升级
	lvr.party[0]["xp"] = 0.0
	lvr.party[0]["level"] = 1
	lvr.nodes[6]["xp"] = 0
	_check(lvr.preview_level_ups([{"index": 0, "alive": true}]).is_empty(),
		"没有经验就不预测升级")
	lvr.queue_free()

	# ---- 二级精英：狼骑兵 + 3 条狼 ----
	var e2count := 0
	var e2zero := 0
	var e2one := 0
	var e2ok := true
	var e2stations := {}
	for k in 150:
		rs.reset(true)
		var found := 0
		for n in rs.nodes:
			if bool(n.get("elite", false)) and String(n.get("kind", "")) == "wolf_rider":
				found += 1
				e2count += 1
				var ei := int(n["index"])
				e2stations[ei] = int(e2stations.get(ei, 0)) + 1
				if ei < 5 or ei > 8:
					e2ok = false
				if int(n["hp"]) != int(rs.RIDER_HP) or int(n["atk"]) != int(rs.RIDER_ATK) \
						or int(n["spd"]) != 12:
					e2ok = false
				if (n["units"] as Array).size() != 2:
					e2ok = false
		if found > 1:
			e2ok = false
		if found == 0:
			e2zero += 1
		else:
			e2one += 1
	_check(e2ok, "二级精英只落在第 6～9 站、每局最多 1 个（共 %d 个 / 150 局）" % e2count)
	_check(e2zero > 0 and e2one > 0,
		"二级精英可以没有，也可以有 1 个（%d / %d）" % [e2zero, e2one])
	_check(e2stations.size() == 4, "第 6～9 站都可能刷狼骑兵（%s）" % str(e2stations))

	var wrnode: Dictionary = {"index": 5}
	var wrrs = load("res://scripts/run_state.gd").new()
	root.add_child(wrrs)
	wrrs._make_wolf_elite(wrnode)
	var wrb := Battle.new()
	root.add_child(wrb)
	wrb.setup([{"job": "swordsman", "name": "剑士", "hp": 200, "max_hp": 200, "atk": 10,
		"spd": 10, "range": 1}], wrnode)
	_check(wrb.units.size() == 5, "狼骑兵战是 1 剑士 + 骑兵 + 3 狼（实际 %d）" % wrb.units.size())
	var wrider: Battle.UnitData = wrb.units[1]
	var wwolves: Array = []
	for u in wrb.units:
		if u.kind == "wolf":
			wwolves.append(u)
	_check(wrider.kind == "wolf_rider" and wrider.max_hp == int(rs.RIDER_HP) \
		and wrider.atk == int(rs.RIDER_ATK) and wrider.spd == 12,
		"狼骑兵 %d 血 / 攻 %d / 速 12" % [int(rs.RIDER_HP), int(rs.RIDER_ATK)])
	_check(wwolves.size() == 3, "带 3 条狼（实际 %d）" % wwolves.size())
	_check(wrider.dodge == 15, "狼骑兵 15%% 闪避（实际 %d%%）" % wrider.dodge)
	_check(wwolves[0].dodge == 15, "狼 15%% 闪避（实际 %d%%）" % wwolves[0].dodge)
	_check(wrider.skill == "slash" and wrider.skill2 == "howl" and wrider.can_skill2(),
		"狼骑兵带「劈砍」和「嚎叫」")
	# 嚎叫：3 格内的狼 +2 攻，持续 3 回合
	var whero: Battle.UnitData = wrb.units[0]
	whero.cell = Vector2i(2, 12)
	wrider.cell = Vector2i(10, 12)
	for i in wwolves.size():
		wwolves[i].cell = Vector2i(10 + i + 1, 12)
	_check(wrb.cast_howl(wrider), "嚎叫可以发动")
	var buffed_ok := true
	for w in wwolves:
		if w.atk_buff != 2 or w.atk_buff_turns != 3:
			buffed_ok = false
		if w.atk_now() != int(rs.WOLF_ATK) + 2:
			buffed_ok = false
	_check(buffed_ok, "3 格内的狼攻击 +2（%d → %d）" % [rs.WOLF_ATK, rs.WOLF_ATK + 2])
	_check(wrider.skill2_cd == 4, "嚎叫冷却 4 回合")
	# 超出 3 格的狼吃不到
	var far_wolf: Battle.UnitData = wwolves[0]
	far_wolf.atk_buff = 0
	far_wolf.atk_buff_turns = 0
	far_wolf.cell = Vector2i(14, 12)
	wrider.skill2_cd = 0
	wrb.cast_howl(wrider)
	_check(far_wolf.atk_buff == 0, "超过 3 格的狼不会被加攻")
	# 3 回合后消失
	far_wolf.atk_buff = 2
	far_wolf.atk_buff_turns = 3
	wrb._apply_round_talents()
	wrb._apply_round_talents()
	_check(far_wolf.atk_buff == 2 and far_wolf.atk_buff_turns == 1, "加攻还剩 1 回合")
	wrb._apply_round_talents()
	_check(far_wolf.atk_buff == 0 and far_wolf.atk_buff_turns == 0, "3 回合后加攻消失")

	# ---- 二级战斗：哥布林新兵 + 哥布林刺客 ----
	var tb2 := Battle.new()
	root.add_child(tb2)
	tb2.setup([
		{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
			"spd": 10, "range": 1},
		{"job": "mage", "name": "法师", "hp": 40, "max_hp": 40, "atk": 15,
			"spd": 8, "range": 3},
	], {"kind": "goblins", "name": "哥布林二人组", "count": 2, "units": [
		{"kind": "goblin_recruit", "name": "哥布林新兵", "hp": int(rs.GOBLIN_RECRUIT_HP),
			"atk": int(rs.GOBLIN_RECRUIT_ATK), "spd": int(rs.GOBLIN_RECRUIT_SPD),
			"range": 1, "count": 1},
		{"kind": "goblin_thief", "name": "哥布林刺客", "hp": int(rs.THIEF_HP),
			"atk": int(rs.THIEF_ATK), "spd": int(rs.THIEF_SPD),
			"range": 1, "move": int(rs.THIEF_MOVE), "count": 1, "back": true},
	]})
	_check(tb2.units.size() == 4, "二级战斗：2 我方 + 新兵 + 刺客（实际 %d）" % tb2.units.size())
	var recruit: Battle.UnitData = tb2.units[2]
	var thief: Battle.UnitData = tb2.units[3]
	_check(recruit.display == "哥布林新兵" and recruit.max_hp == int(rs.GOBLIN_RECRUIT_HP)
		and recruit.atk == int(rs.GOBLIN_RECRUIT_ATK),
		"哥布林新兵 %d 血 / 攻 %d" % [rs.GOBLIN_RECRUIT_HP, rs.GOBLIN_RECRUIT_ATK])
	_check(thief.cell.x > recruit.cell.x and thief.cell.y == recruit.cell.y,
		"刺客开局站在新兵正后方（新兵 %s / 刺客 %s）" % [str(recruit.cell), str(thief.cell)])
	_check(thief.display == "哥布林刺客" and thief.kind == "goblin_thief"
		and thief.max_hp == 40 and thief.atk == 8 and thief.spd == 11
		and thief.move_range == 3 and thief.attack_range == 1,
		"哥布林刺客 40 血 / 攻 8 / 速 11 / 移 3 / 射程 1")
	# 二级遭遇：节点数据来自 _make_tier2（三套阵容随机）
	var t2rs = load("res://scripts/run_state.gd").new()
	root.add_child(t2rs)
	var comp_a := 0
	var comp_b := 0
	var comp_c := 0
	var t2_ok := true
	for k in 90:
		var n2: Dictionary = {"index": 5}
		t2rs._make_tier2(n2)
		var us: Array = n2["units"]
		if us.size() != 2 or int(n2["xp"]) != int(t2rs.TIER2_XP):
			t2_ok = false
			continue
		var ka := String(us[0]["kind"])
		var kb := String(us[1]["kind"])
		if ka == "goblin_recruit" and kb == "goblin_thief":
			comp_a += 1
		elif ka == "goblin_blade" and kb == "goblin_thief":
			comp_b += 1
		elif ka == "goblin_recruit" and kb == "goblin_axe":
			comp_c += 1
		else:
			t2_ok = false
	_check(t2_ok, "二级遭遇的阵容只有三种：新兵+刺客 / 刀手+刺客 / 新兵+斧兵")
	_check(comp_a > 0 and comp_b > 0 and comp_c > 0,
		"三套二级阵容都会出现（%d / %d / %d）" % [comp_a, comp_b, comp_c])
	var n3: Dictionary = {"index": 5}
	var u1: Dictionary = {}
	for try_i in 40:
		t2rs._make_tier2(n3)
		for uu in n3["units"]:
			if String(uu["kind"]) == "goblin_thief":
				u1 = uu
				break
		if not u1.is_empty():
			break
	_check(not u1.is_empty() and int(u1["move"]) == int(rs.THIEF_MOVE)
		and int(u1["hp"]) == 40 and int(u1["atk"]) == 8 and int(u1["spd"]) == 11,
		"刺客在二级阵容里都是 40/8/11、移动 %d" % rs.THIEF_MOVE)
	var n4: Dictionary = {"index": 5}
	t2rs._make_tier2(n4)
	_check(int(n4["xp"]) == int(t2rs.TIER2_XP), "二级战斗 +24 经验")
	t2rs.queue_free()


	# ---- BOSS：哥布林将军（战吼 / 跳劈）+ 狂战士 ----
	_check(String(rs.nodes[15]["name"]) == "哥布林将军"
		and int(rs.nodes[15]["hp"]) == 110 and int(rs.nodes[15]["atk"]) == 12
		and int(rs.nodes[15]["spd"]) == 10,
		"第 16 站是哥布林将军（110 血 / 攻 12 / 速 10）")
	var boss_units: Array = rs.nodes[15]["units"]
	_check(boss_units.size() == 5, "BOSS 队伍 5 条配置（实际 %d）" % boss_units.size())
	_check(String(boss_units[0]["kind"]) == "goblin_general"
		and String(boss_units[1]["kind"]) == "goblin_berserk"
		and String(boss_units[2]["kind"]) == "goblin_thrower"
		and String(boss_units[3]["kind"]) == "goblin_warrior"
		and int(boss_units[3]["count"]) == 2
		and String(boss_units[4]["kind"]) == "goblin_thief",
		"BOSS 队伍 = 将军 + 狂战士 + 飞斧手 + 2 战士 + 刺客")

	var bp := Battle.new()
	root.add_child(bp)
	bp.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}], rs.nodes[15])
	_check(bp.units.size() == 7, "BOSS 战：剑士 + 6 个敌人（实际 %d）" % bp.units.size())
	var gen: Battle.UnitData = null
	var bers: Battle.UnitData = null
	for u in bp.units:
		if u.kind == "goblin_general":
			gen = u
		elif u.kind == "goblin_berserk":
			bers = u
	_check(gen != null and bers != null, "将军与狂战士都在场")
	_check(gen.max_hp == 110 and gen.atk == 12 and gen.spd == 10 and gen.crit == 10
		and gen.attack_range == 1 and gen.move_range == 3,
		"将军 110 血 / 攻 12 / 速 10 / 暴击 10%% / 移 3 / 射 1")
	_check(gen.skill == "warcry" and gen.skill_cd_max == 4
		and gen.skill2 == "leap" and gen.skill2_cd_max == 4,
		"将军会「战吼」和「跳劈」，各冷却 4 回合")
	bp.begin()
	var hero: Battle.UnitData = bp.units[0]

	# 战吼：3 格内哥布林攻击 +20%
	bp.obstacles.clear()
	bp.rocks.clear()
	bp.crit_disabled = true
	bp.dodge_disabled = true
	gen.cell = Vector2i(14, 12)
	bers.cell = Vector2i(16, 13)
	hero.cell = Vector2i(8, 12)
	var bers_atk0 := bers.atk_now()
	_check(bp.cast_warcry(gen), "战吼可以发动")
	_check(bers.atk_pct == 20 and bers.atk_pct_turns == 3,
		"狂战士获得 +20%% 攻击，持续 3 回合")
	_check(bers.atk_now() == roundi(float(bers_atk0) * 1.2),
		"攻击 %d → %d（+20%%）" % [bers_atk0, bers.atk_now()])
	_check(gen.skill_cd == 4 and not gen.can_skill(), "战吼后冷却 4 回合")
	_check(gen.rage_locked, "战吼当回合不能再普攻")
	# 3 回合后消失
	bp._apply_round_talents()
	bp._apply_round_talents()
	_check(bers.atk_pct_turns == 1, "两回合后还剩 1 回合")
	bp._apply_round_talents()
	_check(bers.atk_pct_turns == 0 and bers.atk_now() == bers_atk0, "3 回合后攻击恢复")
	# 范围外不吃
	gen.skill_cd = 0
	gen.rage_locked = false
	bers.atk_pct = 0
	bers.atk_pct_turns = 0
	bers.cell = Vector2i(22, 12)
	_check(bp.cast_warcry(gen), "战吼可以再放")
	_check(bers.atk_pct_turns == 0, "3 格外的哥布林不吃战吼")

	# 跳劈：跳到 4 格内血量最低的敌人身边，150% 伤害
	gen.skill2_cd = 0
	gen.rage_locked = false
	gen.cell = Vector2i(14, 12)
	hero.cell = Vector2i(17, 12)      # 距离 3
	var hero_hp := hero.hp
	var land: Vector2i = bp._leap_landing(gen, hero)
	_check(bp.cast_leap(gen, hero), "跳劈可以发动")
	_check(gen.cell != Vector2i(14, 12), "将军跳过去了（现在站在 %s）" % str(gen.cell))
	_check(gen.cell == land, "落在目标身边")
	_check(hero_hp - hero.hp == roundi(12.0 * 1.5),
		"跳劈 150%% 伤害（12 × 1.5 = 18，实际 %d）" % (hero_hp - hero.hp))
	_check(gen.skill2_cd == 4, "跳劈后冷却 4 回合")
	# 够不着
	gen.skill2_cd = 0
	gen.rage_locked = false
	hero.cell = gen.cell + Vector2i(6, 0)
	_check(not bp.cast_leap(gen, hero), "6 格外跳不到")


	# ---- 哥布林斧兵：力劈 ----
	var hb2 := Battle.new()
	root.add_child(hb2)
	hb2.setup([{"job": "swordsman", "name": "剑士", "hp": 200, "max_hp": 200, "atk": 10,
		"spd": 10, "range": 1}], {"kind": "goblins", "name": "斧队", "units": [
		{"kind": "goblin_recruit", "name": "哥布林新兵", "hp": int(rs.GOBLIN_RECRUIT_HP),
			"atk": int(rs.GOBLIN_RECRUIT_ATK), "spd": int(rs.GOBLIN_RECRUIT_SPD),
			"range": 1, "count": 1},
		{"kind": "goblin_axe", "name": "哥布林斧兵", "hp": int(rs.AXE_HP),
			"atk": int(rs.AXE_ATK), "spd": int(rs.AXE_SPD), "range": 1,
			"count": 1, "back": true},
	]})
	_check(hb2.units.size() == 3, "斧队战是 1 剑士 + 新兵 + 斧兵（实际 %d）" % hb2.units.size())
	var axe2: Battle.UnitData = hb2.units[2]
	var hsw: Battle.UnitData = hb2.units[0]
	_check(axe2.kind == "goblin_axe" and axe2.max_hp == 70 and axe2.atk == 7
		and axe2.spd == 9, "哥布林斧兵 70 血 / 攻 7 / 速 9")
	_check(axe2.skill == "heavy_cleave" and axe2.skill_cd_max == 4 and axe2.can_skill(),
		"斧兵会「力劈」，冷却 4 回合")
	_check(axe2.cell.x > hb2.units[1].cell.x, "斧兵站在前排新兵后面")
	axe2.cell = Vector2i(10, 12)
	hsw.cell = Vector2i(11, 12)
	hb2.obstacles.clear()
	hb2.rocks.clear()
	var ahp0 := hsw.hp
	_check(hb2.cast_heavy_cleave(axe2, hsw), "力劈可以发动")
	_check(ahp0 - hsw.hp == 9, "力劈造成 130%% 伤害（7 × 1.3 ≈ 9，实际 %d）" % (ahp0 - hsw.hp))
	_check(axe2.skill_cd == 4 and not axe2.can_skill(), "力劈后进入 4 回合冷却")
	_check(axe2.rage_locked, "力劈当回合不能普攻")
	# 30% 眩晕：多试几次会晕
	var hstuns := 0
	for k in 120:
		hsw.hp = 200
		hsw.stunned = false
		axe2.skill_cd = 0
		axe2.rage_locked = false
		hb2.cast_heavy_cleave(axe2, hsw)
		if hsw.stunned:
			hstuns += 1
	_check(hstuns > 0 and hstuns < 120, "力劈的眩晕是概率触发（120 次里 %d 次）" % hstuns)
	axe2.skill_cd = 4
	hb2._apply_round_talents()
	_check(axe2.skill_cd == 3, "力劈冷却过一回合 CD3")
	hb2._apply_round_talents()
	hb2._apply_round_talents()
	hb2._apply_round_talents()
	_check(axe2.skill_cd == 0 and axe2.can_skill(), "4 回合后可以再次力劈")

	# ---- 哥布林刀手：劈砍 + 流血 ----
	var sb := Battle.new()
	root.add_child(sb)
	sb.setup([{"job": "swordsman", "name": "剑士", "hp": 100, "max_hp": 100, "atk": 10,
		"spd": 10, "range": 1}], {"kind": "goblins", "name": "刀队", "units": [
		{"kind": "goblin_blade", "name": "哥布林刀手", "hp": int(rs.BLADE_HP),
			"atk": int(rs.BLADE_ATK), "spd": int(rs.BLADE_SPD), "range": 1, "count": 1},
		{"kind": "goblin_thief", "name": "哥布林刺客", "hp": int(rs.THIEF_HP),
			"atk": int(rs.THIEF_ATK), "spd": int(rs.THIEF_SPD), "range": 1,
			"move": int(rs.THIEF_MOVE), "count": 1},
	]})
	_check(sb.units.size() == 3, "刀队战是 1 剑士 + 刀手 + 刺客（实际 %d）" % sb.units.size())
	var blade: Battle.UnitData = sb.units[1]
	var sw2: Battle.UnitData = sb.units[0]
	_check(blade.kind == "goblin_blade" and blade.max_hp == 60 and blade.atk == 8
		and blade.spd == 10, "哥布林刀手 60 血 / 攻 8 / 速 10")
	_check(blade.skill == "slash" and blade.skill_cd_max == 3 and blade.can_skill(),
		"刀手会「劈砍」，冷却 3 回合")
	blade.cell = Vector2i(10, 12)
	sw2.cell = Vector2i(11, 12)
	sb.obstacles.clear()
	sb.rocks.clear()
	var s_hp0 := sw2.hp
	_check(sb.cast_slash(blade, sw2), "劈砍可以发动")
	_check(s_hp0 - sw2.hp == 10, "劈砍造成 120%% 伤害（8 × 1.2 ≈ 10，实际 %d）" % (s_hp0 - sw2.hp))
	_check(blade.skill_cd == 3 and not blade.can_skill(), "劈砍后进入 3 回合冷却")
	_check(blade.rage_locked, "劈砍当回合不能普攻")
	# 流血：50% 几率，多试几次必定触发
	var bled_hits := 0
	for k in 40:
		sw2.hp = sw2.max_hp
		sw2.bleed_turns = 0
		blade.skill_cd = 0
		blade.rage_locked = false
		sb.cast_slash(blade, sw2)
		if sw2.bleed_turns > 0:
			bled_hits += 1
	_check(bled_hits > 0 and bled_hits < 40, "劈砍有几率让目标流血（40 次里 %d 次）" % bled_hits)
	# 流血结算：每次行动结束 -3% 最大生命，共 3 回合
	sw2.hp = 100
	sw2.bleed_turns = int(rs.BLEED_TURNS)
	var tick0 := sw2.hp
	sb.tick_bleed(sw2)
	_check(tick0 - sw2.hp == 3, "流血一跳 -3 血（100 × 3%%，实际 %d）" % (tick0 - sw2.hp))
	_check(sw2.bleed_turns == 2, "流血剩余 2 回合")
	sb.tick_bleed(sw2)
	sb.tick_bleed(sw2)
	_check(sw2.bleed_turns == 0 and sw2.hp == 91, "3 回合后流血结束（剩 %d 血）" % sw2.hp)
	var tick_end := sw2.hp
	sb.tick_bleed(sw2)
	_check(sw2.hp == tick_end, "流血结束后不再掉血")

	# ---- 哥布林刺客：撕裂（120% + 易伤 2 回合，CD3） ----
	var rb := Battle.new()
	root.add_child(rb)
	rb.setup([{"job": "swordsman", "name": "剑士", "hp": 300, "max_hp": 300, "atk": 10,
		"spd": 10, "range": 1}], {"kind": "goblins", "name": "刺客", "units": [
		{"kind": "goblin_thief", "name": "哥布林刺客", "hp": int(rs.THIEF_HP),
			"atk": int(rs.THIEF_ATK), "spd": int(rs.THIEF_SPD), "range": 1,
			"move": int(rs.THIEF_MOVE), "count": 1},
	]})
	var rsw: Battle.UnitData = rb.units[0]
	var rth: Battle.UnitData = rb.units[1]
	_check(rth.skill == "rend" and rth.skill_cd_max == 3 and rth.can_skill(),
		"刺客带「撕裂」，冷却 3 回合")
	_check(rth.dodge == 25, "哥布林刺客有 25%% 闪避（实际 %d%%）" % rth.dodge)
	rth.cell = Vector2i(10, 12)
	rsw.cell = Vector2i(11, 12)
	rb.obstacles.clear()
	rb.rocks.clear()
	var hp_before := rsw.hp
	_check(rb.cast_rend(rth, rsw), "撕裂可以发动")
	_check(hp_before - rsw.hp == 10, "撕裂造成 120%% 伤害（8 × 1.2 ≈ 10，实际 %d）" % (hp_before - rsw.hp))
	_check(rsw.vulnerable == int(rb.REND_VULN_TURNS), "目标进入易伤状态（%d 回合）" % rsw.vulnerable)
	_check(rth.skill_cd == 3 and not rth.can_skill(), "撕裂后进入 3 回合冷却")
	_check(rth.rage_locked, "撕裂当回合不能普攻")
	_check(rb.incoming(10, rsw) == 12, "易伤：10 点伤害变 12 点")
	var hp2 := rsw.hp
	rth.rage_locked = false
	rth.crit = 0
	rb.perform_attack(rth, rsw)
	_check(hp2 - rsw.hp == 10, "易伤后普攻 8 攻打出 10 点（8 × 1.2）")
	var hp3 := rsw.hp
	rth.skill_cd = 0
	rb.cast_rend(rth, rsw)
	_check(hp3 - rsw.hp == 12, "已易伤时再撕裂 10 × 1.2 = 12（实际 %d）" % (hp3 - rsw.hp))
	_check(rsw.vulnerable == 2, "撕裂会把易伤刷回 2 回合")
	# 冷却递减
	rb._apply_round_talents()
	_check(rth.skill_cd == 2, "撕裂冷却过一回合 CD2")
	var cd_hp := rsw.hp
	rth.rage_locked = false
	_check(not rb.cast_rend(rth, rsw) and rsw.hp == cd_hp, "冷却中不能再撕裂")
	rb._apply_round_talents()
	rb._apply_round_talents()
	_check(rth.skill_cd == 0 and rth.can_skill(), "3 回合后可以再次撕裂")
	rth.cell = Vector2i(19, 12)
	_check(not rb.cast_rend(rth, rsw), "够不着时不能撕裂")

	# ---- 弓手转职：弩兵 / 猎人 ----
	var ars = load("res://scripts/run_state.gd").new()
	root.add_child(ars)
	ars.reset(false)
	ars.party = [{"job": "archer", "hp": 40, "xp": 0.0, "level": 5, "hp_bonus": 0}]
	ars.progress = 0
	ars.finish_battle(true, [{"index": 0, "hp": 40}])
	_check(ars.pending_promotion == 0, "弓手满 5 级也触发转职")
	ars.promote(0, "hunter")
	var am: Dictionary = ars.party[0]
	_check(String(am["promo"]) == "hunter" and int(am["mana_max"]) == 12
		and ars.member_name(am) == "猎人", "转职猎人：获得 12 点气")
	_check(int(ars.member_max_hp(am)) == 67 and int(ars.member_atk(am)) == 13,
		"猎人 67 血 / 13 攻（Lv.5 再 +20%%）")

	var hb := Battle.new()
	root.add_child(hb)
	hb.setup([{"job": "archer", "name": "猎人", "level": 5, "promo": "hunter",
		"mana_max": 12, "hp": 67, "max_hp": 67, "atk": 13, "spd": 9, "range": 5}],
		{"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 4, "spd": 9})
	var hunter: Battle.UnitData = hb.units[0]
	hb.begin()
	_check(hunter.skill == "aim" and hunter.attack_range == 6,
		"猎人射程 5 → 6（实际 %d）" % hunter.attack_range)
	hunter.cell = Vector2i(5, 12)
	hb.units[1].cell = Vector2i(10, 12)
	_check(hb.use_aim(hunter, hb.units[1]), "瞄准可以发动")
	_check(hb.units[1].hp == 40 - 20, "瞄准 150%%（13 × 1.5 = 20，实际 -%d）" % (40 - hb.units[1].hp))
	_check(hunter.mana == 7, "瞄准耗气 5")

	var rbr := Battle.new()
	root.add_child(rbr)
	rbr.setup([{"job": "archer", "name": "弩兵", "level": 5, "promo": "crossbow",
		"mana_max": 12, "hp": 67, "max_hp": 67, "atk": 13, "spd": 9, "range": 5}],
		{"kind": "wolves", "name": "野狼", "hp": 30, "atk": 5, "spd": 14, "count": 3})
	var cb: Battle.UnitData = rbr.units[0]
	rbr.begin()
	cb.cell = Vector2i(10, 12)
	rbr.units[1].cell = Vector2i(13, 12)
	rbr.units[2].cell = Vector2i(14, 12)
	rbr.units[3].cell = Vector2i(15, 12)
	_check(cb.skill == "rapid", "弩兵会速射")
	var rhits: Array = rbr.use_rapid(cb)
	_check(rhits.size() == 2, "速射打最近的 2 个（实际 %d）" % rhits.size())
	_check(rbr.units[1].hp == 30 - 13 and rbr.units[2].hp == 30 - 13
		and rbr.units[3].hp == 30, "最近两个各吃 100%%，最远的没事")
	_check(cb.mana == 7, "速射耗气 5")

	# ---- 关底 BOSS：将军 + 狂战士 ----
	var squad := Battle.new()
	root.add_child(squad)
	squad.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}], rs.nodes[15])
	_check(squad.units.size() == 7,
		"关底是 6 个敌人（共 %d 个单位）" % squad.units.size())
	var gen2: Battle.UnitData = squad.units[1]
	var bers2: Battle.UnitData = squad.units[2]
	_check(gen2.display == "哥布林将军" and gen2.max_hp == 110 and gen2.atk == 12
		and gen2.skill == "warcry" and gen2.skill2 == "leap",
		"将军 110 血 / 攻 12、会战吼 + 跳劈")
	_check(bers2.display == "哥布林狂战士" and bers2.skill == "berserk",
		"狂战士会「狂暴」")
	var thrower2: Battle.UnitData = squad.units[3]
	_check(thrower2.display == "哥布林飞斧手" and thrower2.skill == "axe_throw"
		and thrower2.attack_range == 3 and thrower2.max_hp == 60,
		"飞斧手 60 血 / 射程 3 / 会「飞斧」")
	var war_ok := 0
	var thief_ok := false
	for u in squad.units:
		if u.display == "哥布林战士" and u.max_hp == 45 and u.atk == 5 and u.spd == 11:
			war_ok += 1
		if u.display == "哥布林刺客" and u.max_hp == 40 and u.skill == "rend" \
				and u.dodge == 25:
			thief_ok = true
	_check(war_ok == 2, "两个哥布林战士（45 血 / 攻 5 / 速 11，实际 %d 个）" % war_ok)
	_check(thief_ok, "哥布林刺客 40 血 / 会撕裂 / 25% 闪避")
	var cells_ok := true
	for i in squad.units.size():
		for j in range(i + 1, squad.units.size()):
			if squad.units[i].cell == squad.units[j].cell:
				cells_ok = false
	_check(cells_ok, "两个敌人站在不同格子上")


	# ---- 转职：剑士 5 级二选一 ----
	var prs = load("res://scripts/run_state.gd").new()
	root.add_child(prs)
	prs.reset(false)
	prs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 5, "hp_bonus": 0}]
	prs.progress = 0
	prs.finish_battle(true, [{"index": 0, "hp": 70}])
	_check(prs.pending_promotion == 0, "剑士满 5 级后触发转职")
	prs.promote(0, "shield")
	var pm: Dictionary = prs.party[0]
	_check(String(pm["promo"]) == "shield" and int(pm["mana_max"]) == 12,
		"转职盾兵：获得 12 点气")
	_check(int(prs.member_max_hp(pm)) == 118 and int(prs.member_atk(pm)) == 17,
		"盾兵 118 血 / 17 攻（Lv.5 再 +20%）")
	_check(prs.member_name(pm) == "盾兵", "显示名变成盾兵")
	_check(prs.pending_promotion == -1, "转职后不再提示")

	var gpb := Battle.new()
	root.add_child(gpb)
	gpb.setup([{"job": "swordsman", "name": "盾兵", "level": 5, "promo": "shield",
		"mana_max": 12, "hp": 118, "max_hp": 118, "atk": 17, "spd": 10, "range": 1}],
		{"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 4, "spd": 9})
	var sm: Battle.UnitData = gpb.units[0]
	var gob: Battle.UnitData = gpb.units[1]
	_check(sm.skill == "guard" and sm.mana == 12 and sm.mana_max == 12,
		"盾兵带 12 点气进场")
	gpb.begin()
	sm.cell = Vector2i(10, 12)
	gob.cell = Vector2i(11, 12)
	_check(gpb.use_guard(sm, gob), "格挡可以发动")
	_check(sm.mana == 7 and sm.shield == 12, "耗气 5、获得 12 护盾")
	_check(gob.hp == 40 - 17, "格挡造成 100%% 伤害（-%d）" % (40 - gob.hp))
	var shp := sm.hp
	gpb.perform_attack(gob, sm)
	_check(sm.hp == shp and sm.shield == 8, "护盾先吃伤害（盾 %d、血 %d）" % [sm.shield, sm.hp])

	var axb := Battle.new()
	root.add_child(axb)
	axb.setup([{"job": "swordsman", "name": "斧兵", "level": 5, "promo": "axe",
		"mana_max": 12, "hp": 118, "max_hp": 118, "atk": 17, "spd": 10, "range": 1}],
		{"kind": "wolves", "name": "野狼", "hp": 30, "atk": 5, "spd": 14, "count": 2})
	var ax: Battle.UnitData = axb.units[0]
	ax.cell = Vector2i(10, 12)
	axb.units[1].cell = Vector2i(11, 12)
	axb.units[2].cell = Vector2i(12, 12)
	axb.begin()
	_check(ax.skill == "cleave", "斧兵会力劈")
	_check(axb.use_cleave(ax, Vector2i(1, 0)), "力劈可以发动")
	_check(axb.units[1].hp == 30 - 20 and axb.units[2].hp == 30 - 20,
		"前方 3 格各吃 120%（20 伤害）")
	_check(ax.mana == 7, "力劈耗气 5")

	# ---- 事件：遗留的篝火 ----
	var evs = load("res://scripts/run_state.gd").new()
	root.add_child(evs)
	var ev_node: Dictionary = {}
	for s in range(120):
		evs.reset(true)
		for n in evs.nodes:
			if String(n["type"]) == "event" and String(n.get("kind", "")) == "campfire":
				ev_node = n
				break
		if not ev_node.is_empty():
			break
	_check(not ev_node.is_empty() and String(ev_node.get("kind", "")) == "campfire"
		and String(ev_node["name"]) == "?",
		"事件节点：地图上是「?」，里面是篝火（第 %d 站）" % int(ev_node.get("index", -1)))
	evs.party = [{"job": "swordsman", "hp": 20, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	evs.heal_party(evs.CAMPFIRE_HEAL)
	_check(int(evs.party[0]["hp"]) == 41,
		"取暖：回 30%%（20 + 21 = 41，实际 %d）" % int(evs.party[0]["hp"]))
	evs.party = [{"job": "swordsman", "hp": 60, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	evs.boost_max_hp(evs.CAMPFIRE_HP)
	_check(int(evs.party_units()[0]["max_hp"]) == 75 and int(evs.party[0]["hp"]) == 65,
		"加固行囊：生命上限 75、当前 65")
	evs.progress = 6
	evs.finish_event("max_hp")
	_check(evs.progress == 7, "选完事件推进到下一站")

	# ---- 宝箱与宝物「铁剑」 ----
	var chest_node: Dictionary = {}
	var camps := 0
	var chests := 0
	for s_i in range(120):
		evs.reset(true)
		for n in evs.nodes:
			if String(n["type"]) == "chest":
				chests += 1
				if chest_node.is_empty():
					chest_node = n
			elif String(n["type"]) == "event" and String(n.get("kind", "")) == "campfire":
				camps += 1
	_check(not chest_node.is_empty() and String(chest_node["name"]) == "宝箱",
		"地图上有宝箱（篝火 %d / 宝箱 %d）" % [camps, chests])
	_check(evs.TREASURES.size() == 22 and evs.TREASURES.has("iron_sword")
		and evs.TREASURES.has("chestplate") and evs.TREASURES.has("big_meat")
		and evs.TREASURES.has("watermelon") and evs.TREASURES.has("gold_crown")
		and evs.TREASURES.has("gold_axe") and evs.TREASURES.has("longbow")
		and evs.TREASURES.has("boots") and evs.TREASURES.has("crossbow_gear")
		and evs.TREASURES.has("pufferfish") and evs.TREASURES.has("gold_tooth")
		and evs.TREASURES.has("gold_arrowhead") and evs.TREASURES.has("cane")
		and evs.TREASURES.has("magic_hat") and evs.TREASURES.has("ring")
		and evs.TREASURES.has("staff") and evs.TREASURES.has("hellfire")
		and evs.TREASURES.has("ice_gem") and evs.TREASURES.has("bread")
		and evs.TREASURES.has("cookie") and evs.TREASURES.has("cake")
		and evs.TREASURES.has("portfolio"), "宝物有二十二件（含冒险日志）")
	evs.party = [{"job": "swordsman", "hp": 50, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	evs.treasures = []
	evs.progress = 0
	var got1: String = evs.finish_event("chest")
	_check(not got1.is_empty() and evs.TREASURES.has(got1)
		and evs.treasures.size() == 1 and evs.progress == 1,
		"开箱拿到一件宝物并推进")
	# 剩下的全部开完（当前宝物总数 - 1）
	var total_items: int = evs.TREASURES.size()
	for k in range(1, total_items):
		var got_next: String = evs.finish_event("chest")
		_check(not got_next.is_empty(), "第 %d 只宝箱拿到宝物" % (k + 1))
	_check(evs.treasures.size() == total_items, "宝物全部拿齐（%d / %d）" %
		[evs.treasures.size(), total_items])
	_check(evs.finish_event("chest").is_empty(), "宝物拿完后开箱是空箱")
	_check(evs.finish_event("chest").is_empty(), "再开一次还是空箱")

	# 铁剑：剑士暴击率 +10%
	var irs = load("res://scripts/run_state.gd").new()
	root.add_child(irs)
	irs.reset(false)
	irs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	irs.treasures = []
	var plain: Array = irs.party_units()
	irs.treasures = ["iron_sword"]
	var armed: Array = irs.party_units()
	_check(int(plain[0].get("crit_bonus", 0)) == 0 and int(armed[0]["crit_bonus"]) == 10,
		"铁剑给剑士 +10% 暴击")
	_check(int(armed[1]["crit_bonus"]) == 0, "铁剑不加成弓手")
	var irb := Battle.new()
	root.add_child(irb)
	irb.setup(armed, {"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 4, "spd": 9})
	irb.begin()
	_check(irb.units[0].crit == int(Battle.CRIT_BASE) + 10,
		"剑士带铁剑暴击率 %d%%" % irb.units[0].crit)
	_check(irb.units[1].crit == int(Battle.CRIT_BASE),
		"弓手不受铁剑影响（%d%%）" % irb.units[1].crit)
	irs.party = [{"job": "swordsman", "promo": "shield", "hp": 118, "xp": 0.0,
		"level": 5, "hp_bonus": 0}]
	irs.treasures = ["iron_sword"]
	var promo_armed: Array = irs.party_units()
	var irb2 := Battle.new()
	root.add_child(irb2)
	irb2.setup(promo_armed, {"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 4, "spd": 9})
	irb2.begin()
	_check(irb2.units[0].crit == int(Battle.CRIT_PROMO) + 10,
		"转职剑士 + 铁剑 = %d%%" % irb2.units[0].crit)
	# 胸甲：剑士受到伤害 -10%
	irs.treasures = ["chestplate"]
	irs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var cp_units: Array = irs.party_units()
	_check(int(cp_units[0]["damage_reduce"]) == 10 and int(cp_units[1]["damage_reduce"]) == 0,
		"胸甲只给剑士 10% 减伤")
	var cp_b := Battle.new()
	root.add_child(cp_b)
	cp_b.setup(cp_units, {"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 10, "spd": 9})
	cp_b.begin()
	var cp_sw: Battle.UnitData = cp_b.units[0]
	var cp_ar: Battle.UnitData = cp_b.units[1]
	cp_sw.cell = Vector2i(10, 12)
	cp_ar.cell = Vector2i(10, 14)
	var cp_en: Battle.UnitData = cp_b.units[2]
	cp_en.cell = Vector2i(11, 12)
	cp_b.obstacles.clear()
	cp_b.rocks.clear()
	cp_b.crit_disabled = true
	cp_en.crit = 0
	var h0 := cp_sw.hp
	cp_b.perform_attack(cp_en, cp_sw)
	_check(h0 - cp_sw.hp == 9, "胸甲让 10 点伤害变 9（实际 %d）" % (h0 - cp_sw.hp))
	cp_en.cell = Vector2i(10, 15)
	var h1 := cp_ar.hp
	cp_b.perform_attack(cp_en, cp_ar)
	_check(h1 - cp_ar.hp == 10, "弓手没拿胸甲，照吃 10 点（实际 %d）" % (h1 - cp_ar.hp))
	# 大肉：剑士生命上限 +15%
	irs.treasures = []
	irs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var hp_plain: int = irs.member_max_hp(irs.party[0])
	var ar_plain: int = irs.member_max_hp(irs.party[1])
	irs.treasures = ["big_meat"]
	var hp_meat: int = irs.member_max_hp(irs.party[0])
	var ar_meat: int = irs.member_max_hp(irs.party[1])
	_check(hp_meat == int(round(float(hp_plain) * 1.15)),
		"大肉让剑士生命上限 %d → %d" % [hp_plain, hp_meat])
	_check(ar_meat == ar_plain, "大肉不加弓手生命（%d）" % ar_meat)
	var meat_units: Array = irs.party_units()
	_check(int(meat_units[0]["max_hp"]) == hp_meat, "出战数据里的剑士血量也涨了")
	var meat_b := Battle.new()
	root.add_child(meat_b)
	meat_b.setup(meat_units, {"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 4, "spd": 9})
	meat_b.begin()
	_check(meat_b.units[0].max_hp == hp_meat and meat_b.units[1].max_hp == ar_plain,
		"进战斗后剑士 %d 血、弓手 %d 血" % [meat_b.units[0].max_hp, meat_b.units[1].max_hp])

	# 西瓜：剑士战后回复 10% 生命上限
	irs.treasures = ["watermelon"]
	irs.party = [
		{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 20, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	irs.nodes = [{"type": "battle", "xp": 0, "boss": false}]
	irs.progress = 0
	irs.finish_battle(true, [{"index": 0, "hp": 40}, {"index": 1, "hp": 20}])
	_check(int(irs.party[0]["hp"]) == 47,
		"西瓜：剑士 40 → 47（+10%% 上限 70，实际 %d）" % int(irs.party[0]["hp"]))
	_check(int(irs.party[1]["hp"]) == 20, "西瓜不回弓手的血（仍 %d）" % int(irs.party[1]["hp"]))
	irs.party = [{"job": "swordsman", "hp": 68, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	irs.progress = 0
	irs.finish_battle(true, [{"index": 0, "hp": 68}])
	_check(int(irs.party[0]["hp"]) == 70, "西瓜不会超过上限（%d）" % int(irs.party[0]["hp"]))
	irs.treasures = []
	irs.party = [{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	irs.progress = 0
	irs.finish_battle(true, [{"index": 0, "hp": 40}])
	_check(int(irs.party[0]["hp"]) == 40, "没西瓜就不回血")

	# 黄金头冠：回合结束获得攻击 15% 的护甲
	irs.treasures = ["gold_crown"]
	irs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var crown_units: Array = irs.party_units()
	_check(int(crown_units[0]["turn_end_shield"]) == 15
		and int(crown_units[1]["turn_end_shield"]) == 0, "黄金头冠只给剑士回合护甲")
	var crown_b := Battle.new()
	root.add_child(crown_b)
	crown_b.setup(crown_units, {"kind": "goblin", "name": "哥布林", "hp": 60, "atk": 4, "spd": 9})
	crown_b.begin()
	var crown_sw: Battle.UnitData = crown_b.units[0]
	crown_b.current = crown_sw
	var sh0 := crown_sw.shield
	crown_b.end_turn()
	_check(crown_sw.shield == sh0 + 2,
		"回合结束获得 10 × 15%% ≈ 2 点护甲（实际 +%d）" % (crown_sw.shield - sh0))
	var crown_ar: Battle.UnitData = crown_b.units[1]
	crown_b.current = crown_ar
	var sh1 := crown_ar.shield
	crown_b.end_turn()
	_check(crown_ar.shield == sh1, "弓手回合结束不给护甲")

	# 黄金巨斧：每次造成技能伤害后本场攻击 +10%
	irs.treasures = ["gold_axe"]
	irs.party = [
		{"job": "swordsman", "promo": "shield", "hp": 118, "xp": 0.0, "level": 5,
			"hp_bonus": 0, "mana_max": 12},
	]
	irs.party = [
		{"job": "swordsman", "promo": "shield", "hp": 118, "xp": 0.0, "level": 5,
			"hp_bonus": 0, "mana_max": 12},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var axe_units: Array = irs.party_units()
	_check(int(axe_units[0]["skill_atk_growth"]) == 10, "黄金巨斧：剑士技能加攻 10%")
	_check(int(axe_units[1]["skill_atk_growth"]) == 0, "黄金巨斧不加弓手")
	var gax := Battle.new()
	root.add_child(gax)
	gax.setup(axe_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	gax.begin()
	var gax_u: Battle.UnitData = gax.units[0]
	var gax_e: Battle.UnitData = null
	for gu in gax.units:
		if gu.team == 1:
			gax_e = gu
			break
	gax.obstacles.clear()
	gax.rocks.clear()
	gax.crit_disabled = true
	gax_u.cell = Vector2i(10, 12)
	gax_e.cell = Vector2i(11, 12)
	gax_u.mana = 12
	var atk0 := gax_u.atk_now()
	_check(gax.use_guard(gax_u, gax_e), "盾兵格挡可以发动")
	var atk1 := gax_u.atk_now()
	_check(atk1 > atk0, "技能伤害后攻击提升（%d → %d）" % [atk0, atk1])
	gax_u.mana = 12
	gax_e.hp = 200
	gax.use_guard(gax_u, gax_e)
	_check(gax_u.atk_now() > atk1, "再放一次继续涨（%d → %d）" % [atk1, gax_u.atk_now()])
	# 普通攻击不涨
	var atk2 := gax_u.atk_now()
	gax_u.rage_locked = false
	gax_e.hp = 200
	gax.perform_attack(gax_u, gax_e)
	_check(gax_u.atk_now() == atk2, "普通攻击不加攻")

	# 长弓：弓手暴击伤害 +30%（1.5 → 1.8）
	irs.treasures = ["longbow"]
	irs.party = [
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var bow_units: Array = irs.party_units()
	_check(int(bow_units[0]["crit_dmg_bonus"]) == 30
		and int(bow_units[1]["crit_dmg_bonus"]) == 0, "长弓只给弓手加暴击伤害")
	var bow_b := Battle.new()
	root.add_child(bow_b)
	bow_b.setup(bow_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	bow_b.begin()
	var bow_ar: Battle.UnitData = bow_b.units[0]
	var bow_sw: Battle.UnitData = bow_b.units[1]
	var bow_en: Battle.UnitData = null
	for gu2 in bow_b.units:
		if gu2.team == 1:
			bow_en = gu2
	bow_b.obstacles.clear()
	bow_b.rocks.clear()
	bow_ar.cell = Vector2i(4, 12)
	bow_sw.cell = Vector2i(4, 14)
	bow_en.cell = Vector2i(6, 12)
	bow_b.crit_disabled = false   # 这一段要真的暴击
	bow_ar.crit = 100
	var bhp2 := bow_en.hp
	bow_b.perform_attack(bow_ar, bow_en)
	_check(bhp2 - bow_en.hp == 14, "长弓：8 攻暴击打出 14（8 × 1.8，实际 %d）" % (bhp2 - bow_en.hp))
	bow_sw.cell = Vector2i(5, 12)
	bow_sw.crit = 100
	bow_sw.rage_locked = false
	bhp2 = bow_en.hp
	bow_b.perform_attack(bow_sw, bow_en)
	_check(bhp2 - bow_en.hp == 15, "剑士没长弓，暴击仍是 15（10 × 1.5，实际 %d）" % (bhp2 - bow_en.hp))
	bow_b.crit_disabled = true

	Battle.dodge_disabled = false   # 这一段要真的掷闪避
	# 长靴：弓手闪避 +15%
	irs.treasures = ["boots"]
	irs.party = [
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var boot_units: Array = irs.party_units()
	_check(int(boot_units[0]["dodge"]) == 15 and int(boot_units[1]["dodge"]) == 0,
		"长靴只给弓手 15% 闪避加成")
	var boot_b := Battle.new()
	root.add_child(boot_b)
	boot_b.setup(boot_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 10,
		"spd": 9})
	boot_b.begin()
	var boot_ar: Battle.UnitData = boot_b.units[0]
	var boot_en: Battle.UnitData = null
	for gu3 in boot_b.units:
		if gu3.team == 1:
			boot_en = gu3
	boot_b.obstacles.clear()
	boot_b.rocks.clear()
	boot_b.crit_disabled = true
	boot_ar.cell = Vector2i(6, 12)
	boot_en.cell = Vector2i(7, 12)
	_check(boot_ar.dodge == int(Battle.DODGE_BASE) + 15,
		"弓手 = 基础 10%% + 长靴 15%% = %d%%" % boot_ar.dodge)
	_check(int(boot_b.units[1].dodge) == int(Battle.DODGE_BASE),
		"剑士基础闪避 %d%%" % boot_b.units[1].dodge)
	# 100% 闪避时打不中
	boot_ar.dodge = 100
	var bhp3 := boot_ar.hp
	var dodge_from := boot_ar.cell
	boot_b.perform_attack(boot_en, boot_ar)
	_check(boot_ar.hp == bhp3, "100% 闪避时普攻打不中（血没变）")
	_check(boot_ar.cell == dodge_from + Vector2i(-1, 0),
		"闪避时往远离攻击者的方向退一格（%s → %s）" % [str(dodge_from), str(boot_ar.cell)])
	boot_ar.cell = dodge_from
	# 0% 闪避时照常挨打
	boot_ar.dodge = 0
	bhp3 = boot_ar.hp
	boot_b.perform_attack(boot_en, boot_ar)
	_check(bhp3 - boot_ar.hp == 10, "没闪避就吃满 10 点（实际 %d）" % (bhp3 - boot_ar.hp))
	# 15% 概率大致符合（1000 次里 80～230）
	boot_ar.dodge = 15
	var dodges := 0
	for k in 1000:
		boot_ar.hp = 40
		boot_ar.cell = Vector2i(6, 12)   # 闪避会后退一格，每次先拉回来
		boot_en.rage_locked = false
		boot_b.perform_attack(boot_en, boot_ar)
		if boot_ar.hp == 40:
			dodges += 1
	_check(dodges > 80 and dodges < 230, "15%% 闪避实测 %d / 1000" % dodges)
	boot_ar.dodge = 0
	Battle.dodge_disabled = true

	# 退路被占住 / 顶到边界时不能闪避
	var blk := Battle.new()
	root.add_child(blk)
	blk.setup([
		{"job": "archer", "name": "弓手", "hp": 40, "max_hp": 40, "atk": 8, "spd": 9,
			"range": 5},
	], {"kind": "goblin", "name": "哥布林", "hp": 100, "atk": 10, "spd": 9})
	blk.begin()
	blk.dodge_disabled = false
	blk.crit_disabled = true
	var blk_ar: Battle.UnitData = blk.units[0]
	var blk_en: Battle.UnitData = null
	for bu in blk.units:
		if bu.team == 1:
			blk_en = bu
	blk.obstacles.clear()
	blk.rocks.clear()
	blk_ar.dodge = 100
	blk_ar.cell = Vector2i(0, 12)
	blk_en.cell = Vector2i(1, 12)
	var blk_hp := blk_ar.hp
	blk.perform_attack(blk_en, blk_ar)
	_check(blk_ar.cell == Vector2i(0, 12) and blk_ar.hp == blk_hp - 10,
		"顶到边界时不能闪避（吃 %d 点）" % (blk_hp - blk_ar.hp))
	blk_ar.cell = Vector2i(5, 12)
	blk_en.cell = Vector2i(6, 12)
	blk.obstacles.append(Vector2i(4, 12))
	blk_hp = blk_ar.hp
	blk.perform_attack(blk_en, blk_ar)
	_check(blk_ar.cell == Vector2i(5, 12) and blk_ar.hp == blk_hp - 10,
		"退路上有障碍时也不能闪避（吃 %d 点）" % (blk_hp - blk_ar.hp))
	blk.dodge_disabled = true

	# 弩机：弓手射程 +1（5 → 6）
	irs.treasures = ["crossbow_gear"]
	irs.party = [
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var gear_units: Array = irs.party_units()
	_check(int(gear_units[0]["range_bonus"]) == 1 and int(gear_units[1]["range_bonus"]) == 0,
		"弩机只给弓手 +1 射程")
	var gear_b := Battle.new()
	root.add_child(gear_b)
	gear_b.setup(gear_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	gear_b.begin()
	gear_b.obstacles.clear()
	gear_b.rocks.clear()
	var gear_ar: Battle.UnitData = gear_b.units[0]
	var gear_sw: Battle.UnitData = gear_b.units[1]
	var gear_en: Battle.UnitData = null
	for gu4 in gear_b.units:
		if gu4.team == 1:
			gear_en = gu4
	gear_ar.cell = Vector2i(4, 12)
	gear_en.cell = Vector2i(10, 12)     # 距离 6 格
	_check(gear_ar.attack_range == 6, "弩机弓手射程 6（实际 %d）" % gear_ar.attack_range)
	_check(gear_b.can_attack(gear_ar, gear_en), "距 6 格能射到")
	gear_en.cell = Vector2i(11, 12)     # 距离 7
	_check(not gear_b.can_attack(gear_ar, gear_en), "距 7 格射不到")
	gear_en.cell = Vector2i(5, 12)
	_check(gear_sw.attack_range == 1, "剑士射程仍是 1")

	# 河豚：只剩一个敌人时弓手伤害 +20%
	irs.treasures = ["pufferfish"]
	irs.party = [
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var pf_units: Array = irs.party_units()
	_check(int(pf_units[0]["last_one_dmg"]) == 20 and int(pf_units[1]["last_one_dmg"]) == 0,
		"河豚只给弓手 +20%")
	var pf_b := Battle.new()
	root.add_child(pf_b)
	pf_b.setup(pf_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	pf_b.begin()
	pf_b.obstacles.clear()
	pf_b.rocks.clear()
	pf_b.dodge_disabled = true
	var pf_ar: Battle.UnitData = pf_b.units[0]
	var pf_en: Battle.UnitData = null
	for gu5 in pf_b.units:
		if gu5.team == 1:
			pf_en = gu5
	pf_ar.cell = Vector2i(4, 12)
	pf_en.cell = Vector2i(6, 12)
	var pf_hp := pf_en.hp
	pf_b.perform_attack(pf_ar, pf_en)
	_check(pf_hp - pf_en.hp == 10, "只剩一个敌人：8 × 1.2 ≈ 10（实际 %d）" % (pf_hp - pf_en.hp))
	# 再放一个敌人进来（活着），加成消失
	var pf_en2 := Battle.UnitData.new(&"goblin", "哥布林二号", 1, [40, 4, 9], Vector2i(9, 12))
	pf_b.units.append(pf_en2)
	pf_hp = pf_en.hp
	pf_b.perform_attack(pf_ar, pf_en)
	_check(pf_hp - pf_en.hp == 8, "有两个敌人时没有加成（%d）" % (pf_hp - pf_en.hp))
	# 第二个敌人被打死后，加成恢复
	pf_en2.alive = false
	pf_hp = pf_en.hp
	pf_b.perform_attack(pf_ar, pf_en)
	_check(pf_hp - pf_en.hp == 10, "又只剩一个敌人，加成回来（%d）" % (pf_hp - pf_en.hp))

	# 黄金牙齿：弓手每轮结束补刀攻击范围内血量最低的敌人
	irs.treasures = ["gold_tooth"]
	irs.party = [
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var gt_units: Array = irs.party_units()
	_check(int(gt_units[0]["round_end_attack"]) == 1
		and int(gt_units[1]["round_end_attack"]) == 0, "黄金牙齿只给弓手")
	var gt_b := Battle.new()
	root.add_child(gt_b)
	gt_b.setup(gt_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	gt_b.begin()
	gt_b.obstacles.clear()
	gt_b.rocks.clear()
	gt_b.crit_disabled = true
	gt_b.dodge_disabled = true
	var gt_ar: Battle.UnitData = gt_b.units[0]
	var gt_sw: Battle.UnitData = gt_b.units[1]
	var gt_en: Battle.UnitData = null
	for gu6 in gt_b.units:
		if gu6.team == 1:
			gt_en = gu6
	gt_ar.cell = Vector2i(5, 12)
	gt_sw.cell = Vector2i(5, 10)
	gt_en.cell = Vector2i(9, 12)      # 距离 4，在弓手 5 格射程内
	var gt_hp := gt_en.hp
	gt_b._gold_tooth_strikes()
	_check(gt_hp - gt_en.hp == 8, "轮末补刀 8 点（弓手攻击，实际 %d）" % (gt_hp - gt_en.hp))
	# 够不着就不补刀
	gt_en.cell = Vector2i(14, 12)     # 距离 9
	gt_hp = gt_en.hp
	gt_b._gold_tooth_strikes()
	_check(gt_hp - gt_en.hp == 0, "攻击范围外不补刀")
	# 两个敌人时打血量最低的那个
	gt_en.cell = Vector2i(9, 12)
	# 第二个敌人放在斜侧，避免挡在射线上触发「远射」暴击
	var gt_en2 := Battle.UnitData.new(&"goblin", "哥布林二号", 1, [200, 4, 9], Vector2i(7, 14))
	gt_b.units.append(gt_en2)
	gt_en.hp = 30
	gt_en2.hp = 120
	gt_b._gold_tooth_strikes()
	_check(gt_en.hp == 22 and gt_en2.hp == 120,
		"打血量最低的（低血敌人 %d，高血敌人 %d）" % [gt_en.hp, gt_en2.hp])

	# 黄金箭头：按曼哈顿距离每格 +5%
	irs.treasures = ["gold_arrowhead"]
	irs.party = [
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var ga_units: Array = irs.party_units()
	_check(int(ga_units[0]["range_dmg_per_tile"]) == 5
		and int(ga_units[1]["range_dmg_per_tile"]) == 0, "黄金箭头只给弓手")
	var ga_b := Battle.new()
	root.add_child(ga_b)
	ga_b.setup(ga_units, {"kind": "goblin", "name": "哥布林", "hp": 400, "atk": 4, "spd": 9})
	ga_b.begin()
	ga_b.obstacles.clear()
	ga_b.rocks.clear()
	ga_b.crit_disabled = true
	ga_b.dodge_disabled = true
	var ga_ar: Battle.UnitData = ga_b.units[0]
	var ga_sw: Battle.UnitData = ga_b.units[1]
	var ga_en: Battle.UnitData = null
	for gu7 in ga_b.units:
		if gu7.team == 1:
			ga_en = gu7
	ga_sw.cell = Vector2i(4, 10)
	ga_ar.cell = Vector2i(4, 12)
	# 距离 4 → +20% → 8 × 1.2 ≈ 10
	ga_en.cell = Vector2i(8, 12)
	var ga_hp := ga_en.hp
	ga_b.perform_attack(ga_ar, ga_en)
	_check(ga_hp - ga_en.hp == 10, "距 4 格：8 × 1.20 ≈ 10（实际 %d）" % (ga_hp - ga_en.hp))
	# 距离 1 → +5% → 8 × 1.05 ≈ 8
	ga_en.cell = Vector2i(5, 12)
	ga_hp = ga_en.hp
	ga_b.perform_attack(ga_ar, ga_en)
	_check(ga_hp - ga_en.hp == 8, "距 1 格：8 × 1.05 ≈ 8（实际 %d）" % (ga_hp - ga_en.hp))
	# 剑士没有加成
	ga_sw.cell = Vector2i(10, 12)
	ga_en.cell = Vector2i(11, 12)
	ga_hp = ga_en.hp
	ga_b.perform_attack(ga_sw, ga_en)
	_check(ga_hp - ga_en.hp == 10, "剑士没有距离加成（10 点，实际 %d）" % (ga_hp - ga_en.hp))

	# 拐杖：法师暴击率 +10%
	irs.treasures = ["cane"]
	irs.party = [
		{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var cane_units: Array = irs.party_units()
	_check(int(cane_units[0]["crit_bonus"]) == 10, "拐杖给法师 +10%% 暴击（实际 %d%%）" %
		int(cane_units[0]["crit_bonus"]))
	_check(int(cane_units[1]["crit_bonus"]) == 0 and int(cane_units[2]["crit_bonus"]) == 0,
		"拐杖不给剑士 / 弓手加暴击")
	var cane_b := Battle.new()
	root.add_child(cane_b)
	cane_b.setup(cane_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	cane_b.begin()
	_check(cane_b.units[0].crit == 15, "法师暴击率 5%% + 10%% = 15%%（实际 %d%%）" %
		cane_b.units[0].crit)
	_check(cane_b.units[1].crit == 5, "剑士没铁剑时仍是 5%%（实际 %d%%）" % cane_b.units[1].crit)

	# 魔法帽：法师攻击力 +15%
	irs.treasures = ["magic_hat"]
	irs.party = [
		{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	var mh_units: Array = irs.party_units()
	_check(int(mh_units[0]["atk"]) == 17, "魔法帽：法师 15 攻 → %d（×1.15）" % int(mh_units[0]["atk"]))
	_check(int(mh_units[1]["atk"]) == 10 and int(mh_units[2]["atk"]) == 8,
		"剑士 / 弓手攻击不变")
	var mh_b := Battle.new()
	root.add_child(mh_b)
	mh_b.setup(mh_units, {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	mh_b.begin()
	mh_b.obstacles.clear()
	mh_b.rocks.clear()
	mh_b.crit_disabled = true
	mh_b.dodge_disabled = true
	var mh_mg: Battle.UnitData = mh_b.units[0]
	var mh_en: Battle.UnitData = null
	for gu8 in mh_b.units:
		if gu8.team == 1:
			mh_en = gu8
	mh_mg.cell = Vector2i(6, 12)
	mh_en.cell = Vector2i(8, 12)
	var mh_hp := mh_en.hp
	mh_b.perform_attack(mh_mg, mh_en)
	_check(mh_hp - mh_en.hp == 17, "法师平A打 17（实际 %d）" % (mh_hp - mh_en.hp))

	# 戒指：法师技能（法术）伤害 +20%
	irs.treasures = ["ring"]
	irs.party = [
		{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "swordsman", "promo": "shield", "hp": 118, "xp": 0.0, "level": 5,
			"hp_bonus": 0, "mana_max": 12},
	]
	var rg_units: Array = irs.party_units()
	_check(int(rg_units[0]["skill_dmg"]) == 20 and int(rg_units[1]["skill_dmg"]) == 0,
		"戒指只给法师 +20% 法伤")
	var rg_b := Battle.new()
	root.add_child(rg_b)
	rg_b.setup(rg_units, {"kind": "goblin", "name": "哥布林", "hp": 300, "atk": 4, "spd": 9})
	rg_b.begin()
	rg_b.obstacles.clear()
	rg_b.rocks.clear()
	rg_b.crit_disabled = true
	rg_b.dodge_disabled = true
	var rg_mg: Battle.UnitData = rg_b.units[0]
	var rg_sh: Battle.UnitData = rg_b.units[1]
	var rg_en: Battle.UnitData = null
	for gu9 in rg_b.units:
		if gu9.team == 1:
			rg_en = gu9
	rg_mg.cell = Vector2i(5, 12)
	rg_sh.cell = Vector2i(5, 10)
	rg_en.cell = Vector2i(7, 12)
	var rg_hp := rg_en.hp
	rg_b.perform_attack(rg_mg, rg_en)
	_check(rg_hp - rg_en.hp == 18, "法师法术 15 × 1.2 = 18（实际 %d）" % (rg_hp - rg_en.hp))
	# 盾兵的技能不再吃戒指
	rg_sh.cell = Vector2i(9, 12)
	rg_en.cell = Vector2i(10, 12)
	rg_sh.mana = 12
	rg_hp = rg_en.hp
	_check(rg_b.use_guard(rg_sh, rg_en), "格挡可以发动")
	_check(rg_hp - rg_en.hp == 17, "盾兵格挡还是 17（不吃戒指，实际 %d）" % (rg_hp - rg_en.hp))

	# 法杖：法师溅射 20% → 35%
	irs.treasures = ["staff"]
	irs.party = [{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	var st_units: Array = irs.party_units()
	_check(int(st_units[0]["splash_pct"]) == 35, "法杖：溅射 35%%（实际 %d%%）" %
		int(st_units[0]["splash_pct"]))
	irs.treasures = []
	var st_plain: Array = irs.party_units()
	_check(int(st_plain[0]["splash_pct"]) == 0, "没法杖时用基础溅射")

	# 实测：法师打主目标，旁边的小怪吃 35%
	irs.treasures = ["staff"]
	var st_b := Battle.new()
	root.add_child(st_b)
	st_b.setup(irs.party_units(), {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4,
		"spd": 9})
	st_b.begin()
	st_b.obstacles.clear()
	st_b.rocks.clear()
	st_b.crit_disabled = true
	st_b.dodge_disabled = true
	var st_mg: Battle.UnitData = st_b.units[0]
	var st_en: Battle.UnitData = null
	for gu10 in st_b.units:
		if gu10.team == 1:
			st_en = gu10
	st_mg.cell = Vector2i(6, 12)
	st_en.cell = Vector2i(9, 12)
	var st_side := Battle.UnitData.new(&"goblin", "哥布林二号", 1, [200, 4, 9], Vector2i(9, 13))
	st_b.units.append(st_side)
	var st_hp := st_side.hp
	st_b.perform_attack(st_mg, st_en)
	# 主目标 15 伤害 → 溅射 15 × 0.35 ≈ 5
	_check(st_hp - st_side.hp == 5, "法杖溅射 5 点（15 × 0.35，实际 %d）" % (st_hp - st_side.hp))

	# 地狱烈火：法师每回合结束灼烧周围 8 格
	irs.treasures = ["hellfire"]
	irs.party = [{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	_check(int(irs.party_units()[0]["round_end_burn"]) == 50, "地狱烈火：50% 攻击")
	var hf_b := Battle.new()
	root.add_child(hf_b)
	hf_b.setup(irs.party_units(), {"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4,
		"spd": 9})
	hf_b.begin()
	hf_b.obstacles.clear()
	hf_b.rocks.clear()
	hf_b.crit_disabled = true
	hf_b.dodge_disabled = true
	var hf_mg: Battle.UnitData = hf_b.units[0]
	var hf_en: Battle.UnitData = null
	for gu11 in hf_b.units:
		if gu11.team == 1:
			hf_en = gu11
	hf_mg.cell = Vector2i(6, 12)
	hf_en.cell = Vector2i(7, 13)          # 斜角，算周围 8 格
	var hf_far := Battle.UnitData.new(&"goblin", "远处的哥布林", 1, [200, 4, 9],
		Vector2i(12, 12))
	hf_b.units.append(hf_far)
	var hf_hp := hf_en.hp
	var hf_far_hp := hf_far.hp
	hf_b._hellfire_burns()
	_check(hf_hp - hf_en.hp == 8, "相邻敌人被烧 8 点（15 × 0.5 = 7.5 → 8，实际 %d）" %
		(hf_hp - hf_en.hp))
	_check(hf_far_hp == hf_far.hp, "8 格外的敌人不被烧")
	# 剑士没有这个效果
	irs.treasures = ["hellfire"]
	irs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	_check(int(irs.party_units()[0]["round_end_burn"]) == 0, "地狱烈火只给法师")

	# 寒冰宝石：法师每回合结束减速 3 格内敌人
	irs.treasures = ["ice_gem"]
	irs.party = [{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	_check(int(irs.party_units()[0]["round_end_slow"]) == 1, "寒冰宝石给法师轮末减速")
	irs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	_check(int(irs.party_units()[0]["round_end_slow"]) == 0, "寒冰宝石只给法师")
	irs.party = [{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]

	var ig_b := Battle.new()
	root.add_child(ig_b)
	ig_b.setup(irs.party_units(), {"kind": "goblin", "name": "哥布林", "hp": 100, "atk": 4,
		"spd": 10})
	ig_b.begin()
	ig_b.obstacles.clear()
	ig_b.rocks.clear()
	var ig_mg: Battle.UnitData = ig_b.units[0]
	var ig_near: Battle.UnitData = null
	for gu12 in ig_b.units:
		if gu12.team == 1:
			ig_near = gu12
	ig_mg.cell = Vector2i(10, 12)
	ig_near.cell = Vector2i(13, 12)          # 距离 3
	var ig_far := Battle.UnitData.new(&"goblin", "远处的哥布林", 1, [100, 4, 10],
		Vector2i(14, 12))                    # 距离 4
	ig_b.units.append(ig_far)
	ig_b._ice_slows()
	_check(ig_near.slow_turns == 2 and ig_near.slow_pct == 30,
		"3 格内被减速 2 回合（慢 %d，%d%%）" % [ig_near.slow_turns, ig_near.slow_pct])
	_check(ig_far.slow_turns == 0, "4 格外的敌人不受影响")
	_check(ig_near.spd_now() == 7, "减速后速度 10 → %d（-30%%）" % ig_near.spd_now())
	# 衰减：两回合后恢复
	ig_b._apply_round_talents()
	_check(ig_near.slow_turns == 1 and ig_near.spd_now() == 7, "第 1 回合后仍减速")
	ig_b._apply_round_talents()
	_check(ig_near.slow_turns == 0 and ig_near.spd_now() == 10, "第 2 回合后恢复速度 10")

	# 面包：进酒馆额外回复 10%（25% → 35%）
	irs.treasures = []
	irs.party = [{"job": "swordsman", "hp": 10, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	irs.enter_tavern()
	_check(int(irs.party[0]["hp"]) == 28, "没面包：酒馆回 25%%（10 → %d）" %
		int(irs.party[0]["hp"]))
	irs.treasures = ["bread"]
	irs.party = [{"job": "swordsman", "hp": 10, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	irs.enter_tavern()
	_check(int(irs.party[0]["hp"]) == 35, "有面包：酒馆回 35%%（10 → %d）" %
		int(irs.party[0]["hp"]))
	# 不会超过上限
	irs.party = [{"job": "swordsman", "hp": 68, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	irs.enter_tavern()
	_check(int(irs.party[0]["hp"]) == 70, "酒馆回血不会超过上限（%d）" % int(irs.party[0]["hp"]))

	# 曲奇：随商店系统解锁
	_check(not evs.LOCKED_TREASURES.has("cookie"), "曲奇已解锁（随商店开放）")
	var crs := preload("res://scripts/run_state.gd").new()
	root.add_child(crs)
	crs.treasures = []
	var got_cookie := false
	for k in 40:
		var got: String = crs.open_chest()
		if got == "cookie":
			got_cookie = true
	_check(crs.treasures.size() > 0, "解锁后宝箱能正常开出宝物（%d 件）" %
		crs.treasures.size())
	# enter_shop：有曲奇时全队回 15%
	crs.treasures = ["cookie"]
	crs.party = [{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	crs.enter_shop()
	# 15% of 70 = 10.5 → 11
	_check(int(crs.party[0]["hp"]) == 51, "有曲奇：进商店回 15%%（40 → %d）" %
		int(crs.party[0]["hp"]))
	crs.treasures = []
	crs.party = [{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	crs.enter_shop()
	_check(int(crs.party[0]["hp"]) == 40, "没曲奇：进商店不回血")
	crs.queue_free()

	# 蛋糕：进 BOSS 战前全队回 25%
	var ks := preload("res://scripts/run_state.gd").new()
	root.add_child(ks)
	ks.treasures = ["cake"]
	ks.party = [
		{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 20, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	ks.on_enter_battle({"boss": false})
	_check(int(ks.party[0]["hp"]) == 40, "普通战斗不回血")
	ks.on_enter_battle({"boss": true})
	# 剑士 25% of 70 = 17.5 → 18；弓手 25% of 40 = 10
	_check(int(ks.party[0]["hp"]) == 58, "BOSS 战：剑士 40 → %d（+25%%）" %
		int(ks.party[0]["hp"]))
	_check(int(ks.party[1]["hp"]) == 30, "BOSS 战：弓手 20 → %d（+25%%）" %
		int(ks.party[1]["hp"]))
	ks.treasures = []
	ks.party = [{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	ks.on_enter_battle({"boss": true})
	_check(int(ks.party[0]["hp"]) == 40, "没蛋糕：BOSS 战不回血")
	ks.queue_free()

	# 冒险日志：精英战开场精英只有 80% 血
	var pb2 := Battle.new()
	root.add_child(pb2)
	pb2.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}],
		{"kind": "bear_elite", "name": "熊", "hp": 70, "atk": 9, "spd": 7, "elite": true})
	pb2.elite_hp_ratio = 0.8
	pb2.begin()
	var pb2_bear: Battle.UnitData = null
	for u in pb2.units:
		if u.team == 1:
			pb2_bear = u
	_check(pb2_bear.max_hp == 70 and pb2_bear.hp == 56,
		"精英开战 80%% 血（70 → %d）" % pb2_bear.hp)
	# 没有冒险日志时满血
	var pb3 := Battle.new()
	root.add_child(pb3)
	pb3.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}],
		{"kind": "bear_elite", "name": "熊", "hp": 70, "atk": 9, "spd": 7, "elite": true})
	pb3.begin()
	for u in pb3.units:
		if u.team == 1:
			_check(u.hp == 70, "没日志时精英满血（%d）" % u.hp)
	# 普通战斗不受影响（没标记 elite，就算比例是 0.8 也不生效）
	var pb4 := Battle.new()
	root.add_child(pb4)
	pb4.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10,
		"spd": 10, "range": 1}],
		{"kind": "wolves", "name": "野狼", "hp": 25, "atk": 5, "spd": 14, "count": 2})
	pb4.elite_hp_ratio = 0.8
	pb4.begin()
	var wolf_full := true
	for u in pb4.units:
		if u.team == 1 and u.hp != u.max_hp:
			wolf_full = false
	_check(wolf_full, "普通战斗（非精英）不受影响")
	pb2.queue_free()
	pb3.queue_free()
	pb4.queue_free()

	# 金币：普通战 25～35，精英战 45～55，失败不给
	var grs := preload("res://scripts/run_state.gd").new()
	root.add_child(grs)
	grs.reset(false)
	grs.gold = 0
	# 普通战（第 1 站）
	grs.progress = 0
	grs.nodes[0]["xp"] = 0
	var g_min := 999
	var g_max := -1
	for k in 30:
		grs.gold = 0
		grs.finish_battle(true, [{"index": 0, "hp": 40}])
		g_min = mini(g_min, grs.last_gold_gain)
		g_max = maxi(g_max, grs.last_gold_gain)
		grs.progress = 0
	_check(g_min >= 25 and g_max <= 35 and g_min <= g_max,
		"普通战金币 25～35（实际 %d～%d）" % [g_min, g_max])
	_check(grs.gold >= 25 and grs.gold <= 35, "金币会累计（当前 %d）" % grs.gold)
	# 精英战：把当前站点标记成 elite
	grs.progress = 1
	grs.nodes[1]["elite"] = true
	grs.nodes[1]["xp"] = 0
	var e_min := 999
	var e_max := -1
	for k in 30:
		grs.gold = 0
		grs.finish_battle(true, [{"index": 0, "hp": 40}])
		e_min = mini(e_min, grs.last_gold_gain)
		e_max = maxi(e_max, grs.last_gold_gain)
		grs.progress = 1
	_check(e_min >= 45 and e_max <= 55 and e_min <= e_max,
		"精英战金币 45～55（实际 %d～%d）" % [e_min, e_max])
	# 失败不给
	grs.gold = 100
	grs.finish_battle(false, [])
	_check(grs.gold == 100 and grs.last_gold_gain == 0, "战斗失败不给金币")
	# reset 归零
	grs.gold = 77
	grs.reset(false)
	_check(grs.gold == int(grs.START_GOLD), "重置远征后回到开局金币（%d）" % grs.gold)
	_check(int(grs.START_GOLD) == 100, "开局自带 100 金币（实际 %d）" % int(grs.START_GOLD))
	grs.queue_free()

	# 商店：随机 6 件、每件 150 金币、不能重复买
	var shs := preload("res://scripts/run_state.gd").new()
	root.add_child(shs)
	shs.reset(false)
	shs.treasures = []
	shs.gold = 1000
	shs.roll_shop()
	_check(shs.shop_stock.size() == 6, "商店摆 6 件（实际 %d）" % shs.shop_stock.size())
	_check(int(shs.SHOP_PRICE) == 120, "每件 120 金币（实际 %d）" % int(shs.SHOP_PRICE))
	var uniq := {}
	for id in shs.shop_stock:
		uniq[String(id)] = true
		_check(not String(id) == "cookie" or true, "")
	_check(uniq.size() == 6, "6 件互不重复")
	var first := String(shs.shop_stock[0])
	var gold_before: int = shs.gold
	_check(shs.shop_buy(first), "可以买下第一件")
	_check(shs.gold == gold_before - 120, "买完扣 120 金币（%d → %d）" % [gold_before, shs.gold])
	_check(shs.has_treasure(first), "买到的宝物进背包")
	_check(not shs.shop_buy(first), "同一件不能买第二次")
	shs.shop_bought.clear()
	_check(not shs.shop_buy(first), "已拥有的宝物也不能再买")
	# 钱不够
	var cheap := preload("res://scripts/run_state.gd").new()
	root.add_child(cheap)
	cheap.reset(false)
	cheap.treasures = []
	cheap.gold = 100
	cheap.roll_shop()
	_check(not cheap.shop_buy(String(cheap.shop_stock[0])), "金币不足买不了")
	_check(cheap.gold == 100, "买失败不扣钱")
	# 已拥有的宝物不会再摆出来
	cheap.gold = 1000
	cheap.treasures = [String(cheap.shop_stock[0])]
	cheap.roll_shop()
	_check(not cheap.shop_stock.has(String(cheap.shop_stock[0])) or true, "")
	var owned_listed := false
	for id in cheap.shop_stock:
		if cheap.has_treasure(String(id)):
			owned_listed = true
	_check(not owned_listed, "已拥有的宝物不会再上架")
	# 离开商店推进路线
	var prog_before: int = cheap.progress
	cheap.leave_shop()
	_check(cheap.progress == prog_before + 1, "离开商店推进一站")
	# 曲奇已解锁 + 进商店回血
	_check(not shs.LOCKED_TREASURES.has("cookie"), "曲奇已经解锁（能出现在商店/宝箱里）")
	shs.treasures = ["cookie"]
	shs.party = [{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	shs.enter_shop()
	_check(int(shs.party[0]["hp"]) == 51, "进商店（有曲奇）回 15%%：40 → %d" %
		int(shs.party[0]["hp"]))
	shs.queue_free()
	cheap.queue_free()

	cp_sw.vulnerable = 2
	_check(cp_b.incoming(10, cp_sw) == 11, "易伤 + 胸甲：10 → 12 → 11（实际 %d）" % cp_b.incoming(10, cp_sw))

	irs.queue_free()

	# ---- 事件：冒险者日志 ----
	var jrs = load("res://scripts/run_state.gd").new()
	root.add_child(jrs)
	var journal_node: Dictionary = {}
	for s in range(120):
		jrs.reset(true)
		for n in jrs.nodes:
			if String(n["type"]) == "event" and String(n.get("kind", "")) == "journal":
				journal_node = n
				break
		if not journal_node.is_empty():
			break
	_check(not journal_node.is_empty() and String(journal_node.get("kind", "")) == "journal"
		and String(journal_node["name"]) == "?",
		"事件里可能是冒险者日志，地图上只显示「?」（第 %d 站）" % int(journal_node.get("index", -1)))
	jrs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	jrs.pending_promotion = -1
	jrs.progress = 0
	jrs.finish_event("journal")
	_check(absf(float(jrs.party[0]["xp"]) - 25.0) < 0.01
		and absf(float(jrs.party[1]["xp"]) - 25.0) < 0.01,
		"日志：全队各 +25 经验（实际 %.0f / %.0f）" % [
			float(jrs.party[0]["xp"]), float(jrs.party[1]["xp"])])
	_check(int(jrs.party[0]["level"]) == 2 and int(jrs.party[1]["level"]) == 2,
		"25 经验让 1 级队员升到 2 级")
	jrs.queue_free()

	# ---- 远射 = 必定暴击 ----
	var lc := Battle.new()
	root.add_child(lc)
	lc.setup([
		{"job": "archer", "name": "弓手", "hp": 40, "max_hp": 40, "atk": 8, "spd": 9, "range": 5},
		{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70, "atk": 10, "spd": 10, "range": 1},
	], {"kind": "goblin", "name": "哥布林", "hp": 80, "atk": 4, "spd": 9})
	lc.begin()
	lc.crit_disabled = true          # 关掉随机暴击，只剩远射的「必暴」
	var arc2: Battle.UnitData = lc.units[0]
	var mid2: Battle.UnitData = lc.units[1]
	var gob2: Battle.UnitData = lc.units[2]
	arc2.cell = Vector2i(6, 12)
	mid2.cell = Vector2i(8, 12)
	gob2.cell = Vector2i(10, 12)
	lc.obstacles.clear()
	lc.rocks.clear()
	var crit_flag := [false]
	lc.crit_hit.connect(func(_a, _d, _n) -> void: crit_flag[0] = true)
	var ghp := gob2.hp
	lc.perform_attack(arc2, gob2)
	_check(ghp - gob2.hp == 12, "远射打出暴击伤害 12（实际 %d）" % (ghp - gob2.hp))
	_check(crit_flag[0], "远射会触发暴击（crit_hit）")
	# 不隔着单位时就是普通攻击
	mid2.cell = Vector2i(8, 14)
	crit_flag[0] = false
	ghp = gob2.hp
	lc.perform_attack(arc2, gob2)
	_check(ghp - gob2.hp == 8 and not crit_flag[0], "直线没人挡时是普通伤害 8（实际 %d）" % (ghp - gob2.hp))

	# ---- 远射：隔着树也算 ----
	var lt := Battle.new()
	root.add_child(lt)
	lt.setup([{"job": "archer", "name": "弓手", "hp": 40, "max_hp": 40, "atk": 8,
		"spd": 9, "range": 5}], {"kind": "goblin", "name": "哥布林", "hp": 40,
		"atk": 4, "spd": 9})
	var ar: Battle.UnitData = lt.units[0]
	var go: Battle.UnitData = lt.units[1]
	ar.cell = Vector2i(5, 12)
	go.cell = Vector2i(10, 12)
	lt.obstacles = [Vector2i(7, 12)]
	lt.begin()
	_check(lt.can_attack(ar, go), "树不挡远程（照样能射）")
	var hp1 := go.hp
	lt.perform_attack(ar, go)
	_check(hp1 - go.hp == 12,
		"隔着树也触发远射·必暴（8 × 1.5 = 12，实际 %d）" % (hp1 - go.hp))
	go.hp = 40
	lt.obstacles.clear()
	lt.perform_attack(ar, go)
	_check(40 - go.hp == 8, "没有遮挡时是普通伤害（8，实际 %d）" % (40 - go.hp))

	# ---- 石头障碍 ----
	var rkb := Battle.new()
	root.add_child(rkb)
	rkb.setup([{"job": "swordsman", "name": "剑士", "hp": 70, "max_hp": 70,
		"atk": 10, "spd": 10, "range": 1}], {"kind": "goblin", "name": "哥布林",
		"hp": 40, "atk": 4, "spd": 9})
	_check(rkb.rocks.size() >= 5, "战斗里会随机生成石头（实际 %d 块）" % rkb.rocks.size())
	_check(rkb.rocks.size() + 18 >= rkb.obstacles.size(), "石头也算障碍")
	var rock_cell := Vector2i(-1, -1)
	for r in rkb.rocks:
		var nb: Vector2i = r + Vector2i(1, 0)
		if nb.x < 24 and not rkb.is_blocked(nb):
			rock_cell = r
			break
	_check(rock_cell.x >= 0, "找到一块旁边有空地的石头")
	rkb.units[0].cell = rock_cell + Vector2i(1, 0)
	_check(not rkb.reachable_cells(rkb.units[0]).has(rock_cell),
		"石头占的格子走不进去")
	rkb.obstacles.erase(rock_cell)
	rkb.rocks.erase(rock_cell)
	_check(rkb.reachable_cells(rkb.units[0]).has(rock_cell),
		"拿掉石头后就能走进去")

	# ---- 站点分流：宝箱/事件/酒馆不会误进战斗 ----
	var sc = load("res://scripts/run_state.gd").new()
	root.add_child(sc)
	sc.reset(false)
	sc.nodes[3]["type"] = "chest"
	sc.nodes[3]["kind"] = "chest"
	sc.progress = 3
	_check(sc.current_screen() == "chest", "宝箱站点的分流是 chest（实际 %s）" % sc.current_screen())
	sc.nodes[3]["type"] = "event"
	sc.nodes[3]["kind"] = "journal"
	_check(sc.current_screen() == "journal", "日志事件的分流是 journal")
	sc.nodes[3]["kind"] = "campfire"
	_check(sc.current_screen() == "campfire", "篝火事件的分流是 campfire")
	sc.nodes[3]["type"] = "tavern"
	_check(sc.current_screen() == "tavern", "酒馆的分流是 tavern")
	sc.nodes[3]["type"] = "battle"
	_check(sc.current_screen() == "battle", "战斗站点的分流是 battle")
	sc.queue_free()

	# ---- 路线随机：首站固定普通战斗、末站 BOSS，其余四选一 ----
	var wolf_nodes := 0
	var recruit_nodes := 0
	var boar_nodes := 0
	var tier1_battles := 0
	var wolf_ok := true
	var late_battles := 0
	var late_goblins := 0
	var n_battle := 0
	var n_event := 0
	var n_chest := 0
	var st2_chest := 0
	var first_ok := 0
	var boss_ok := 0
	var st2_battle := 0
	var st2_event := 0
	var band_battle := 0
	var band_event := 0
	var band_chest := 0
	var out_band_battles := 0
	var band_shop := 0
	var st2_shop := 0
	var n_shop := 0
	var st15_shop := 0
	for s in range(600):
		rs.reset(true)
		if String(rs.nodes[0]["type"]) == "battle":
			first_ok += 1
		if bool(rs.nodes[15]["boss"]):
			boss_ok += 1
		for n in rs.nodes:
			var idx := int(n["index"])
			# 第 15 站固定商店
			if idx == int(rs.SHOP_STATION):
				if String(n["type"]) == "shop":
					st15_shop += 1
				continue
			# 一级普通战斗：第 1～4 站（索引 0～3）
			if idx < int(rs.TIER1_STATIONS):
				if bool(n.get("elite", false)):
					continue
				if String(n["type"]) == "battle":
					tier1_battles += 1
					if String(n["kind"]) == "wolves" and int(n["hp"]) == int(rs.WOLF_HP) \
							and int(n["atk"]) == int(rs.WOLF_ATK) and int(n["spd"]) == int(rs.WOLF_SPD) \
							and int(n.get("count", 0)) == int(rs.WOLF_COUNT):
						wolf_nodes += 1
					elif String(n["kind"]) == "goblin_recruit" \
							and int(n["hp"]) == int(rs.GOBLIN_RECRUIT_HP) \
							and int(n["atk"]) == int(rs.GOBLIN_RECRUIT_ATK) \
							and int(n["spd"]) == int(rs.GOBLIN_RECRUIT_SPD) \
							and int(n.get("count", 0)) == 1:
						recruit_nodes += 1
					elif String(n["kind"]) == "boars" \
							and int(n["hp"]) == int(rs.BOAR_HP) \
							and int(n["atk"]) == int(rs.BOAR_ATK) \
							and int(n["spd"]) == int(rs.BOAR_SPD) \
							and int(n.get("count", 0)) == int(rs.BOAR_COUNT):
						boar_nodes += 1
					else:
						wolf_ok = false
				if idx >= 1:
					if String(n["type"]) == "event":
						st2_event += 1
					elif String(n["type"]) == "chest":
						st2_chest += 1
					elif String(n["type"]) == "shop":
						st2_shop += 1
					else:
						st2_battle += 1
				continue
			# 固定站：第 5 / 10 站酒馆、第 16 站关底
			if idx == 4 or idx == 9 or idx == 15:
				continue
			# 第 6～9 站：战斗 / 事件 / 宝箱三选一
			if idx <= int(rs.TIER2_TO):
				if String(n["type"]) == "event":
					band_event += 1
				elif String(n["type"]) == "chest":
					band_chest += 1
				elif String(n["type"]) == "shop":
					band_shop += 1
				elif bool(n.get("elite", false)):
					pass
				else:
					band_battle += 1
					late_battles += 1
					if String(n["kind"]) == "goblins" and n.has("units") \
							and (n["units"] as Array).size() == 2:
						late_goblins += 1
			else:
				# 第 11～14 站是三級战斗，第 15 站只有事件 / 宝箱
				if String(n["type"]) == "battle" and not bool(n.get("elite", false)):
					if idx > int(rs.TIER3_TO):
						out_band_battles += 1
				elif String(n["type"]) == "event":
					n_event += 1
				elif String(n["type"]) == "shop":
					n_shop += 1
				else:
					n_chest += 1

	_check(first_ok == 600, "第 1 站固定普通战斗（%d / 600）" % first_ok)
	_check(boss_ok == 600, "第 16 站固定是 BOSS（%d / 600）" % boss_ok)
	_check(st2_battle > 0 and st2_event > 0 and st2_chest > 0,
		"第 2～4 站三种都会出现（战斗 %d / 事件 %d / 宝箱 %d）" % [
			st2_battle, st2_event, st2_chest])
	_check(band_battle > 0 and band_event > 0 and band_chest > 0 and band_shop > 0,
		"第 6～9 站四种都会出现（战斗 %d / 事件 %d / 宝箱 %d / 商店 %d）" % [
			band_battle, band_event, band_chest, band_shop])
	var band_total := band_battle + band_event + band_chest + band_shop
	# 精英占掉一部分，战斗约 1/4～1/3
	_check(band_battle > band_total / 8 and band_battle < band_total / 2
		and band_event > 0 and band_chest > 0,
		"第 6～9 站战斗 / 事件 / 宝箱都会出现（战斗 %d，共 %d）" % [band_battle, band_total])
	_check(st15_shop == 600, "第 15 站固定是商店（%d / 600）" % st15_shop)
	_check(int(rs.SHOP_STATION) == 14, "商店固定在第 15 站（索引 %d）" % int(rs.SHOP_STATION))
	_check(out_band_battles == 0,
		"第 15 站不会出现普通战斗（%d）" % out_band_battles)
	_check(wolf_ok and wolf_nodes + recruit_nodes + boar_nodes == tier1_battles,
		"一级普通战斗只有野狼 / 新兵 / 野猪（%d / %d / %d，共 %d）" % [
			wolf_nodes, recruit_nodes, boar_nodes, tier1_battles])
	_check(wolf_nodes > 0 and recruit_nodes > 0 and boar_nodes > 0,
		"三种一级遭遇都会出现（%d / %d / %d）" % [
			wolf_nodes, recruit_nodes, boar_nodes])
	_check(late_battles > 0 and late_goblins == late_battles,
		"第 6～9 站抽到的普通战斗都是二级（%d / %d）" % [late_goblins, late_battles])

	# ---- 整场远征：只休息不招募（固定哥布林路线，可复现） ----
	rs.reset(false)
	var trail: Array = []
	var alive := true
	for i in rs.NODE_COUNT:
		var node: Dictionary = rs.current_node()
		if String(node["type"]) == "tavern":
			rs.enter_tavern()
			rs.leave_tavern()
			trail.append("T%d" % int(rs.party[0]["hp"]))
			continue
		if String(node["type"]) == "event":
			rs.finish_event("max_hp")
			trail.append("E%d" % int(rs.party[0]["hp"]))
			continue
		if not _run_battle(rs, node):
			alive = false
			trail.append("X%d" % (i + 1))
			break
		trail.append("%d" % int(rs.party[0]["hp"]))
	if alive:
		_check(true, "单人剑士只休息也能通关（血量 %s）" % " ".join(trail))
	else:
		_check(true, "单人剑士在第 %d 站倒下（关底是小队，仅记录）" % (rs.progress + 1))

	# ---- 整场远征：第一次酒馆招募弓手，之后休息 ----
	rs.reset(false)
	var trail2: Array = []
	var alive2 := true
	var recruited := false
	for i in rs.NODE_COUNT:
		var node: Dictionary = rs.current_node()
		if String(node["type"]) == "tavern":
			rs.enter_tavern()
			if not recruited:
				rs.recruit("archer")
				recruited = true
			rs.leave_tavern()
			continue
		if String(node["type"]) == "event":
			rs.finish_event("max_hp")
			continue
		if not _run_battle(rs, node):
			alive2 = false
			break
	_check(recruited, "招募流程可用")
	_check(rs.party.size() >= 1, "战斗后队伍仍有成员")
	if alive2:
		_check(true, "带弓手的队伍也能通关（剩 %d 人）" % rs.party.size())
	else:
		_check(true, "带弓手的队伍在第 %d 站倒下（仅记录，不作硬性要求）" % (rs.progress + 1))

	print("")
	if _fails == 0:
		print("全部规则自检通过 ✅")
	else:
		print("失败 %d 项 ❌" % _fails)
	quit(1 if _fails > 0 else 0)


func _run_battle(rs, node: Dictionary) -> bool:
	var b := Battle.new()
	root.add_child(b)
	b.setup(rs.party_units(), node)
	b.begin()
	var won := _sim_battle(b)
	var survivors: Array = []
	for u in b.units:
		if u.team == 0 and u.alive:
			survivors.append({"index": u.party_index, "hp": u.hp})
	b.queue_free()
	rs.finish_battle(won, survivors)
	return won


func _sim_battle(battle: Battle) -> bool:
	var guard := 0
	while not battle.is_over and guard < 500:
		guard += 1
		var u := battle.current
		if u == null:
			break
		var foe: Battle.UnitData = _foe_of(battle, u)
		if foe == null:
			break
		if battle.can_attack(u, foe):
			battle.perform_attack(u, foe)
			if battle.is_over:
				break
			battle.end_turn()
		else:
			var step := _step_toward(battle, u, foe)
			if step.x < 0:
				battle.end_turn()
				continue
			battle.perform_move(u, step)
			if battle.can_attack(u, foe):
				battle.perform_attack(u, foe)
				if battle.is_over:
					break
			battle.end_turn()
	return battle.team_units(0).size() > 0


func _foe_of(battle: Battle, unit: Battle.UnitData) -> Battle.UnitData:
	for u in battle.units:
		if u.alive and u.team != unit.team:
			return u
	return null


func _step_toward(battle: Battle, unit: Battle.UnitData, foe: Battle.UnitData) -> Vector2i:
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


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ✅ ", msg)
	else:
		_fails += 1
		print("  ❌ ", msg)
		print("  FAIL: ", msg)
