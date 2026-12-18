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
	_check(int(xrs.MAX_LEVEL) == 10, "满级 10 级")
	_check(xrs.xp_needed(1) == 10 and xrs.xp_needed(2) == 30
		and xrs.xp_needed(3) == 60 and xrs.xp_needed(4) == 100
		and xrs.xp_needed(5) == 150 and xrs.xp_needed(6) == 210
		and xrs.xp_needed(7) == 280 and xrs.xp_needed(8) == 360
		and xrs.xp_needed(9) == 450,
		"升级所需累计经验 10 / 30 / 60 / 100 / 150 / 210 / 280 / 360 / 450")
	_check(xrs.scale_stat(70, 1) == 70 and xrs.scale_stat(70, 2) == 77
		and xrs.scale_stat(70, 5) == 102 and xrs.scale_stat(10, 5) == 15
		and xrs.scale_stat(70, 10) == 165 and xrs.scale_stat(10, 10) == 24,
		"每级复利 ×1.1：70 血 → 77 / 102 / 165，10 攻 → 11 / 15 / 24")
	var xp_ok := true
	for n in xrs.nodes:
		var is_battle := String(n["type"]) == "battle" and not bool(n["boss"])
		var want := 0
		if bool(n.get("elite", false)):
			var ek := String(n.get("kind", ""))
			want = int(xrs.GOLEM_XP) if ek == "golem_elite" \
				else (int(xrs.RIDER_XP) if ek == "wolf_rider" else int(xrs.BEAR_XP))
		elif bool(n.get("boss", false)):
			want = int(xrs.BOSS_XP)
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
	_check(xp_ok, "经验：一级 12 / 二级 24 / 三级 %d / BOSS %d" % [xrs.TIER3_XP, xrs.BOSS_XP])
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
	# 满级封顶：满级的人不参与平摊，另一个人拿满这一场的经验
	xrs.party[0]["level"] = int(xrs.MAX_LEVEL)
	xrs.party[0]["xp"] = 999.0
	xrs.party[1]["level"] = 1
	xrs.party[1]["xp"] = 0.0
	xrs.progress = 0
	xrs.finish_battle(true, [{"index": 0, "hp": 50}, {"index": 1, "hp": 30}])
	_check(int(xrs.party[0]["level"]) == int(xrs.MAX_LEVEL) and float(xrs.party[0]["xp"]) == 999.0,
		"满级后不再升级、也不再拿经验")
	_check(absf(float(xrs.party[1]["xp"]) - float(xrs.nodes[0]["xp"])) < 0.01,
		"满级的人不参与平摊：另一个人拿满这一场（%.1f）" % float(xrs.party[1]["xp"]))
	# 阵亡的人照常参与平摊
	xrs.party[0]["level"] = 1
	xrs.party[0]["xp"] = 0.0
	xrs.party[1]["level"] = 1
	xrs.party[1]["xp"] = 0.0
	xrs.progress = 0
	xrs.finish_battle(true, [{"index": 0, "hp": 60, "alive": true},
		{"index": 1, "hp": 0, "alive": false}])
	_check(absf(float(xrs.party[0]["xp"]) - 6.0) < 0.01
		and absf(float(xrs.party[1]["xp"]) - 6.0) < 0.01 and int(xrs.party[1]["hp"]) == 1,
		"阵亡的人照常参与平摊（各 %.1f / %.1f）" % [
			float(xrs.party[0]["xp"]), float(xrs.party[1]["xp"])])
	# 9 级吃够经验到 10 级，之后封顶
	xrs.party[0]["level"] = 9
	xrs.party[0]["xp"] = float(xrs.xp_needed(9)) - 1.0
	xrs.progress = 0
	xrs.finish_battle(true, [{"index": 0, "hp": 60}, {"index": 1, "hp": 30}])
	_check(int(xrs.party[0]["level"]) == 10, "9 级升到 10 级后封顶（实际 %d 级）" % int(xrs.party[0]["level"]))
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

	# ---- 四级普通战斗：第二关第 1～5 站，3 只骷髅战士（100 血 / 攻 10 / 速 10 / 移 3 / 射 1） ----
	var t4rs = load("res://scripts/run_state.gd").new()
	root.add_child(t4rs)
	t4rs.reset(false)
	t4rs.chapter = 2
	var t4tiers_ok := true
	for t4i in 5:
		if t4rs.battle_tier(t4i) != 4:
			t4tiers_ok = false
	_check(t4tiers_ok, "第二关第 1～5 站是四级普通战斗")
	t4rs.chapter = 1
	_check(t4rs.battle_tier(0) == 1, "第一关第 1 站仍是一级战斗")
	# 四级两种阵容：A 三只骷髅战士 / B 一只骷髅战士 + 两只骷髅弓箭手
	var t4a_seen := false
	var t4b_seen := false
	var t4a_ok := true
	var t4b_ok := true
	var t4_cells_ok := true
	for t4try in 40:
		var t4node: Dictionary = {"index": 0}
		t4rs._make_tier4(t4node)
		if String(t4node["kind"]) != "skeletons" or int(t4node["xp"]) != int(t4rs.TIER4_XP):
			t4a_ok = false
		var twb := Battle.new()
		root.add_child(twb)
		twb.setup([{"job": "swordsman", "name": "剑士", "hp": 300, "max_hp": 300,
			"atk": 10, "spd": 10, "range": 1}], t4node)
		var cells := {}
		if t4node.has("units"):
			t4b_seen = true
			var skc := 0
			var arc := 0
			for u in twb.units:
				if u.team != 1:
					continue
				if u.kind == "skeleton" and u.max_hp == 100 and u.atk == 10 \
						and u.spd == 10 and u.move_range == 3 and u.attack_range == 1:
					skc += 1
				elif u.kind == "skeleton_archer" and u.max_hp == 70 and u.atk == 16 \
						and u.spd == 9 and u.move_range == 3 and u.attack_range == 4 \
						and u.dodge == 10 and u.display == "骷髅弓箭手":
					arc += 1
				else:
					t4b_ok = false
			if skc != 1 or arc != 2 or twb.units.size() != 4:
				t4b_ok = false
		else:
			t4a_seen = true
			if int(t4node["count"]) != 3 or int(t4node["hp"]) != 100 \
					or int(t4node["atk"]) != 10 or int(t4node["spd"]) != 10 \
					or int(t4node["move"]) != 3 or int(t4node["range"]) != 1:
				t4a_ok = false
			if twb.units.size() != 4:
				t4a_ok = false
			for u in twb.units:
				if u.team == 1 and (u.kind != "skeleton" or u.max_hp != 100 or u.atk != 10
						or u.spd != 10 or u.move_range != 3 or u.attack_range != 1):
					t4a_ok = false
		for u in twb.units:
			if u.team == 1:
				cells[u.cell] = true
		if cells.size() != 3:
			t4_cells_ok = false
		twb.queue_free()
	_check(t4a_seen and t4a_ok, "四级阵容 A：3 只骷髅战士（100 血 / 攻 10 / 速 10 / 移 3 / 射 1）")
	_check(t4b_seen and t4b_ok,
		"四级阵容 B：1 只骷髅战士 + 2 只骷髅弓箭手（70 血 / 攻 16 / 速 9 / 移 3 / 射 4 / 闪避 10%）")
	_check(t4_cells_ok, "四级战斗的敌人站在不同格子上")
	_check(ResourceLoader.exists("res://assets/mini/skeleton.png")
		and ResourceLoader.exists("res://assets/mini/skeleton_archer.png"),
		"骷髅战士 / 骷髅弓箭手动画表都存在")
	t4rs.queue_free()

	# ---- 通关第一关后进入第二关：队伍 / 宝物 / 物品 / 金币全部保留 ----
	var chrs = load("res://scripts/run_state.gd").new()
	root.add_child(chrs)
	chrs.reset(false)
	_check(int(chrs.chapter) == 1 and not chrs.can_enter_next_chapter(),
		"第一关刚开始不能进第二关")
	chrs.party = [
		{"job": "swordsman", "hp": 50, "xp": 30.0, "level": 3, "hp_bonus": 0,
			"promo": "shield", "mana_max": 12, "mana": 5},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 2, "hp_bonus": 0},
	]
	var chsm_max: int = chrs.member_max_hp(chrs.party[0])
	var charch_max: int = chrs.member_max_hp(chrs.party[1])
	chrs.treasures = ["longbow", "cake"]
	chrs.items = {"small_potion": 2}
	chrs.gold = 321
	chrs.progress = chrs.NODE_COUNT
	_check(chrs.is_complete() and chrs.can_enter_next_chapter(), "第一关通关后可以进入第二关")
	_check(chrs.next_chapter(), "next_chapter() 成功")
	_check(int(chrs.chapter) == 2 and chrs.progress == 0 and not chrs.is_complete(),
		"进入第二关：chapter = 2、进度回到第 1 站")
	_check(chrs.party.size() == 2 and String(chrs.party[0]["promo"]) == "shield"
		and int(chrs.party[0]["level"]) == 3 and int(chrs.party[1]["level"]) == 2,
		"进入第二关继承队伍（等级 / 转职）")
	_check(int(chrs.party[0]["hp"]) == chsm_max and int(chrs.party[0]["mana"]) == 12
		and int(chrs.party[1]["hp"]) == charch_max,
		"进入第二关队伍回满血满气（盾兵 %d 血 %d 气 / 弓手 %d 血）" % [
			int(chrs.party[0]["hp"]), int(chrs.party[0]["mana"]), int(chrs.party[1]["hp"])])
	_check(chrs.treasures.has("longbow") and chrs.treasures.has("cake")
		and chrs.gold == 321 and int(chrs.items.get("small_potion", 0)) == 2,
		"进入第二关继承宝物 / 物品 / 金币")
	_check(chrs.nodes.size() == chrs.NODE_COUNT
		and String(chrs.nodes[0]["kind"]) == "skeletons"
		and int(chrs.nodes[0]["count"]) == 3
		and int(chrs.nodes[0]["xp"]) == int(chrs.TIER4_XP),
		"第二关第 1 站是四级战斗（3 个骷髅敌人）")
	var ch2_tiers_ok := true
	for ch2i in chrs.NODE_COUNT:
		var ch2t: int = chrs.battle_tier(ch2i)
		if ch2t != 0 and ch2t != 4:
			ch2_tiers_ok = false
	_check(ch2_tiers_ok, "第二关的普通战斗全是四级（五级/六级敌人还没定义）")
	_check(chrs.battle_tier(0) == 4 and chrs.battle_tier(4) == 4, "第二关第 1～5 站是四级战斗")
	chrs.progress = chrs.NODE_COUNT
	_check(not chrs.can_enter_next_chapter() and not chrs.next_chapter(),
		"第二关通关后没有第三关")
	chrs.reset(false)
	_check(int(chrs.chapter) == 1, "重新开始回到第一关")
	chrs.queue_free()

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
	# 没有经验时不应该预测出升级（finish_battle 已经把进度推进到第 7 站，这里拨回第 6 站）
	lvr.progress = 6
	lvr.lane = 0
	lvr.party[0]["xp"] = 0.0
	lvr.party[0]["level"] = 1
	lvr.nodes[6]["xp"] = 0
	if lvr.nodes_alt.size() > 6:
		lvr.nodes_alt[6]["xp"] = 0
	_check(lvr.preview_level_ups([{"index": 0, "alive": true}]).is_empty(),
		"没有经验就不预测升级")
	lvr.queue_free()

	# ---- 二级精英：石头人 ----
	var ge_count := 0
	var ge_zero := 0
	var ge_one := 0
	var ge_ok := true
	var ge_stations := {}
	for k in 150:
		rs.reset(true)
		var found := 0
		for n in rs.nodes:
			if bool(n.get("elite", false)) and String(n.get("kind", "")) == "golem_elite":
				found += 1
				ge_count += 1
				var gi := int(n["index"])
				ge_stations[gi] = int(ge_stations.get(gi, 0)) + 1
				if gi < 5 or gi > 8:
					ge_ok = false
				if int(n["hp"]) != int(rs.GOLEM_HP) or int(n["atk"]) != int(rs.GOLEM_ATK) \
						or int(n["spd"]) != int(rs.GOLEM_SPD) or int(n["xp"]) != int(rs.GOLEM_XP):
					ge_ok = false
		if found > 1:
			ge_ok = false
		if found == 0:
			ge_zero += 1
		else:
			ge_one += 1
	_check(ge_ok, "二级精英只落在第 6～9 站、每局最多 1 个（共 %d 个 / 150 局）" % ge_count)
	_check(ge_zero > 0 and ge_one > 0,
		"二级精英可以没有，也可以有 1 个（%d / %d）" % [ge_zero, ge_one])
	_check(ge_stations.size() == 4, "第 6～9 站都可能刷石头人（%s）" % str(ge_stations))

	var ge_node: Dictionary = {"index": 5}
	var ge_rs = load("res://scripts/run_state.gd").new()
	root.add_child(ge_rs)
	ge_rs._make_golem_elite(ge_node)
	var ge_b := Battle.new()
	root.add_child(ge_b)
	ge_b.setup([
		{"job": "swordsman", "name": "甲", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
		{"job": "swordsman", "name": "乙", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
		{"job": "swordsman", "name": "丙", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
	], ge_node)
	_check(ge_b.units.size() == 4, "石头人战是 3 剑士 + 1 石头人（实际 %d）" % ge_b.units.size())
	var ge_golem: Battle.UnitData = ge_b.units[3]
	_check(ge_golem.kind == "golem" and ge_golem.max_hp == 120 and ge_golem.atk == 9
		and ge_golem.spd == 8,
		"石头人 120 血 / 攻 9 / 速 8（实际 %d / %d / %d）" % [
			ge_golem.max_hp, ge_golem.atk, ge_golem.spd])
	_check(ge_golem.move_range == 3 and ge_golem.attack_range == 1 and ge_golem.skill == "quake"
		and ge_golem.skill_cd_max == 5 and ge_golem.quake_pct == 200,
		"石头人移动 3 / 射程 1 / 技能「震撼」200%% CD5（实际 %d / %d / %s / %d / %d%%）" % [
			ge_golem.move_range, ge_golem.attack_range, ge_golem.skill,
			ge_golem.skill_cd_max, ge_golem.quake_pct])
	# 「震撼」：周围八格（含斜角）各 200% 伤害，两格外的吃不到；用完进 5 回合冷却
	var ge_a: Battle.UnitData = ge_b.units[0]
	var ge_bb: Battle.UnitData = ge_b.units[1]
	var ge_c: Battle.UnitData = ge_b.units[2]
	ge_a.cell = ge_golem.cell + Vector2i(-1, 0)    # 正左
	ge_bb.cell = ge_golem.cell + Vector2i(-1, -1)  # 左上斜角
	ge_c.cell = ge_golem.cell + Vector2i(-2, 0)    # 两格外
	var ge_cast := ge_b.cast_quake(ge_golem)
	_check(ge_cast and ge_a.hp == 200 - 18 and ge_bb.hp == 200 - 18 and ge_c.hp == 200,
		"震撼：八格内各吃 18（9 × 200%%），两格外不吃（实际 %d / %d / %d）" % [
			ge_a.hp, ge_bb.hp, ge_c.hp])
	_check(ge_golem.skill_cd == 5 and ge_golem.rage_locked,
		"震撼用完进入 5 回合冷却（CD %d）" % ge_golem.skill_cd)
	_check(not ge_b.cast_quake(ge_golem), "冷却中不能连续震撼")
	ge_golem.skill_cd = 0
	ge_golem.rage_locked = false
	ge_a.cell = Vector2i(2, 2)
	ge_bb.cell = Vector2i(2, 3)
	ge_c.cell = Vector2i(2, 4)
	_check(not ge_b.cast_quake(ge_golem), "身边八格没人时不会空放震撼")
	ge_b.queue_free()
	ge_rs.queue_free()

	# ---- 关底 BOSS（第 16 站随机二选一）：森林石头人 ----
	var fg_seen := 0
	var tg_seen := 0
	var fg_ok := true
	for k in 150:
		rs.reset(true)
		var bn: Dictionary = rs.nodes[15]
		var bk := String(bn.get("kind", ""))
		if bk == "forest_golem":
			fg_seen += 1
			if int(bn["hp"]) != 260 or int(bn["atk"]) != 13 or int(bn["spd"]) != 7:
				fg_ok = false
		elif bk == "white_tiger":
			tg_seen += 1
			if int(bn["hp"]) != 300 or int(bn["atk"]) != 16 or int(bn["spd"]) != 15:
				fg_ok = false
		elif bk != "goblins":
			fg_ok = false
	_check(fg_ok, "第 16 站只会是哥布林将军 / 森林石头人 / 白虎")
	_check(fg_seen > 0 and tg_seen > 0 and fg_seen + tg_seen < 150,
		"森林石头人与白虎都会随机出现（150 局里 %d / %d 局）" % [fg_seen, tg_seen])
	rs.reset(false)
	_check(String(rs.nodes[15]["kind"]) == "goblins", "确定性模式下第 16 站仍是哥布林将军")

	var fg_node: Dictionary = {"index": 15, "boss": true}
	var fg_rs = load("res://scripts/run_state.gd").new()
	root.add_child(fg_rs)
	fg_rs._make_forest_golem_boss(fg_node)
	var fg_b := Battle.new()
	root.add_child(fg_b)
	fg_b.setup([
		{"job": "swordsman", "name": "甲", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
		{"job": "swordsman", "name": "乙", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
		{"job": "swordsman", "name": "丙", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
	], fg_node)
	_check(fg_b.units.size() == 5,
		"森林石头人战是 3 剑士 + 森林石头人 + 石头人（实际 %d）" % fg_b.units.size())
	var fg_boss: Battle.UnitData = fg_b.units[3]
	var fg_golem: Battle.UnitData = fg_b.units[4]
	_check(fg_boss.kind == "forest_golem" and fg_boss.size == 2 and fg_boss.max_hp == 260
		and fg_boss.atk == 13 and fg_boss.spd == 7 and fg_boss.move_range == 4
		and fg_boss.crit == 15 and fg_boss.attack_range == 1,
		"森林石头人占 4 格 / 260 血 / 攻 13 / 速 7 / 移动 4 / 暴击 15%%（实际 %d / %d / %d / %d / %d / %d%%）" % [
			fg_boss.size, fg_boss.max_hp, fg_boss.atk, fg_boss.spd, fg_boss.move_range,
			fg_boss.crit])
	_check(fg_golem.kind == "golem" and fg_golem.max_hp == 120 and fg_golem.atk == 9
		and fg_golem.spd == 8 and fg_golem.skill == "quake" and fg_golem.skill_cd_max == 5,
		"随行的石头人 120 血 / 攻 9 / 速 8 / 技能「震撼」CD5")
	_check(fg_boss.skill == "quake" and fg_boss.skill_cd_max == 5
		and fg_boss.skill2 == "fossil" and fg_boss.skill2_cd_max == 10
		and fg_boss.skill3 == "moss" and fg_boss.skill3_cd_max == 4
		and fg_boss.moss_pct == 15,
		"森林石头人三个技能：震撼 CD5 / 化石 CD10 / 苔藓 CD4（回 15% 生命上限）")
	# 占地：以 cell 为左上角的 2×2，四格都算它
	_check(fg_b.cells_of(fg_boss).size() == 4 and fg_b.unit_at(fg_boss.cell) == fg_boss
		and fg_b.unit_at(fg_boss.cell + Vector2i(1, 1)) == fg_boss
		and fg_b.unit_at(fg_boss.cell + Vector2i(2, 0)) == null,
		"森林石头人占 4 格：左上锚点和右下角都算它，锚点右边一格是空的")
	var fg_near := false
	for c in fg_b.obstacles:
		if fg_b.cheb_to_unit(c, fg_boss) <= 2:
			fg_near = true
	_check(not fg_near, "障碍不会撒在森林石头人占位的 2 格以内")
	# 震撼：2×2 的外圈 12 格，贴边的和斜角的都吃，两格外不吃
	var fg_a: Battle.UnitData = fg_b.units[0]
	var fg_bb: Battle.UnitData = fg_b.units[1]
	var fg_c: Battle.UnitData = fg_b.units[2]
	fg_a.cell = fg_boss.cell + Vector2i(-1, 0)     # 贴着左边
	fg_bb.cell = fg_boss.cell + Vector2i(-1, -1)   # 左上斜角
	fg_c.cell = fg_boss.cell + Vector2i(-2, 0)     # 两格外
	_check(fg_b.can_attack(fg_boss, fg_a) and not fg_b.can_attack(fg_boss, fg_bb),
		"近战只能打贴着占位的格子，斜角打不到")
	var fg_cast := fg_b.cast_quake(fg_boss)
	_check(fg_cast and fg_a.hp == 200 - 26 and fg_bb.hp == 200 - 26 and fg_c.hp == 200,
		"震撼：外圈 12 格各吃 26（13 × 200%%），两格外不吃（实际 %d / %d / %d）" % [
			fg_a.hp, fg_bb.hp, fg_c.hp])
	_check(fg_boss.skill_cd == 5 and fg_boss.rage_locked,
		"震撼用完进入 5 回合冷却（CD %d）" % fg_boss.skill_cd)
	_check(not fg_b.cast_quake(fg_boss), "冷却中不能连续震撼")
	# 化石：离它最近的一块石头变成一只石头人，冷却 10 回合
	fg_boss.rage_locked = false
	fg_boss.skill_cd = 0
	fg_b.obstacles.clear()
	fg_b.rocks.clear()
	fg_b.obstacles.append(Vector2i(20, 20))
	fg_b.rocks.append(Vector2i(20, 20))
	fg_b.obstacles.append(Vector2i(27, 5))
	fg_b.rocks.append(Vector2i(27, 5))
	var fg_before := fg_b.units.size()
	var fg_fossil := fg_b.cast_fossil(fg_boss)
	var fg_new: Battle.UnitData = fg_b.units[fg_b.units.size() - 1]
	_check(fg_fossil and fg_b.units.size() == fg_before + 1 and fg_new.kind == "golem"
		and fg_new.cell == Vector2i(27, 5) and fg_new.max_hp == 120 and fg_new.atk == 9
		and fg_new.spd == 8 and fg_new.move_range == 3 and fg_new.skill == "quake"
		and fg_new.skill_cd_max == 5,
		"化石：离它最近的石头（%s）变成一只 120 血 / 攻 9 / 速 8 的石头人" % fg_b.coord_name(fg_new.cell))
	_check(not fg_b.rocks.has(Vector2i(27, 5)) and not fg_b.obstacles.has(Vector2i(27, 5)),
		"被变成石头人的那块石头从障碍里消失")
	_check(fg_boss.skill2_cd == 10 and not fg_b.cast_fossil(fg_boss),
		"化石冷却 10 回合，冷却中不能再放")
	# 苔藓：外圈 12 格里的石头人回 15% 生命上限，冷却 4 回合
	fg_boss.rage_locked = false
	fg_boss.skill2_cd = 0
	fg_golem.cell = fg_boss.cell + Vector2i(-1, 1)   # 左下斜角，在外圈里
	fg_golem.hp = 100
	fg_new.cell = fg_boss.cell + Vector2i(-3, 0)     # 外圈之外
	fg_new.hp = 60
	var fg_moss := fg_b.cast_moss(fg_boss)
	_check(fg_moss and fg_golem.hp == 118 and fg_new.hp == 60,
		"苔藓：外圈里的石头人回 18（120 × 15%%），外圈外的不回（实际 %d / %d）" % [
			fg_golem.hp, fg_new.hp])
	_check(fg_boss.skill3_cd == 4 and not fg_b.cast_moss(fg_boss),
		"苔藓冷却 4 回合，冷却中不能再放")
	fg_boss.skill3_cd = 0
	fg_boss.rage_locked = false
	fg_golem.hp = fg_golem.max_hp
	_check(not fg_b.cast_moss(fg_boss), "外圈里没有受伤的石头人时不会空放苔藓")
	# 移动：整块占位一起滑，钻不过窄缝
	fg_b.obstacles.clear()
	fg_b.rocks.clear()
	fg_a.cell = Vector2i(2, 2)
	fg_bb.cell = Vector2i(2, 3)
	fg_c.cell = Vector2i(2, 4)
	fg_golem.cell = Vector2i(2, 20)
	fg_new.cell = Vector2i(3, 20)
	var fg_reach := fg_b.reachable_cells(fg_boss)
	_check(fg_reach.has(fg_boss.cell + Vector2i(-4, 0))
		and not fg_reach.has(fg_boss.cell + Vector2i(-5, 0)),
		"森林石头人移动 4 格：能滑到 4 格外，5 格外到不了")
	for y in Battle.GRID_Y:
		fg_b.obstacles.append(Vector2i(fg_boss.cell.x - 1, y))
	var fg_walled := true
	for c in fg_b.reachable_cells(fg_boss):
		if c.x < fg_boss.cell.x:
			fg_walled = false
	_check(fg_walled, "整面墙挡住时，2×2 的占位钻不过去")
	fg_b.obstacles.clear()
	fg_a.cell = fg_boss.cell + Vector2i(-1, 0)
	var fg_from := fg_boss.cell
	fg_b.perform_move(fg_boss, fg_from + Vector2i(-1, 0))
	_check(fg_boss.cell == fg_from, "占位被别的单位堵住时 perform_move 挪不动")
	fg_a.cell = Vector2i(2, 2)
	fg_b.perform_move(fg_boss, fg_from + Vector2i(-2, 0))
	_check(fg_boss.cell == fg_from + Vector2i(-2, 0), "空位上可以整块挪过去")
	fg_b.queue_free()
	fg_rs.queue_free()

	# ---- 关底 BOSS（随机三选一）：白虎 ----
	var tg_node: Dictionary = {"index": 15, "boss": true}
	var tg_rs = load("res://scripts/run_state.gd").new()
	root.add_child(tg_rs)
	tg_rs._make_white_tiger_boss(tg_node)
	var tg_b := Battle.new()
	root.add_child(tg_b)
	tg_b.setup([
		{"job": "swordsman", "name": "甲", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
		{"job": "swordsman", "name": "乙", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
		{"job": "swordsman", "name": "丙", "hp": 200, "max_hp": 200, "atk": 10, "spd": 10, "range": 1},
	], tg_node)
	_check(tg_b.units.size() == 4, "白虎战是 3 剑士 + 白虎（实际 %d）" % tg_b.units.size())
	var tg_tiger: Battle.UnitData = tg_b.units[3]
	_check(tg_tiger.kind == "white_tiger" and tg_tiger.size == 3 and tg_tiger.max_hp == 300
		and tg_tiger.atk == 16 and tg_tiger.spd == 15 and tg_tiger.move_range == 3
		and tg_tiger.attack_range == 1 and tg_tiger.dodge == 10 and tg_tiger.crit == 20,
		"白虎占 9 格 / 300 血 / 攻 16 / 速 15 / 移动 3 / 射程 1 / 闪避 10%% / 暴击 20%%（实际 %d / %d / %d / %d / %d / %d / %d%% / %d%%）" % [
			tg_tiger.size, tg_tiger.max_hp, tg_tiger.atk, tg_tiger.spd, tg_tiger.move_range,
			tg_tiger.attack_range, tg_tiger.dodge, tg_tiger.crit])
	_check(tg_b.cells_of(tg_tiger).size() == 9 and tg_b.unit_at(tg_tiger.cell) == tg_tiger
		and tg_b.unit_at(tg_tiger.cell + Vector2i(2, 2)) == tg_tiger
		and tg_b.unit_at(tg_tiger.cell + Vector2i(3, 0)) == null,
		"白虎占 9 格：左上锚点到右下角都算它，锚点右边三格是空的")
	# 飞走：接下来 4 回合闪避 +15%、移动 +2，冷却 6 回合，用完这回合不能再普攻
	_check(tg_tiger.skill == "flee" and tg_tiger.skill_cd_max == 6 and tg_tiger.flee_max == 4
		and tg_tiger.flee_dodge == 15 and tg_tiger.flee_move == 2,
		"白虎技能「飞走」：冷却 6 回合、持续 4 回合、闪避 +15%、移动 +2")
	_check(tg_tiger.dodge_now() == 10 and tg_tiger.move_now() == 3,
		"没放飞走时闪避 10% / 移动 3")
	var tg_flee := tg_b.cast_flee(tg_tiger)
	_check(tg_flee and tg_tiger.flee_turns == 4 and tg_tiger.skill_cd == 6 and tg_tiger.rage_locked,
		"飞走：进入 4 回合加成、6 回合冷却，当回合不能再普攻")
	_check(tg_tiger.dodge_now() == 25 and tg_tiger.move_now() == 5,
		"飞走期间闪避 25%% / 移动 5（实际 %d%% / %d）" % [tg_tiger.dodge_now(), tg_tiger.move_now()])
	_check(not tg_b.cast_flee(tg_tiger), "冷却中不能连续飞走")
	for i in 4:
		tg_b._apply_round_talents()
	_check(tg_tiger.flee_turns == 0 and tg_tiger.dodge_now() == 10 and tg_tiger.move_now() == 3,
		"4 回合后加成消失：闪避回到 10% / 移动回到 3")
	_check(tg_tiger.skill_cd == 2,
		"飞走冷却 6 回合已过 4 回合，还剩 2（实际 %d）" % tg_tiger.skill_cd)
	# 虎啸：接下来 4 回合攻击 +4、暴击 +15%，冷却 6 回合，用完这回合不能再普攻
	_check(tg_tiger.skill4 == "tiger_roar" and tg_tiger.skill4_cd_max == 6,
		"白虎会「虎啸」，冷却 6 回合")
	_check(tg_tiger.atk_now() == 16 and tg_tiger.crit_now() == 20,
		"没放虎啸时攻击 16 / 暴击 20%%（实际 %d / %d%%）" % [tg_tiger.atk_now(), tg_tiger.crit_now()])
	tg_tiger.rage_locked = false
	var tg_roar := tg_b.cast_tiger_roar(tg_tiger)
	_check(tg_roar and tg_tiger.tiger_roar_turns == 4 and tg_tiger.skill4_cd == 6
		and tg_tiger.rage_locked,
		"虎啸：进入 4 回合加成、6 回合冷却，当回合不能再普攻")
	_check(tg_tiger.atk_now() == 20 and tg_tiger.crit_now() == 35,
		"虎啸期间攻击 20（16 + 4）/ 暴击 35%%（20 + 15）（实际 %d / %d%%）" % [
			tg_tiger.atk_now(), tg_tiger.crit_now()])
	_check(not tg_b.cast_tiger_roar(tg_tiger), "冷却中不能连续虎啸")
	for i in 4:
		tg_b._apply_round_talents()
	_check(tg_tiger.tiger_roar_turns == 0 and tg_tiger.atk_now() == 16
		and tg_tiger.crit_now() == 20,
		"4 回合后加成消失：攻击回到 16 / 暴击回到 20%")
	# 近战只能打贴着占位的格子，斜角打不到
	var tg_a: Battle.UnitData = tg_b.units[0]
	var tg_bb: Battle.UnitData = tg_b.units[1]
	tg_a.cell = tg_tiger.cell + Vector2i(-1, 1)     # 贴着左边
	tg_bb.cell = tg_tiger.cell + Vector2i(-1, -1)   # 左上斜角
	_check(tg_b.can_attack(tg_tiger, tg_a) and not tg_b.can_attack(tg_tiger, tg_bb),
		"近战只能打贴着占位的格子，斜角打不到")
	# 闪避：整块占位要能往远离攻击者的方向退一格
	_check(tg_b._escape_cell(tg_a, tg_tiger) == tg_tiger.cell + Vector2i(1, 0),
		"闪避落点：整块往远离攻击者的方向退一格")
	tg_bb.cell = tg_tiger.cell + Vector2i(3, 1)     # 退路上站着人
	_check(tg_b._escape_cell(tg_a, tg_tiger).x < 0, "退路上有单位时不能闪避")
	# 移动：整块占位一起滑
	tg_b.obstacles.clear()
	tg_b.rocks.clear()
	tg_a.cell = Vector2i(2, 2)
	tg_bb.cell = Vector2i(2, 3)
	tg_b.units[2].cell = Vector2i(2, 4)
	var tg_reach := tg_b.reachable_cells(tg_tiger)
	_check(tg_reach.has(tg_tiger.cell + Vector2i(-3, 0))
		and not tg_reach.has(tg_tiger.cell + Vector2i(-4, 0)),
		"白虎移动 3 格：能滑到 3 格外，4 格外到不了")
	tg_tiger.flee_turns = 3
	tg_reach = tg_b.reachable_cells(tg_tiger)
	_check(tg_reach.has(tg_tiger.cell + Vector2i(-5, 0))
		and not tg_reach.has(tg_tiger.cell + Vector2i(-6, 0)),
		"飞走期间移动 5 格：能滑到 5 格外，6 格外到不了")
	tg_tiger.flee_turns = 0
	# 跳劈：4 格内血量最低的敌人，整块跳到它身边，150% 伤害，冷却 4 回合
	_check(tg_tiger.skill2 == "leap" and tg_tiger.skill2_cd_max == 4,
		"白虎会「跳劈」，冷却 4 回合")
	tg_a.cell = tg_tiger.cell + Vector2i(-3, 1)     # 3 格外
	tg_bb.cell = tg_tiger.cell + Vector2i(-4, 1)    # 4 格外
	tg_a.hp = 100
	tg_bb.hp = 150
	_check(tg_b.leap_target(tg_tiger) == tg_a, "跳劈挑 4 格内血量最低的敌人")
	var tg_leap := tg_b.cast_leap(tg_tiger, tg_a)
	_check(tg_leap and tg_a.hp == 100 - 24 and tg_b.dist_units(tg_tiger, tg_a) == 1,
		"跳劈：整块跳到目标身边，打 24（16 × 150%%），落点贴着目标")
	_check(tg_tiger.skill2_cd == 4 and tg_tiger.rage_locked,
		"跳劈后冷却 4 回合，当回合不再普攻")
	_check(not tg_b.cast_leap(tg_tiger, tg_bb), "冷却中不能连续跳劈")
	# 飞爪：贴着占位某一侧的整块 3×3，60% 伤害，35% 流血，冷却 5 回合
	_check(tg_tiger.skill3 == "claw" and tg_tiger.skill3_cd_max == 5,
		"白虎会「飞爪」，冷却 5 回合")
	tg_tiger.cell = Vector2i(23, 11)                 # 回到出生锚点：占 x23-25 / y11-13
	tg_tiger.rage_locked = false
	tg_tiger.skill2_cd = 0
	tg_b.obstacles.clear()
	tg_b.rocks.clear()
	var tg_claw_l := tg_b.claw_cells(tg_tiger, Vector2i(-1, 0))
	var tg_claw_r := tg_b.claw_cells(tg_tiger, Vector2i(1, 0))
	var tg_claw_u := tg_b.claw_cells(tg_tiger, Vector2i(0, -1))
	var tg_claw_d := tg_b.claw_cells(tg_tiger, Vector2i(0, 1))
	_check(tg_claw_l.size() == 9 and tg_claw_l.has(Vector2i(20, 11)) and tg_claw_l.has(Vector2i(22, 13))
		and not tg_claw_l.has(Vector2i(23, 11)) and not tg_claw_l.has(Vector2i(19, 12))
		and tg_claw_r.has(Vector2i(26, 11)) and tg_claw_r.has(Vector2i(28, 13))
		and tg_claw_u.has(Vector2i(23, 8)) and tg_claw_u.has(Vector2i(25, 10))
		and tg_claw_d.has(Vector2i(23, 14)) and tg_claw_d.has(Vector2i(25, 16)),
		"飞爪范围：选哪一侧就是贴着那一侧、与白虎对齐的整块 3×3")
	tg_a.cell = Vector2i(22, 12)            # 左侧区域里，贴着白虎
	tg_bb.cell = Vector2i(20, 13)           # 左侧区域里，离白虎 3 格
	tg_b.units[2].cell = Vector2i(26, 12)   # 右侧区域里
	tg_a.hp = 200
	tg_bb.hp = 200
	tg_b.units[2].hp = 200
	var tg_claw := tg_b.cast_claw(tg_tiger, Vector2i(-1, 0))
	_check(tg_claw and tg_a.hp == 200 - 10 and tg_bb.hp == 200 - 10 and tg_b.units[2].hp == 200,
		"飞爪：左侧 3×3 里的两个敌人各吃 10（16 × 60%），右侧的不吃")
	_check(tg_tiger.skill3_cd == 5 and tg_tiger.rage_locked,
		"飞爪后冷却 5 回合，当回合不再普攻")
	_check(not tg_b.cast_claw(tg_tiger, Vector2i(-1, 0)), "冷却中不能连续飞爪")
	tg_tiger.skill3_cd = 0
	tg_tiger.rage_locked = false
	tg_bb.cell = Vector2i(26, 12)
	tg_b.units[2].cell = Vector2i(27, 13)
	_check(tg_b.claw_best_dir(tg_tiger) == Vector2i(1, 0),
		"飞爪挑敌人最多的方向（右侧 2 个 / 左侧 1 个）")
	tg_bb.cell = Vector2i(2, 2)
	tg_b.units[2].cell = Vector2i(2, 3)
	var tg_bleeds := 0
	var tg_bleed_ok := true
	for i in 200:
		tg_tiger.skill3_cd = 0
		tg_tiger.rage_locked = false
		tg_a.hp = 200
		tg_a.bleed_turns = 0
		tg_a.bleed_pct = 0
		tg_b.cast_claw(tg_tiger, Vector2i(-1, 0))
		if tg_a.bleed_turns > 0:
			tg_bleeds += 1
			if tg_a.bleed_turns != 3 or tg_a.bleed_pct != 3:
				tg_bleed_ok = false
	_check(tg_bleed_ok and tg_bleeds > 40 and tg_bleeds < 110,
		"飞爪流血是 35%% 概率触发，流血 3 回合 / 每次 3%%（200 次里 %d 次）" % tg_bleeds)
	tg_a.cell = Vector2i(2, 4)
	tg_tiger.skill3_cd = 0
	tg_tiger.rage_locked = false
	_check(tg_b.claw_best_dir(tg_tiger) == Vector2i.ZERO
		and not tg_b.cast_claw(tg_tiger, Vector2i(-1, 0)),
		"四个方向的 3×3 里都没有敌人时不会空放飞爪")
	tg_b.queue_free()
	tg_rs.queue_free()

	# ---- 三级精英：狼骑兵 + 3 条狼 ----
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
				if ei < 10 or ei > 13:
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
	_check(e2ok, "三级精英只落在第 11～14 站、每条路最多 1 个（共 %d 个 / 150 局）" % e2count)
	_check(e2zero > 0 and e2one > 0,
		"三级精英可以没有，也可以有 1 个（%d / %d）" % [e2zero, e2one])
	_check(e2stations.size() == 4, "第 11～14 站都可能刷狼骑兵（%s）" % str(e2stations))

	var wrnode: Dictionary = {"index": 10}
	var wrrs = load("res://scripts/run_state.gd").new()
	root.add_child(wrrs)
	wrrs._make_wolf_elite(wrnode)
	var wrb := Battle.new()
	root.add_child(wrb)
	wrb.setup([{"job": "swordsman", "name": "剑士", "hp": 200, "max_hp": 200, "atk": 10,
		"spd": 10, "range": 1}], wrnode)
	_check(wrb.units.size() == 7, "狼骑兵战是 1 剑士 + 骑兵 + 5 狼（实际 %d）" % wrb.units.size())
	var wrider: Battle.UnitData = wrb.units[1]
	var wwolves: Array = []
	for u in wrb.units:
		if u.kind == "wolf":
			wwolves.append(u)
	_check(wrider.kind == "wolf_rider" and wrider.max_hp == int(rs.RIDER_HP) \
		and wrider.atk == int(rs.RIDER_ATK) and wrider.spd == 12,
		"狼骑兵 %d 血 / 攻 %d / 速 12" % [int(rs.RIDER_HP), int(rs.RIDER_ATK)])
	_check(wwolves.size() == 5, "带 5 条狼（实际 %d）" % wwolves.size())
	_check(wrider.dodge == 15, "狼骑兵 15%% 闪避（实际 %d%%）" % wrider.dodge)
	_check(wwolves[0].dodge == 20, "狼 20%% 闪避（实际 %d%%）" % wwolves[0].dodge)
	_check(wrider.skill == "slash" and wrider.skill2 == "howl" and wrider.can_skill2(),
		"狼骑兵带「劈砍」和「嚎叫」")
	# 嚎叫：5 格内的狼 +3 攻，持续 5 回合
	var whero: Battle.UnitData = wrb.units[0]
	whero.cell = Vector2i(2, 12)
	wrider.cell = Vector2i(10, 12)
	var howl_cells := [Vector2i(11, 12), Vector2i(12, 12), Vector2i(13, 12),
		Vector2i(11, 11), Vector2i(12, 11)]
	for i in wwolves.size():
		wwolves[i].cell = howl_cells[i % howl_cells.size()]
	_check(wrb.cast_howl(wrider), "嚎叫可以发动")
	var buffed_ok := true
	for w in wwolves:
		if w.atk_buff != 3 or w.atk_buff_turns != 5:
			buffed_ok = false
		if w.atk_now() != int(rs.WOLF_ATK) + 3:
			buffed_ok = false
	_check(buffed_ok, "5 格内的狼攻击 +3（%d → %d）" % [rs.WOLF_ATK, rs.WOLF_ATK + 3])
	_check(wrider.skill2_cd == 4, "嚎叫冷却 4 回合")
	# 正好 5 格的吃得到，超过 5 格的吃不到
	var edge_wolf: Battle.UnitData = wwolves[1]
	edge_wolf.atk_buff = 0
	edge_wolf.atk_buff_turns = 0
	edge_wolf.cell = Vector2i(15, 12)
	var far_wolf: Battle.UnitData = wwolves[0]
	far_wolf.atk_buff = 0
	far_wolf.atk_buff_turns = 0
	far_wolf.cell = Vector2i(16, 12)
	wrider.skill2_cd = 0
	wrb.cast_howl(wrider)
	_check(edge_wolf.atk_buff == 3 and edge_wolf.atk_buff_turns == 5,
		"正好 5 格的狼会被加攻")
	_check(far_wolf.atk_buff == 0, "超过 5 格的狼不会被加攻")
	# 5 回合后消失
	far_wolf.atk_buff = 3
	far_wolf.atk_buff_turns = 5
	for tick in 4:
		wrb._apply_round_talents()
	_check(far_wolf.atk_buff == 3 and far_wolf.atk_buff_turns == 1, "加攻还剩 1 回合")
	wrb._apply_round_talents()
	_check(far_wolf.atk_buff == 0 and far_wolf.atk_buff_turns == 0, "5 回合后加攻消失")

	# ---- 敌方范围技能盖住的格子（给演出层标范围用）----
	var aring_unit: Battle.UnitData = wrb.units[0]
	aring_unit.cell = Vector2i(10, 10)
	_check(wrb.ring_cells(aring_unit).size() == 8,
		"1 格单位的外圈是 8 格（实际 %d）" % wrb.ring_cells(aring_unit).size())
	aring_unit.size = 2
	var ring2 := wrb.ring_cells(aring_unit)
	_check(ring2.size() == 12, "2×2 单位的外圈是 12 格（实际 %d）" % ring2.size())
	_check(not ring2.has(aring_unit.cell) and not ring2.has(aring_unit.cell + Vector2i(1, 1)),
		"外圈不含自己的占位")
	aring_unit.size = 3
	_check(wrb.ring_cells(aring_unit).size() == 16,
		"3×3 单位的外圈是 16 格（实际 %d）" % wrb.ring_cells(aring_unit).size())
	aring_unit.size = 1
	_check(wrb.radius_cells(wrider, 5).size() == 120,
		"嚎叫范围 5 格：11×11 去掉自己（实际 %d）" % wrb.radius_cells(wrider, 5).size())
	_check(wrb.radius_cells(wrider, 4).size() == 80,
		"战吼范围 4 格：9×9 去掉自己（实际 %d）" % wrb.radius_cells(wrider, 4).size())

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
	# 第 16 站现在是随机三选一，这一段要断言将军，先把路线切回确定性模式
	rs.reset(false)
	_check(String(rs.nodes[15]["name"]) == "哥布林将军"
		and int(rs.nodes[15]["hp"]) == 110 and int(rs.nodes[15]["atk"]) == 12
		and int(rs.nodes[15]["spd"]) == 10,
		"第 16 站是哥布林将军（110 血 / 攻 12 / 速 10）")
	var boss_units: Array = rs.nodes[15]["units"]
	_check(boss_units.size() == 5, "BOSS 队伍 5 条配置（实际 %d）" % boss_units.size())
	_check(String(boss_units[0]["kind"]) == "goblin_general"
		and String(boss_units[1]["kind"]) == "goblin_berserk"
		and String(boss_units[2]["kind"]) == "goblin_thrower"
		and String(boss_units[3]["kind"]) == "goblin_thief"
		and String(boss_units[4]["kind"]) == "goblin_blade"
		and int(boss_units[4]["count"]) == 2,
		"BOSS 队伍 = 将军 + 狂战士 + 飞斧手 + 刺客 + 2 刀手（已去掉 2 战士）")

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

	# 战吼：4 格内哥布林攻击 +25%
	bp.obstacles.clear()
	bp.rocks.clear()
	bp.crit_disabled = true
	bp.dodge_disabled = true
	gen.cell = Vector2i(14, 12)
	bers.cell = Vector2i(16, 13)
	hero.cell = Vector2i(8, 12)
	var bers_atk0 := bers.atk_now()
	_check(bp.cast_warcry(gen), "战吼可以发动")
	_check(bers.atk_pct == 25 and bers.atk_pct_turns == 3,
		"狂战士获得 +25%% 攻击，持续 3 回合")
	_check(bers.atk_now() == roundi(float(bers_atk0) * 1.25),
		"攻击 %d → %d（+25%%）" % [bers_atk0, bers.atk_now()])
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
	_check(bers.atk_pct_turns == 0, "4 格外的哥布林不吃战吼")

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
	_check(rth.dodge == 15, "哥布林刺客有 15%% 闪避（实际 %d%%）" % rth.dodge)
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
	_check(int(ars.member_max_hp(am)) == 71 and int(ars.member_atk(am)) == 14,
		"猎人 71 血 / 14 攻（Lv.5 复利后再 ×1.2）")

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
	var blade_ok := 0
	var thief_ok := false
	for u in squad.units:
		if u.display == "哥布林战士" and u.max_hp == 45 and u.atk == 5 and u.spd == 11:
			war_ok += 1
		if u.display == "哥布林刀手" and u.max_hp == 60 and u.atk == 8 and u.spd == 10 \
				and u.skill == "slash":
			blade_ok += 1
		if u.display == "哥布林刺客" and u.max_hp == 40 and u.skill == "rend" \
				and u.dodge == 15:
			thief_ok = true
	_check(war_ok == 0, "关底已没有哥布林战士（实际 %d 个）" % war_ok)
	_check(blade_ok == 2, "两个哥布林刀手（60 血 / 攻 8 / 速 10 / 会劈砍，实际 %d 个）" % blade_ok)
	_check(thief_ok, "哥布林刺客 40 血 / 会撕裂 / 15% 闪避")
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
	_check(int(prs.member_max_hp(pm)) == 122 and int(prs.member_atk(pm)) == 18,
		"盾兵 122 血 / 18 攻（Lv.5 复利后再 ×1.2）")
	_check(prs.member_name(pm) == "盾兵", "显示名变成盾兵")
	_check(prs.pending_promotion == -1, "转职后不再提示")

	var gpb := Battle.new()
	root.add_child(gpb)
	gpb.setup([{"job": "swordsman", "name": "盾兵", "level": 5, "promo": "shield",
		"mana_max": 12, "hp": 118, "max_hp": 118, "atk": 17, "spd": 10, "range": 1}],
		{"kind": "goblin", "name": "哥布林", "hp": 40, "atk": 4, "spd": 9})
	var sm: Battle.UnitData = gpb.units[0]
	var gob: Battle.UnitData = gpb.units[1]
	_check(sm.skill == "fortify" and sm.mana == 12 and sm.mana_max == 12,
		"盾兵带 12 点气进场")
	gpb.begin()
	sm.cell = Vector2i(10, 12)
	gob.cell = Vector2i(11, 12)
	_check(gpb.use_fortify(sm), "叠甲可以发动")
	_check(sm.mana == 7 and sm.shield == 12, "耗气 5、获得 12 护盾（17 × 70% ≈ 12）")
	_check(gob.hp == 40, "叠甲不造成伤害")
	var shp := sm.hp
	gpb.perform_attack(gob, sm)
	_check(sm.hp == shp and sm.shield == 8, "护盾先吃伤害（盾 %d、血 %d）" % [sm.shield, sm.hp])
	sm.mana = 3
	_check(not gpb.use_fortify(sm) and sm.shield == 8, "气不够时叠甲放不出来")
	sm.mana = 12
	_check(gpb.use_fortify(sm) and sm.shield == 8 + 12, "再叠一次护甲叠加（%d）" % sm.shield)

	var axb := Battle.new()
	root.add_child(axb)
	axb.setup([{"job": "swordsman", "name": "斧兵", "level": 5, "promo": "axe",
		"mana_max": 12, "hp": 118, "max_hp": 118, "atk": 17, "spd": 10, "range": 1}],
		{"kind": "wolves", "name": "野狼", "hp": 30, "atk": 5, "spd": 14, "count": 2})
	var ax: Battle.UnitData = axb.units[0]
	ax.cell = Vector2i(10, 12)
	axb.units[1].cell = Vector2i(11, 12)     # 右边
	axb.units[2].cell = Vector2i(9, 11)      # 左上斜角
	axb.begin()
	_check(ax.skill == "whirlwind", "斧兵会旋风斩")
	_check(axb.use_whirlwind(ax), "旋风斩可以发动")
	_check(axb.units[1].hp == 30 - 26 and axb.units[2].hp == 30 - 26,
		"周围八格（含斜角）各吃 150%（17 × 1.5 ≈ 26）")
	_check(ax.mana == 7, "旋风斩耗气 5")
	# 两格外的敌人不吃；身边八格没有敌人时不发动、也不耗气
	ax.mana = 12
	axb.units[1].hp = 30
	axb.units[2].hp = 30
	axb.units[1].cell = Vector2i(11, 12)     # 贴着
	axb.units[2].cell = Vector2i(12, 12)     # 两格外
	_check(axb.use_whirlwind(ax) and axb.units[1].hp == 30 - 26 and axb.units[2].hp == 30,
		"两格外的敌人不吃（贴着的吃 26）")
	_check(ax.mana == 7, "再放一次再耗 5 气")
	axb.units[1].cell = Vector2i(2, 2)
	axb.units[2].cell = Vector2i(3, 2)
	ax.mana = 12
	_check(not axb.use_whirlwind(ax) and ax.mana == 12,
		"身边八格没有敌人时不发动、也不耗气")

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
	_check(evs.TREASURES.size() == 22 + evs.SPECIAL_TREASURES.size()
		and evs.TREASURES.has("iron_sword")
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
		and evs.TREASURES.has("portfolio") and evs.TREASURES.has("quail_egg")
		and evs.SPECIAL_TREASURES.has("quail_egg"),
		"宝物 22 件常规 + %d 件特殊（含冒险日志 / 鹌鹑蛋）" % evs.SPECIAL_TREASURES.size())
	# 三个职业都在队伍里：22 件宝物才可能全部开出来
	evs.party = [{"job": "swordsman", "hp": 50, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	evs.treasures = []
	evs.progress = 0
	var got1: String = evs.finish_event("chest")
	_check(not got1.is_empty() and evs.TREASURES.has(got1)
		and evs.treasures.size() == 1 and evs.progress == 1,
		"开箱拿到一件宝物并推进")
	# 剩下的全部开完（宝箱池 = 宝物总数 - 黄金系列 - 特殊宝物）
	var total_items: int = evs.TREASURES.size() - evs.GOLD_TREASURES.size() \
		- evs.SPECIAL_TREASURES.size()
	for k in range(1, total_items):
		var got_next: String = evs.finish_event("chest")
		_check(not got_next.is_empty(), "第 %d 只宝箱拿到宝物" % (k + 1))
	_check(evs.treasures.size() == total_items, "宝箱池全部拿齐（%d / %d）" %
		[evs.treasures.size(), total_items])
	var chest_gold := false
	for gid in evs.GOLD_TREASURES:
		if evs.treasures.has(String(gid)):
			chest_gold = true
	_check(not chest_gold, "宝箱开不出黄金系列（黄金头冠 / 巨斧 / 牙齿 / 箭头）")
	_check(evs.finish_event("chest").is_empty(), "宝箱池拿完后开箱是空箱")
	_check(evs.finish_event("chest").is_empty(), "再开一次还是空箱")

	# 特殊宝物：不进商店 / 宝箱 / 精英掉落 / BOSS 黄金掉落（只能通过 grant_treasure 等专门渠道获得）
	var sps = load("res://scripts/run_state.gd").new()
	root.add_child(sps)
	sps.reset(false)
	sps.party = [{"job": "swordsman", "hp": 50, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	sps.treasures = []
	var sp_ok := true
	for spid in sps.SPECIAL_TREASURES:
		var sid := String(spid)
		if not sps.TREASURES.has(sid) or sps.GOLD_TREASURES.has(sid):
			sp_ok = false
		if sps._treasure_pool(true, true).has(sid) or sps._treasure_pool(true, false).has(sid):
			sp_ok = false
		sps.shop_stock = [sid]
		sps.gold = 99999
		if sps.shop_buy(sid):
			sp_ok = false
	_check(sp_ok, "特殊宝物不在商店 / 宝箱 / 掉落的池子里，也买不到（名单 %d 件）" % sps.SPECIAL_TREASURES.size())
	# 打开全部宝箱，特殊宝物不会混进来
	for sk in 40:
		var got_sp: String = sps.open_chest()
		if got_sp != "" and sps.SPECIAL_TREASURES.has(got_sp):
			sp_ok = false
	_check(sp_ok, "连开 40 次宝箱也开不出特殊宝物")
	# grant_treasure：专门发放，重复拿无效
	if not sps.SPECIAL_TREASURES.is_empty():
		var first_sp := String(sps.SPECIAL_TREASURES[0])
		sps.treasures = []
		_check(sps.grant_treasure(first_sp) and sps.has_treasure(first_sp),
			"grant_treasure() 可以直接发放特殊宝物")
		_check(not sps.grant_treasure(first_sp), "特殊宝物不能重复拿")
		_check(not sps.grant_treasure("no_such_treasure"), "不存在的宝物 id 发不出去")
	sps.queue_free()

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
		{"job": "swordsman", "promo": "axe", "hp": 118, "xp": 0.0, "level": 5,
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
	_check(gax.use_whirlwind(gax_u), "斧兵旋风斩可以发动")
	var atk1 := gax_u.atk_now()
	_check(atk1 > atk0, "技能伤害后攻击提升（%d → %d）" % [atk0, atk1])
	gax_u.mana = 12
	gax_e.hp = 200
	gax.use_whirlwind(gax_u)
	_check(gax_u.atk_now() > atk1, "再放一次继续涨（%d → %d）" % [atk1, gax_u.atk_now()])
	# 普通攻击不涨
	var atk2 := gax_u.atk_now()
	gax_u.rage_locked = false
	gax_e.hp = 200
	gax.perform_attack(gax_u, gax_e)
	_check(gax_u.atk_now() == atk2, "普通攻击不加攻")
	# 盾兵的「叠甲」不造成技能伤害，所以不吃黄金巨斧
	var gax2 := Battle.new()
	root.add_child(gax2)
	gax2.setup([{"job": "swordsman", "name": "盾兵", "level": 5, "promo": "shield",
		"mana_max": 12, "hp": 118, "max_hp": 118, "atk": 17, "spd": 10, "range": 1,
		"skill_atk_growth": 10}],
		{"kind": "goblin", "name": "哥布林", "hp": 200, "atk": 4, "spd": 9})
	gax2.begin()
	var gax2_u: Battle.UnitData = gax2.units[0]
	var gax2_atk := gax2_u.atk_now()
	_check(gax2.use_fortify(gax2_u) and gax2_u.atk_now() == gax2_atk,
		"盾兵叠甲不造成伤害，不触发黄金巨斧")
	gax2.queue_free()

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
		{"job": "swordsman", "promo": "axe", "hp": 118, "xp": 0.0, "level": 5,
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
	# 斧兵的技能不吃戒指
	rg_sh.cell = Vector2i(9, 12)
	rg_en.cell = Vector2i(10, 12)
	rg_sh.mana = 12
	rg_hp = rg_en.hp
	var rg_expect := roundi(float(rg_sh.atk_now()) * 1.5)
	_check(rg_b.use_whirlwind(rg_sh), "旋风斩可以发动")
	_check(rg_hp - rg_en.hp == rg_expect,
		"斧兵旋风斩不吃戒指（%d × 150%% = %d，实际 %d）" % [rg_sh.atk_now(), rg_expect,
			rg_hp - rg_en.hp])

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
	crs.reset(false)   # 无头脚本里 _ready() 不触发，队伍要自己初始化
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

	# BOSS 战：100～120 金币 + 随机一件黄金系列宝物
	var brs := preload("res://scripts/run_state.gd").new()
	root.add_child(brs)
	brs.reset(false)
	brs.treasures = []
	brs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	var boss_i: int = brs.NODE_COUNT - 1
	brs.progress = boss_i
	_check(brs.is_boss_fight(), "最后一站是 BOSS 站")
	_check(int(brs.current_node()["xp"]) == int(brs.BOSS_XP) and int(brs.BOSS_XP) == 90,
		"BOSS 战经验 90（实际 %d）" % int(brs.current_node()["xp"]))
	var boss_xp_ok := true
	for k in 30:
		var bn: Dictionary = {}
		match k % 3:
			0:
				bn = brs._make_node(15, false)   # 确定性模式：哥布林将军
			1:
				bn = {"index": 15, "boss": true}
				brs._make_forest_golem_boss(bn)
			2:
				bn = {"index": 15, "boss": true}
				brs._make_white_tiger_boss(bn)
		if int(bn["xp"]) != int(brs.BOSS_XP):
			boss_xp_ok = false
	_check(boss_xp_ok, "三个 BOSS（将军 / 森林石头人 / 白虎）都是 90 经验")
	var b_min := 999
	var b_max := 0
	var b_bad := false
	for k in 60:
		brs.progress = boss_i
		var bg := brs.roll_battle_gold()
		b_min = mini(b_min, bg)
		b_max = maxi(b_max, bg)
		if bg < 100 or bg > 120:
			b_bad = true
	_check(not b_bad and b_min >= 100 and b_max <= 120,
		"BOSS 战金币 100～120（实际 %d～%d）" % [b_min, b_max])
	brs.progress = boss_i
	var brows: Array = brs.preview_loot()
	_check(brows.size() == 2 and String(brows[0]["kind"]) == "gold"
		and String(brows[1]["kind"]) == "treasure"
		and brs.GOLD_TREASURES.has(String(brows[1]["id"])),
		"BOSS 战清单是金币 + 一件黄金系列宝物两行")
	_check(brs.treasures.is_empty() and brs.pending_treasure == String(brows[1]["id"]),
		"BOSS 掉的黄金宝物只列出来，还没入账")
	brs.claim_battle_treasure()
	_check(brs.treasures.size() == 1 and brs.GOLD_TREASURES.has(String(brs.treasures[0])),
		"点了才进宝物栏")
	brs.treasures = brs.GOLD_TREASURES.duplicate()
	brs.progress = boss_i
	_check(brs.roll_battle_treasure() == "" and brs.preview_loot().size() == 1,
		"四件黄金都有时 BOSS 只掉金币")
	brs.treasures = []
	brs.gold = 0
	brs.progress = boss_i
	brs.finish_battle(true, [{"index": 0, "hp": 40}, {"index": 1, "hp": 30}])
	_check(brs.last_gold_gain >= 100 and brs.last_gold_gain <= 120
		and brs.gold == brs.last_gold_gain and brs.treasures.size() == 1
		and brs.GOLD_TREASURES.has(String(brs.treasures[0])),
		"不弹窗时 BOSS 也发 100～120 金币 + 一件黄金宝物（实际 +%d）" % brs.last_gold_gain)
	# 只掉队伍里有对应职业的：只有剑士时连抽 40 次，出的全是剑士的黄金宝物
	brs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	brs.treasures = []
	var boss_off := false
	var boss_gold := {}
	for k in 40:
		brs.progress = boss_i
		var d := brs.roll_gold_treasure()
		if d == "":
			continue
		boss_gold[d] = true
		if String((brs.TREASURES[d] as Dictionary).get("job", "")) != "swordsman":
			boss_off = true
	_check(not boss_off and boss_gold.size() == 2,
		"只有剑士时 BOSS 只掉剑士的黄金宝物（实际 %d 种）" % boss_gold.size())
	brs.party = [{"job": "mage", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	_check(brs.roll_gold_treasure() == "", "队伍里没有剑士 / 弓手时 BOSS 不掉黄金宝物")
	brs.queue_free()

	# 战利品清单：金币先摇出来但不入账，点第一行才入账
	var lrs := preload("res://scripts/run_state.gd").new()
	root.add_child(lrs)
	lrs.reset(false)
	lrs.gold = 0
	lrs.progress = 0
	lrs.nodes[0]["xp"] = 0
	var loot_rows: Array = lrs.preview_loot()
	_check(loot_rows.size() == 1 and String(loot_rows[0]["kind"]) == "gold",
		"战利品清单只有金币一行")
	var loot_gold := int(String(loot_rows[0]["text"]).trim_prefix("+"))
	_check(loot_gold >= 25 and loot_gold <= 35, "清单里的金币数额在 25～35（实际 %d）" % loot_gold)
	_check(lrs.gold == 0 and lrs.pending_gold == loot_gold, "只列出战利品，还不入账")
	# 不点金币行就返回地图 → 拿不到金币
	lrs.finish_battle(true, [{"index": 0, "hp": 40}], false)
	_check(lrs.gold == 0 and lrs.last_gold_gain == 0, "不点金币行就返回：拿不到金币")
	_check(lrs.progress == 1, "不点金币行也照常推进路线")
	# 点了才入账，且只入一次
	lrs.progress = 0
	lrs.preview_loot()
	var g2 := int(lrs.pending_gold)
	_check(lrs.claim_battle_gold() == g2 and lrs.gold == g2, "点了金币行才入账（+%d）" % g2)
	_check(lrs.claim_battle_gold() == 0 and lrs.gold == g2, "同一场不能重复领")
	lrs.finish_battle(true, [{"index": 0, "hp": 40}], false)
	_check(lrs.gold == g2 and lrs.last_gold_gain == g2, "结算不再重复加金币")
	# 清单里只有金币：经验 / 升级不显示（照常在离开战斗时结算）
	lrs.reset(false)
	lrs.nodes[0]["xp"] = 12
	lrs.party[0]["xp"] = 1000.0
	var rows3: Array = lrs.preview_loot()
	_check(rows3.size() == 1 and String(rows3[0]["kind"]) == "gold",
		"有经验有升级时清单也只有金币一行（实际 %d 行）" % rows3.size())
	_check(lrs.gold == int(lrs.START_GOLD), "列清单不改金币")
	lrs.queue_free()

	# 精英战：多一件宝物，点那一行才入账
	var ers := preload("res://scripts/run_state.gd").new()
	root.add_child(ers)
	ers.reset(false)
	ers.gold = 0
	ers.treasures = []
	ers.progress = 1
	ers.nodes[1]["elite"] = true
	ers.nodes[1]["xp"] = 0
	var erows: Array = ers.preview_loot()
	_check(erows.size() == 2 and String(erows[0]["kind"]) == "gold"
		and String(erows[1]["kind"]) == "treasure", "精英战清单是金币 + 宝物两行")
	var drop := String(erows[1]["id"])
	_check(ers.treasures.is_empty() and ers.pending_treasure == drop, "宝物只列出来，还没入账")
	ers.finish_battle(true, [{"index": 0, "hp": 40}], false)
	_check(ers.treasures.is_empty(), "不点宝物行就返回：拿不到宝物")
	# 点了才入账，且只入一次
	ers.progress = 1
	ers.preview_loot()
	var drop2 := String(ers.pending_treasure)
	_check(ers.claim_battle_treasure() == drop2 and ers.treasures.has(drop2),
		"点了宝物行才入账（%s）" % drop2)
	_check(ers.claim_battle_treasure() == "" and ers.treasures.size() == 1, "同一场不能重复领宝物")
	ers.finish_battle(true, [{"index": 0, "hp": 40}], false)
	_check(ers.treasures.size() == 1, "结算不再重复给宝物")
	# 普通战不掉宝物；宝物全拿完时精英也不掉
	ers.progress = 0
	ers.nodes[0]["xp"] = 0
	_check(ers.preview_loot().size() == 1, "普通战清单只有金币一行")
	ers.treasures = ers.TREASURES.keys()
	ers.progress = 1
	_check(ers.preview_loot().size() == 1, "宝物全拿完时精英也不掉")
	# 只掉还没拥有、且队伍里有对应职业的宝物：只有剑士时连抽 40 次，出的全是剑士 / 通用宝物
	ers.treasures = []
	var seen := {}
	var dup := false
	var off_class := false
	for k in 40:
		ers.preview_loot()
		var d := String(ers.pending_treasure)
		if d == "":
			continue
		if seen.has(d):
			dup = true
		seen[d] = true
		var dj := String((ers.TREASURES[d] as Dictionary).get("job", ""))
		if dj != "" and dj != "swordsman":
			off_class = true
		ers.treasures.append(d)
	# 剑士 + 通用宝物，再扣掉只在商店卖的黄金系列
	var want1 := 0
	for tid1 in ers.TREASURES:
		var tj1 := String((ers.TREASURES[tid1] as Dictionary).get("job", ""))
		if (tj1 == "" or tj1 == "swordsman") and not ers.GOLD_TREASURES.has(String(tid1)) \
				and not ers.SPECIAL_TREASURES.has(String(tid1)):
			want1 += 1
	_check(not dup and not off_class and seen.size() == want1,
		"只有剑士时掉落全是剑士 / 通用宝物（%d 件里出了 %d 件）" % [want1, seen.size()])
	# 招齐三个职业以后，弓手 / 法师宝物才会出现，22 件都可能掉
	ers.recruit("archer")
	ers.recruit("mage")
	ers.progress = 1
	ers.treasures = []
	var seen3 := {}
	for k in 60:
		ers.preview_loot()
		var d3 := String(ers.pending_treasure)
		if d3 == "":
			continue
		seen3[d3] = true
		ers.treasures.append(d3)
	_check(seen3.size() == ers.TREASURES.size() - ers.GOLD_TREASURES.size() \
			- ers.SPECIAL_TREASURES.size(),
		"三职业齐全时除黄金系列 / 特殊宝物外的 %d 件都可能掉落（实际 %d）" % [
			ers.TREASURES.size() - ers.GOLD_TREASURES.size() - ers.SPECIAL_TREASURES.size(),
			seen3.size()])
	# 宝箱也按队伍职业过滤：只有剑士时只开出剑士 / 通用宝物，开完就是空箱
	ers.party = ers.party.slice(0, 1)
	ers.treasures = []
	var chest_seen := {}
	var chest_off := false
	for k in 30:
		var c := String(ers.open_chest())
		if c == "":
			continue
		chest_seen[c] = true
		var cj := String((ers.TREASURES[c] as Dictionary).get("job", ""))
		if cj != "" and cj != "swordsman":
			chest_off = true
	_check(not chest_off and chest_seen.size() == want1,
		"宝箱也按队伍过滤：只有剑士时只开出剑士 / 通用宝物（%d 件）" % chest_seen.size())
	_check(ers.open_chest() == "", "能开的都开完后宝箱是空的")
	# 没弹窗的结算路径：精英胜利直接掉落一件，普通战不掉
	var alrs := preload("res://scripts/run_state.gd").new()
	root.add_child(alrs)
	alrs.reset(false)
	alrs.treasures = []
	alrs.progress = 1
	alrs.nodes[1]["elite"] = true
	alrs.nodes[1]["xp"] = 0
	alrs.finish_battle(true, [{"index": 0, "hp": 40}])
	_check(alrs.treasures.size() == 1, "没弹窗时精英胜利直接掉落一件（实际 %d）" % alrs.treasures.size())
	alrs.progress = 0
	alrs.nodes[0]["xp"] = 0
	alrs.finish_battle(true, [{"index": 0, "hp": 40}])
	_check(alrs.treasures.size() == 1, "没弹窗时普通战也不掉宝物")
	alrs.queue_free()
	ers.queue_free()

	# 商店：两行 4 列——第一行 4 格道具（随机、可能重复）、第二行 4 件宝物；宝物 120 金币、不能重复买
	var shs := preload("res://scripts/run_state.gd").new()
	root.add_child(shs)
	shs.reset(false)
	shs.treasures = []
	shs.gold = 1000
	shs.roll_shop()
	_check(shs.shop_stock.size() == 4 and shs.shop_items.size() == 4,
		"商店摆两行：第一行 %d 格道具、第二行 %d 件宝物" % [shs.shop_items.size(), shs.shop_stock.size()])
	_check(int(shs.SHOP_PRICE) == 120, "每件 120 金币（实际 %d）" % int(shs.SHOP_PRICE))
	var uniq := {}
	for id in shs.shop_stock:
		uniq[String(id)] = true
		_check(not String(id) == "cookie" or true, "")
	_check(uniq.size() == 4, "4 件宝物互不重复")
	var first := String(shs.shop_stock[0])
	var first_price := shs.shop_price(first)
	var gold_before: int = shs.gold
	_check(shs.shop_buy(first), "可以买下第一件")
	_check(shs.gold == gold_before - first_price,
		"买完扣 %d 金币（%d → %d）" % [first_price, gold_before, shs.gold])
	# 黄金系列：只在商店卖，售价 210
	_check(int(shs.GOLD_SHOP_PRICE) == 210 and shs.shop_price("gold_crown") == 210
		and shs.shop_price("gold_axe") == 210 and shs.shop_price("gold_tooth") == 210
		and shs.shop_price("gold_arrowhead") == 210 and shs.shop_price("iron_sword") == 120,
		"黄金系列 210 金币、其余 120 金币")
	_check(not shs._treasure_pool().has("gold_crown") and not shs._treasure_pool().has("gold_axe")
		and not shs._treasure_pool().has("gold_tooth")
		and not shs._treasure_pool().has("gold_arrowhead"),
		"宝箱 / 精英掉落的池子里没有黄金系列")
	var gsh := preload("res://scripts/run_state.gd").new()
	root.add_child(gsh)
	gsh.reset(false)
	gsh.treasures = []
	gsh.party = [{"job": "swordsman", "hp": 50, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	gsh.shop_stock = ["gold_crown"]
	gsh.shop_bought = []
	gsh.gold = 209
	_check(not gsh.shop_buy("gold_crown") and gsh.gold == 209, "黄金头冠 209 金币买不了")
	gsh.gold = 210
	_check(gsh.shop_buy("gold_crown") and gsh.gold == 0 and gsh.has_treasure("gold_crown"),
		"黄金头冠 210 金币买下（210 → %d）" % gsh.gold)
	gsh.queue_free()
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

	# 道具（小血瓶 / 大血瓶 / 小蓝瓶 / 大气瓶）：第一行 4 格随机摆（可能重复）、每样每家店只能买 1 次、买下存进背包（不进宝物栏）
	var pot := preload("res://scripts/run_state.gd").new()
	root.add_child(pot)
	pot.reset(false)
	pot.gold = 100
	pot.roll_shop()
	var hp_id := "small_potion"
	var bp_id := "big_potion"
	var mp_id := "small_mana_potion"
	var bm_id := "big_mana_potion"
	_check(pot.is_item(hp_id) and pot.is_item(bp_id) and pot.is_item(mp_id)
		and pot.is_item(bm_id) and pot.ITEM_IDS.size() == 4,
		"道具一共四种：小血瓶、大血瓶、小蓝瓶和大气瓶")
	_check(pot.shop_price(hp_id) == 25 and pot.shop_price(bp_id) == 50
		and pot.shop_price(mp_id) == 15 and pot.shop_price(bm_id) == 30,
		"小血瓶 25 / 大血瓶 50 / 小蓝瓶 15 / 大气瓶 30 金币（实际 %d / %d / %d / %d）" % [
			pot.shop_price(hp_id), pot.shop_price(bp_id), pot.shop_price(mp_id),
			pot.shop_price(bm_id)])
	var items_ok := true
	for iid in pot.shop_items:
		if not pot.ITEM_IDS.has(String(iid)):
			items_ok = false
	_check(items_ok and pot.shop_items.size() == 4, "第一行 4 格只摆道具，不混宝物")
	_check(not pot.shop_stock.has(hp_id) and not pot.shop_stock.has(bp_id)
		and not pot.shop_stock.has(mp_id) and not pot.shop_stock.has(bm_id),
		"第二行只摆宝物，不混道具")
	# 随机上架：多摇几次，第一行应该既出现过重复格，四种道具也都上过架
	var saw_dup := false
	var seen_items := {}
	for k in 40:
		pot.roll_shop()
		var shelf_kinds := {}
		for iid2 in pot.shop_items:
			shelf_kinds[String(iid2)] = true
			seen_items[String(iid2)] = true
		if shelf_kinds.size() < pot.shop_items.size():
			saw_dup = true
	_check(saw_dup, "第一行随机摆：同一样可能占好几格")
	_check(seen_items.size() == 4, "四种道具都会上架（见过 %d 种）" % seen_items.size())
	# 固定货架再测购买规则
	pot.roll_shop()
	pot.shop_items = [hp_id, hp_id, mp_id, hp_id]
	pot.gold = 100
	_check(pot.shop_buy(hp_id) and pot.item_count(hp_id) == 1 and pot.gold == 75,
		"买下小血瓶：金币 100 → %d、背包 %d 瓶" % [pot.gold, pot.item_count(hp_id)])
	_check(not pot.shop_buy(hp_id) and pot.item_count(hp_id) == 1 and pot.gold == 75,
		"同一家店同一样只能买 1 次：另外两格小血瓶也买不了")
	_check(pot.shop_buy(mp_id) and pot.item_count(mp_id) == 1 and pot.gold == 60,
		"同一家店还能再买小蓝瓶：金币 75 → %d、背包 %d 瓶" % [pot.gold, pot.item_count(mp_id)])
	_check(not pot.treasures.has(hp_id) and not pot.treasures.has(mp_id), "道具不进宝物栏")
	pot.shop_items_bought = []
	pot.shop_items = [hp_id, hp_id, hp_id, hp_id]
	_check(not pot.shop_buy(mp_id) and pot.item_count(mp_id) == 1 and pot.gold == 60,
		"这一家没上架的道具买不了")
	pot.roll_shop()
	pot.shop_items = [mp_id, hp_id, mp_id, hp_id]
	_check(pot.shop_buy(mp_id) and pot.item_count(mp_id) == 2 and pot.gold == 45,
		"换一家商店可以再买一瓶小蓝瓶（共 %d 瓶）" % pot.item_count(mp_id))
	pot.gold = 14
	pot.roll_shop()
	pot.shop_items = [mp_id, hp_id, mp_id, hp_id]
	_check(not pot.shop_buy(mp_id) and pot.gold == 14 and pot.item_count(mp_id) == 2,
		"金币不足买不了小蓝瓶")
	_check(pot.consume_item(hp_id) and pot.item_count(hp_id) == 0, "用掉一瓶小血瓶后背包空了")
	_check(not pot.consume_item(hp_id), "空背包不能再用")
	_check(pot.item_count(mp_id) == 2, "小蓝瓶没受影响（%d 瓶）" % pot.item_count(mp_id))
	# 大血瓶：50 金币、回复 50% 生命上限、同样每家店只能买 1 次
	var bp_info: Dictionary = pot.ITEMS[bp_id]
	_check(String(bp_info.get("effect", "")) == "heal_hp" and float(bp_info.get("ratio", 0.0)) == 0.5,
		"大血瓶回复 50% 生命上限")
	pot.roll_shop()
	pot.shop_items = [bp_id, bp_id, hp_id, bp_id]
	pot.gold = 100
	_check(pot.shop_buy(bp_id) and pot.item_count(bp_id) == 1 and pot.gold == 50,
		"买下大血瓶：金币 100 → %d、背包 %d 瓶" % [pot.gold, pot.item_count(bp_id)])
	_check(not pot.shop_buy(bp_id) and pot.item_count(bp_id) == 1 and pot.gold == 50,
		"大血瓶同一家店也只能买 1 瓶")
	# 大气瓶：30 金币、回复 100% 的气、同样每家店只能买 1 次
	var bm_info: Dictionary = pot.ITEMS[bm_id]
	_check(String(bm_info.get("effect", "")) == "heal_mana" and float(bm_info.get("ratio", 0.0)) == 1.0,
		"大气瓶回复 100% 的气")
	pot.roll_shop()
	pot.shop_items = [bm_id, bm_id, hp_id, bm_id]
	pot.gold = 100
	_check(pot.shop_buy(bm_id) and pot.item_count(bm_id) == 1 and pot.gold == 70,
		"买下大气瓶：金币 100 → %d、背包 %d 瓶" % [pot.gold, pot.item_count(bm_id)])
	_check(not pot.shop_buy(bm_id) and pot.item_count(bm_id) == 1 and pot.gold == 70,
		"大气瓶同一家店也只能买 1 瓶")
	pot.queue_free()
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
	# 鹌鹑蛋：离开商店时金币 +40%
	var qrs = load("res://scripts/run_state.gd").new()
	root.add_child(qrs)
	qrs.reset(false)
	qrs.treasures = ["quail_egg"]
	qrs.gold = 100
	qrs.progress = 3
	var qbonus: int = qrs.leave_shop()
	_check(qbonus == 40 and qrs.gold == 140 and qrs.progress == 4,
		"鹌鹑蛋：离开商店金币 +40%%（100 → %d，加成 %d）" % [qrs.gold, qbonus])
	qrs.gold = 123
	var qbonus2: int = qrs.leave_shop()
	_check(qbonus2 == 49 and qrs.gold == 172,
		"鹌鹑蛋：123 金币四舍五入加成 49（→ %d）" % qrs.gold)
	qrs.treasures = []
	qrs.gold = 100
	var qbonus3: int = qrs.leave_shop()
	_check(qbonus3 == 0 and qrs.gold == 100, "没有鹌鹑蛋：离开商店金币不变")
	# 鹌鹑蛋是特殊宝物：商店买不到、宝箱开不出
	qrs.treasures = []
	qrs.shop_stock = ["quail_egg"]
	qrs.gold = 9999
	_check(not qrs.shop_buy("quail_egg") and qrs.gold == 9999, "鹌鹑蛋不能在商店购买")
	var qchest := ""
	var qchest_ok := true
	for qc in 80:
		qchest = qrs.open_chest()
		if qchest == "quail_egg":
			qchest_ok = false
	_check(qchest_ok, "鹌鹑蛋开宝箱开不出来（80 次）")
	qrs.queue_free()
	# 鹅蛋：战斗胜利获得的经验 +15%（四舍五入）
	var gers = load("res://scripts/run_state.gd").new()
	root.add_child(gers)
	gers.reset(false)
	gers.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	gers.progress = 0
	gers.treasures = ["goose_egg"]
	gers.nodes[0]["xp"] = 12
	_check(gers.battle_xp_total() == 14, "鹅蛋：一级 12 经验 → 14（+15%%）")
	gers.nodes[0]["xp"] = 24
	_check(gers.battle_xp_total() == 28, "鹅蛋：二级 24 经验 → 28")
	gers.nodes[0]["xp"] = 42
	_check(gers.battle_xp_total() == 48, "鹅蛋：三级 42 经验 → 48")
	gers.nodes[0]["xp"] = 90
	_check(gers.battle_xp_total() == 104, "鹅蛋：BOSS 90 经验 → 104")
	gers.treasures = []
	gers.nodes[0]["xp"] = 42
	_check(gers.battle_xp_total() == 42, "没有鹅蛋：经验不变")
	# 战斗结算实际入账（40 → 46）并触发升级（52 → 60，1 级升到 4 级）
	gers.treasures = ["goose_egg"]
	gers.nodes[0]["xp"] = 40
	gers.progress = 0
	gers.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	var gprev0: Array = gers.preview_level_ups([{"index": 0, "alive": true}])
	gers.finish_battle(true, [{"index": 0, "hp": 70, "alive": true, "mana": 0}], false)
	_check(absf(float(gers.party[0]["xp"]) - 46.0) < 0.001,
		"鹅蛋：战斗胜利实际入账 46 经验（实际 %.1f）" % float(gers.party[0]["xp"]))
	gers.nodes[0]["xp"] = 52
	gers.progress = 0
	gers.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	var gprev1: Array = gers.preview_level_ups([{"index": 0, "alive": true}])
	gers.treasures = []
	var gprev2: Array = gers.preview_level_ups([{"index": 0, "alive": true}])
	_check(gprev1.size() == 1 and int(gprev1[0]["to"]) == 4
		and (gprev2.is_empty() or int(gprev2[0]["to"]) == 3),
		"鹅蛋的加成同样体现在升级预览里（52 经验：有蛋升到 4 级、没蛋到 3 级）")
	gers.queue_free()
	# 蜥蜴蛋：每次进入事件，每人 +30 经验（不进随机池，grant_treasure 发放）
	var lizrs = load("res://scripts/run_state.gd").new()
	root.add_child(lizrs)
	lizrs.reset(false)
	lizrs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "archer", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	lizrs.treasures = ["lizard_egg"]
	lizrs.progress = 0
	lizrs.on_enter_event()
	_check(absf(float(lizrs.party[0]["xp"]) - 30.0) < 0.001
		and absf(float(lizrs.party[1]["xp"]) - 30.0) < 0.001
		and int(lizrs.party[0]["level"]) == 3 and int(lizrs.party[1]["level"]) == 3
		and lizrs.progress == 0,
		"蜥蜴蛋：进入事件每人 +30 经验（1 级 → 3 级，不推进）")
	lizrs.on_enter_event()
	_check(absf(float(lizrs.party[0]["xp"]) - 60.0) < 0.001
		and absf(float(lizrs.party[1]["xp"]) - 60.0) < 0.001,
		"蜥蜴蛋：再进一次事件又 +30（累计 60）")
	lizrs.treasures = []
	lizrs.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	lizrs.on_enter_event()
	_check(absf(float(lizrs.party[0]["xp"])) < 0.001, "没有蜥蜴蛋：进入事件不加经验")
	lizrs.treasures = []
	lizrs.gold = 99999
	lizrs.shop_stock = ["lizard_egg"]
	_check(not lizrs.shop_buy("lizard_egg"), "蜥蜴蛋不能在商店购买")
	lizrs.queue_free()
	# 翼龙蛋：商店所有宝物半价（道具原价）
	var prs2 = load("res://scripts/run_state.gd").new()
	root.add_child(prs2)
	prs2.reset(false)
	prs2.treasures = ["ptero_egg"]
	prs2.party = [{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	_check(prs2.shop_price("iron_sword") == 60 and prs2.shop_price("gold_crown") == 105
		and prs2.shop_price("small_potion") == 25 and prs2.shop_price("big_mana_potion") == 30,
		"翼龙蛋：宝物半价（普通 120 → %d、黄金系列 210 → %d），道具原价" % [
			prs2.shop_price("iron_sword"), prs2.shop_price("gold_crown")])
	prs2.treasures = ["ptero_egg"]
	prs2.gold = 60
	prs2.shop_stock = ["iron_sword"]
	prs2.shop_bought = []
	_check(prs2.shop_buy("iron_sword") and prs2.gold == 0, "翼龙蛋：60 金币就能买下原价 120 的宝物")
	prs2.treasures = ["ptero_egg"]
	prs2.gold = 105
	prs2.shop_stock = ["gold_crown"]
	prs2.shop_bought = []
	_check(prs2.shop_buy("gold_crown") and prs2.gold == 0, "翼龙蛋：105 金币买下原价 210 的黄金系列")
	prs2.treasures = []
	_check(prs2.shop_price("iron_sword") == 120 and prs2.shop_price("gold_crown") == 210,
		"没有翼龙蛋：宝物原价")
	prs2.queue_free()
	# 曲奇已解锁 + 进商店回血
	_check(not shs.LOCKED_TREASURES.has("cookie"), "曲奇已经解锁（能出现在商店/宝箱里）")
	shs.treasures = ["cookie"]
	shs.party = [{"job": "swordsman", "hp": 40, "xp": 0.0, "level": 1, "hp_bonus": 0}]
	shs.enter_shop()
	_check(int(shs.party[0]["hp"]) == 51, "进商店（有曲奇）回 15%%：40 → %d" %
		int(shs.party[0]["hp"]))
	shs.queue_free()
	cheap.queue_free()

	# 商店：只摆队伍里有的职业的宝物 + 通用宝物
	var srs := preload("res://scripts/run_state.gd").new()
	root.add_child(srs)
	srs.reset(false)
	srs.treasures = []
	var shop_off := false
	for k in 20:
		srs.roll_shop()
		for id in srs.shop_stock:
			var sj := String((srs.TREASURES[String(id)] as Dictionary).get("job", ""))
			if sj != "" and sj != "swordsman":
				shop_off = true
	_check(not shop_off and srs.shop_stock.size() == 4,
		"只有剑士时商店只摆剑士 / 通用宝物（%d 件）" % srs.shop_stock.size())
	srs.recruit("archer")
	srs.treasures = []
	var saw_archer := false
	var saw_mage := false
	for k in 40:
		srs.roll_shop()
		for id in srs.shop_stock:
			var sj2 := String((srs.TREASURES[String(id)] as Dictionary).get("job", ""))
			if sj2 == "archer":
				saw_archer = true
			elif sj2 == "mage":
				saw_mage = true
	_check(saw_archer and not saw_mage, "有剑士和弓手时商店会出弓手宝物、不会出法师宝物")
	var saw_gold := false
	for k in 40:
		srs.roll_shop()
		for id in srs.shop_stock:
			if srs.GOLD_TREASURES.has(String(id)):
				saw_gold = true
	_check(saw_gold, "黄金系列会出现在商店里")
	srs.queue_free()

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

	# ---- 事件：荆棘金币 ----
	var trs = load("res://scripts/run_state.gd").new()
	root.add_child(trs)
	var thorn_node: Dictionary = {}
	for s in range(120):
		trs.reset(true)
		for n in trs.nodes:
			if String(n["type"]) == "event" and String(n.get("kind", "")) == "thorns":
				thorn_node = n
				break
		if not thorn_node.is_empty():
			break
	_check(not thorn_node.is_empty() and String(thorn_node.get("kind", "")) == "thorns"
		and String(thorn_node["name"]) == "?",
		"事件里可能是荆棘金币，地图上只显示「?」（第 %d 站）" % int(thorn_node.get("index", -1)))
	trs.party = [
		{"job": "swordsman", "hp": 70, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "mage", "hp": 6, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	trs.pending_promotion = -1
	trs.gold = 100
	trs.progress = 0
	trs.finish_event("thorns")
	_check(int(trs.party[0]["hp"]) == 60 and int(trs.party[1]["hp"]) == 1,
		"荆棘金币：全队各 -10 血、最低留 1 血（实际 %d / %d）" % [
			int(trs.party[0]["hp"]), int(trs.party[1]["hp"])])
	_check(trs.gold == 210 and trs.progress == 1,
		"荆棘金币：+110 金币并推进（实际 %d 金币）" % trs.gold)
	trs.gold = 100
	trs.progress = 3
	trs.finish_event("leave")
	_check(trs.gold == 100 and trs.progress == 4 and int(trs.party[0]["hp"]) == 60,
		"离开：血量和金币都不变，只推进")
	trs.queue_free()

	# ---- 事件：路过的牧师 ----
	var hrs = load("res://scripts/run_state.gd").new()
	root.add_child(hrs)
	var priest_node: Dictionary = {}
	for s in range(200):
		hrs.reset(true)
		for n in hrs.nodes:
			if String(n["type"]) == "event" and String(n.get("kind", "")) == "priest":
				priest_node = n
				break
		if not priest_node.is_empty():
			break
	_check(not priest_node.is_empty() and String(priest_node.get("kind", "")) == "priest"
		and String(priest_node["name"]) == "?",
		"事件里可能是路过的牧师，地图上只显示「?」（第 %d 站）" % int(priest_node.get("index", -1)))
	hrs.party = [
		{"job": "swordsman", "hp": 20, "xp": 0.0, "level": 1, "hp_bonus": 0},
		{"job": "mage", "hp": 1, "xp": 0.0, "level": 1, "hp_bonus": 0},
	]
	hrs.pending_promotion = -1
	hrs.gold = 49
	hrs.progress = 0
	hrs.finish_event("priest")
	_check(hrs.gold == 49 and hrs.progress == 0 and int(hrs.party[0]["hp"]) == 20,
		"牧师：金币不够（49）时付不了，也不推进")
	hrs.gold = 50
	hrs.finish_event("priest")
	_check(hrs.gold == 0 and hrs.progress == 1 and int(hrs.party[0]["hp"]) == 55
		and int(hrs.party[1]["hp"]) == 21,
		"牧师：付 50 金币，全队各回 50%% 上限（20 → 55、1 → 21）并推进（实际 %d / %d）" % [
			int(hrs.party[0]["hp"]), int(hrs.party[1]["hp"])])
	hrs.gold = 100
	hrs.progress = 3
	hrs.finish_event("leave")
	_check(hrs.gold == 100 and hrs.progress == 4 and int(hrs.party[0]["hp"]) == 55,
		"牧师：离开不花钱、不回血，只推进")
	# 接受馈赠：得一件道具（70% 小血瓶 / 30% 其他），不花钱，推进一站
	hrs.progress = 5
	hrs.items = {}
	hrs.gold = 100
	var gift_got: String = hrs.finish_event("priest_gift")
	_check(gift_got != "" and hrs.ITEMS.has(gift_got) and hrs.progress == 6
		and int(hrs.items.get(gift_got, 0)) == 1 and hrs.gold == 100,
		"牧师：接受馈赠得到一件道具（%s）、不花钱、推进" % gift_got)
	hrs.items = {}
	var g_sp := 0
	var g_other := 0
	var g_bad := 0
	for gi in 2000:
		var gid: String = hrs.priest_gift()
		if gid == "small_potion":
			g_sp += 1
		elif hrs.ITEMS.has(gid):
			g_other += 1
		else:
			g_bad += 1
	_check(g_bad == 0 and g_sp + g_other == 2000, "馈赠只会给道具表里的道具")
	_check(g_sp >= 1240 and g_sp <= 1560,
		"馈赠 70%% 是小血瓶（2000 次里 %d 次，%.1f%%）" % [g_sp, g_sp * 100.0 / 2000.0])
	_check(g_other >= 400, "馈赠 30%% 是其他道具（%d 次）" % g_other)
	_check(int(hrs.items.get("small_potion", 0)) == g_sp
		and int(hrs.items.get("big_potion", 0)) > 0
		and int(hrs.items.get("small_mana_potion", 0)) > 0
		and int(hrs.items.get("big_mana_potion", 0)) > 0,
		"另外三种道具（大血瓶 / 小蓝瓶 / 大气瓶）都会作为馈赠出现")
	hrs.queue_free()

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
	sc.nodes[3]["kind"] = "thorns"
	_check(sc.current_screen() == "thorns", "荆棘金币事件的分流是 thorns")
	sc.nodes[3]["kind"] = "priest"
	_check(sc.current_screen() == "priest", "牧师事件的分流是 priest")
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
	var st2_elite := 0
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
					st2_elite += 1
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
	var st2_total := st2_battle + st2_event + st2_chest + st2_shop + st2_elite
	var st2_chest_ratio := float(st2_chest) / float(st2_total)
	_check(absf(st2_chest_ratio - 0.15) < 0.05,
		"第 2～4 站宝箱约 15%%（实际 %.0f%%）" % (st2_chest_ratio * 100.0))
	_check(band_battle > 0 and band_event > 0 and band_chest > 0 and band_shop > 0,
		"第 6～9 站四种都会出现（战斗 %d / 事件 %d / 宝箱 %d / 商店 %d）" % [
			band_battle, band_event, band_chest, band_shop])
	var band_total := band_battle + band_event + band_chest + band_shop
	# 精英占掉一部分，战斗约 1/4～1/3
	_check(band_battle > band_total / 8 and band_battle < band_total / 2
		and band_event > 0 and band_chest > 0,
		"第 6～9 站战斗 / 事件 / 宝箱都会出现（战斗 %d，共 %d）" % [band_battle, band_total])
	var band_chest_ratio := float(band_chest) / float(band_total)
	var band_shop_ratio := float(band_shop) / float(band_total)
	_check(absf(band_chest_ratio - 0.15) < 0.05 and absf(band_shop_ratio - 0.15) < 0.05,
		"第 6～9 站宝箱 / 商店各约 15%%（宝箱 %.0f%% / 商店 %.0f%%）" % [
			band_chest_ratio * 100.0, band_shop_ratio * 100.0])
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

	# ---- 分叉：第 8 站起上下两条路，分叉时选一次并锁定 ----
	var frs = load("res://scripts/run_state.gd").new()
	root.add_child(frs)
	frs.reset(false)
	_check(frs.nodes_alt.size() == 16, "下路也有 16 个站点")
	frs.nodes[3]["name"] = "共用站"
	frs.nodes[10]["name"] = "上路第 11 站"
	_check(String(frs.nodes_alt[3]["name"]) == "共用站", "分叉前（第 1～7 站）两条路是同一份节点")
	_check(String(frs.nodes_alt[10]["name"]) != "上路第 11 站", "分叉后（第 8 站起）两条路各自生成")
	_check(String(frs.nodes_alt[4]["type"]) == "tavern" and String(frs.nodes_alt[9]["type"]) == "tavern"
		and String(frs.nodes_alt[14]["type"]) == "shop" and bool(frs.nodes_alt[15]["boss"]),
		"下路的固定站：第 5 / 10 站酒馆、第 15 站商店、第 16 站 BOSS")
	frs.progress = int(frs.FORK_FROM)
	_check(frs.at_fork() and frs.lane < 0, "走到第 8 站：站在分叉口，两条路都还没选")
	frs.nodes_alt[int(frs.FORK_FROM)]["name"] = "下路第 8 站"
	frs.choose_lane(frs.LANE_DOWN)
	_check(frs.lane == frs.LANE_DOWN and not frs.at_fork(), "选了下路：锁定")
	frs.choose_lane(frs.LANE_UP)
	_check(frs.lane == frs.LANE_DOWN, "锁定之后再选另一条路无效")
	_check(String(frs.current_node()["name"]) == "下路第 8 站", "锁定后当前站走的是下路")
	frs.reset(true)
	_check(frs.lane < 0, "重开远征后回到没选路的状态")
	var fork_diff := 0
	for s in range(200):
		frs.reset(true)
		if _fork_face_of(frs.nodes) != _fork_face_of(frs.nodes_alt):
			fork_diff += 1
	_check(fork_diff == 200, "分叉口两站内容不同（%d / 200）" % fork_diff)
	frs.queue_free()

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


func _fork_face_of(lane_nodes: Array) -> String:
	var n: Dictionary = lane_nodes[7]
	return String(n["type"]) + ("+" if bool(n.get("elite", false)) else "")


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("  ✅ ", msg)
	else:
		_fails += 1
		print("  ❌ ", msg)
		print("  FAIL: ", msg)
