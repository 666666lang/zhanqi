class_name Pxfx
extends RefCounted
## pixelfx 粒子特效库的统一入口（addons/pixelfx_particles，244 个特效）。
##
## 用法：
##     Pxfx.spawn(board, "fireball", board.cell_center(cell) + Vector2(0, -10))
##
## 为什么要包一层：库的默认设置会在我们项目里出问题——
## 1) `pixel_view = true` 会用 SubViewport 放大再贴回来，在我们的棋盘上是一块黑框，
##    所以这里强制关掉，改用节点 `scale` 放大；
## 2) 放大后必须 nearest 过滤，否则像素会糊；
## 3) 特效原点在「脚底 / 命中点」，调用时自己加偏移。

const ADDON := "res://addons/pixelfx_particles/nodes/pixel_fx_particles_2d.gd"
const SCALE := 3.0

## 常用 id 的短名（还没收录的可以直接用小写 id，比如 "ice/frost-nova"）。
const FX := {
	# 近战
	"slash": "melee/sword-slash",
	"double_slash": "melee/double-slash",
	"heavy_cleave": "melee/heavy-cleave",
	"hammer": "melee/hammer-smash",
	"claw": "melee/claw-swipe",
	"thrust": "melee/thrust",
	"spin_slash": "melee/spin-slash",
	# 命中
	"hit": "impacts/hit-spark",
	"crit": "impacts/crit-hit",
	"blunt": "impacts/blunt-hit",
	"block": "impacts/shield-block",
	"parry": "impacts/parry",
	"slam": "impacts/ground-slam",
	# 元素
	"fireball": "fire/fireball",
	"flame_pillar": "fire/flame-pillar",
	"meteor": "fire/meteor",
	"fire_ring": "fire/fire-ring",
	"ice_lance": "ice/ice-lance",
	"frost_nova": "ice/frost-nova",
	"ice_shatter": "ice/ice-shatter",
	"icicle": "ice/icicle-fall",
	"lightning": "lightning/lightning-strike",
	"chain_lightning": "lightning/chain-lightning",
	"zap": "lightning/zap-hit",
	"thunderclap": "lightning/thunderclap",
	"holy_smite": "holy/smite",
	"heal": "holy/heal",
	"heal_aoe": "holy/heal-aoe",
	"blessing": "holy/blessing",
	"divine_shield": "holy/divine-shield",
	# 奥术 / 其它
	"portal": "arcane/portal",
	"magic_circle": "arcane/magic-circle-cast",
	"mana_burst": "arcane/mana-burst",
	"blink": "arcane/blink-in",
	"boulder": "nature/boulder",
	"earth_spike": "nature/earth-spike",
	"poison_cloud": "nature/poison-cloud",
	# 状态
	"bleed": "status/bleeding",
	"stun": "status/stunned",
	"rage": "status/rage",
	"haste": "status/haste",
	"poison": "status/poisoned",
	"frozen": "status/frozen",
	# UI
	"level_up": "ui/level-up",
	"coin": "ui/coin-collect",
	"quest_done": "ui/quest-complete",
	"crit_number": "ui/crit-number",
}


## 插件是否可用（没装 addons/pixelfx_particles 时返回 false，调用方可以安静跳过）。
static func available() -> bool:
	if not ResourceLoader.exists(ADDON):
		return false
	for c in ProjectSettings.get_global_class_list():
		if String(c.get("class", "")) == "PixelFxParticles2D":
			return true
	return false


## 播放一个特效。key 可以是 FX 里的短名，也可以是完整的 "分类/名字"。
## opts 支持：scale(默认 3)、flip、sound(默认 true)、free(默认 true)、palette(预设名)、light。
static func spawn(parent: Node, key: String, at: Vector2, opts := {}) -> Node:
	if parent == null or not available():
		return null
	var id := String(FX.get(key, key))
	if not id.contains("/"):
		push_warning("Pxfx: 未知特效 %s" % key)
		return null
	var script: GDScript = load(ADDON)
	if script == null:
		return null
	var fx: Node = script.new()
	fx.effect = id
	fx.pixel_view = false                      # ★ 必须关，否则出现黑框
	fx.scale = Vector2(SCALE, SCALE) * float(opts.get("scale", 1.0))
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.flip = bool(opts.get("flip", false))
	fx.sound = bool(opts.get("sound", true))
	fx.light = float(opts.get("light", 1.0))
	if opts.has("palette"):
		fx.palette_preset = String(opts["palette"])
	fx.free_when_done = bool(opts.get("free", true))
	fx.position = at
	if parent is CanvasItem:
		fx.z_index = int(opts.get("z", 40))
	parent.add_child(fx)
	# 个别特效自带「压暗环境」的 Night 遮罩（目前只有 lightning/lightning-strike），
	# 叠在我们的棋盘上是一块黑条 —— 默认关掉，想看原版就传 keep_night = true。
	if not bool(opts.get("keep_night", false)):
		for n in fx.find_children("Night*", "ColorRect", true, false):
			n.visible = false
	return fx
