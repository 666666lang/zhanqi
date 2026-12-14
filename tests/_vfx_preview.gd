extends SceneTree
## 临时预览脚本：把 main.gd 的 VFX 表按真实缩放全部播一遍并截图，用完可删。
## 跑法：Godot（不要加 --headless）--path . --script res://tests/_vfx_preview.gd

const Vfx = preload("res://scripts/vfx.gd")

const VFX := {
	"levelup": {"sheet": "res://assets/vfx/symbol_level_up_text.png", "fw": 320, "fh": 128,
		"frames": 44, "ms": 45.0, "pivot": Vector2(160, 64), "scale": 0.55},
	"hit": {"sheet": "res://assets/vfx/symmetrical_impact_001.png", "fw": 96, "fh": 96,
		"frames": 7, "ms": 66.7, "pivot": Vector2(48, 48), "scale": 0.75},
	"buff": {"sheet": "res://assets/vfx/spell_attack_up.png", "fw": 128, "fh": 128,
		"frames": 18, "ms": 60.0, "pivot": Vector2(64, 64), "scale": 0.7},
	"debuff": {"sheet": "res://assets/vfx/spell_debuff.png", "fw": 128, "fh": 128,
		"frames": 33, "ms": 50.0, "pivot": Vector2(64, 64), "scale": 0.7},
	"charge": {"sheet": "res://assets/vfx/directional_impact_002.png", "fw": 140, "fh": 50,
		"frames": 7, "ms": 66.7, "pivot": Vector2(70, 25), "scale": 0.9},
	"roar": {"sheet": "res://assets/vfx/symbol_alert.png", "fw": 80, "fh": 80,
		"frames": 14, "ms": 66.7, "pivot": Vector2(40, 40), "scale": 1.0},
	"stun": {"sheet": "res://assets/vfx/status_confused.png", "fw": 48, "fh": 48,
		"frames": 16, "ms": 70.0, "pivot": Vector2(24, 24), "scale": 1.2},
	"bleed": {"sheet": "res://assets/vfx/burst_splatter.png", "fw": 64, "fh": 64,
		"frames": 10, "ms": 66.7, "pivot": Vector2(32, 32), "scale": 1.0},
	"smash": {"sheet": "res://assets/vfx/toon_impact_002.png", "fw": 128, "fh": 128,
		"frames": 16, "ms": 60.0, "pivot": Vector2(64, 64), "scale": 0.85},
	"power": {"sheet": "res://assets/vfx/spell_buff.png", "fw": 128, "fh": 128,
		"frames": 30, "ms": 50.0, "pivot": Vector2(64, 64), "scale": 0.7},
	"rageaura": {"sheet": "res://assets/vfx/fire_looping_003A.png", "fw": 80, "fh": 128,
		"frames": 5, "ms": 140.0, "pivot": Vector2(40, 64), "scale": 1.1},
	"shield": {"sheet": "res://assets/vfx/spell_defense_up.png", "fw": 128, "fh": 128,
		"frames": 18, "ms": 60.0, "pivot": Vector2(64, 64), "scale": 1.0},
	"updraft": {"sheet": "res://assets/vfx/spell_haste.png", "fw": 128, "fh": 128,
		"frames": 29, "ms": 50.0, "pivot": Vector2(64, 64), "scale": 1.2},
	"sonicboom": {"sheet": "res://assets/vfx/round_light_burst.png", "fw": 256, "fh": 144,
		"frames": 9, "ms": 80.0, "pivot": Vector2(128, 72), "scale": 1.0},
	"quake": {"sheet": "res://assets/vfx/symmetrical_impact_006.png", "fw": 160, "fh": 160,
		"frames": 8, "ms": 80.0, "pivot": Vector2(80, 80), "scale": 1.0},
	"earthspike": {"sheet": "res://assets/vfx/stylized_impact_001.png", "fw": 128, "fh": 128,
		"frames": 9, "ms": 70.0, "pivot": Vector2(64, 64), "scale": 0.8},
	"healing": {"sheet": "res://assets/vfx/spell_heal.png", "fw": 128, "fh": 128,
		"frames": 16, "ms": 66.7, "pivot": Vector2(64, 64), "scale": 0.8},
	"claw": {"sheet": "res://assets/vfx/attack_claw.png", "fw": 64, "fh": 64,
		"frames": 7, "ms": 66.7, "pivot": Vector2(32, 32), "scale": 1.4},
	"crit": {"sheet": "res://assets/vfx/round_firework_burst.png", "fw": 96, "fh": 96,
		"frames": 15, "ms": 66.7, "pivot": Vector2(48, 48), "scale": 1.0},
	"spinslash": {"sheet": "res://assets/vfx/attack_multi_slash.png", "fw": 64, "fh": 64,
		"frames": 16, "ms": 66.7, "pivot": Vector2(32, 32), "scale": 1.8},
}

## 额外几条：BOSS 放大 / 朝左翻转
const EXTRA := [
	["quake x1.8 (BOSS)", "quake", 1.8, 1.0],
	["sonicboom flip", "sonicboom", 1.0, -1.0],
	["claw flip", "claw", 1.0, -1.0],
	["hit flip", "hit", 1.0, -1.0],
	["charge flip", "charge", 1.0, -1.0],
]

const COLS := 5
const CELL := Vector2(320, 180)
const SHOTS := [0.10, 0.30, 0.60, 1.10]
const OUT := "res://tests/_vfx_preview_%d.png"
const TILE := 48.0

var _t := 0.0
var _idx := 0
var _items: Array = []


func _initialize() -> void:
	var bg := Node2D.new()
	root.add_child(bg)
	bg.draw.connect(_draw_bg.bind(bg))
	var layer := Node2D.new()
	root.add_child(layer)

	var keys := VFX.keys()
	for i in keys.size():
		var c := Vector2(160.0 + float(i % COLS) * CELL.x, 100.0 + float(i / COLS) * CELL.y)
		var d: Dictionary = VFX[keys[i]]
		_items.append([String(keys[i]), c])
		Vfx.spawn(layer, String(d["sheet"]), int(d["fw"]), int(d["fh"]), int(d["frames"]),
			float(d["ms"]), d["pivot"], c, float(d["scale"]), 1.0)
	for j in EXTRA.size():
		var c2 := Vector2(160.0 + float((keys.size() + j) % COLS) * CELL.x,
			100.0 + float((keys.size() + j) / COLS) * CELL.y)
		var d2: Dictionary = VFX[EXTRA[j][1]]
		_items.append([String(EXTRA[j][0]), c2])
		Vfx.spawn(layer, String(d2["sheet"]), int(d2["fw"]), int(d2["fh"]), int(d2["frames"]),
			float(d2["ms"]), d2["pivot"], c2, float(d2["scale"]) * float(EXTRA[j][2]),
			float(EXTRA[j][3]))


func _draw_bg(node: Node2D) -> void:
	node.draw_rect(Rect2(Vector2.ZERO, Vector2(1600, 900)), Color(0.10, 0.12, 0.16))
	var font := ThemeDB.fallback_font
	for it in _items:
		var c: Vector2 = it[1]
		# 一格 48x48 的参考框：代表一个单位格子
		node.draw_rect(Rect2(c - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
			Color(0.22, 0.30, 0.24), true)
		node.draw_rect(Rect2(c - Vector2(TILE, TILE) * 0.5, Vector2(TILE, TILE)),
			Color(0.45, 0.60, 0.48), false, 1.0)
		node.draw_string(font, Vector2(c.x - 150.0, c.y - 70.0), String(it[0]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 0.9, 0.9))


func _process(delta: float) -> bool:
	_t += delta
	if _idx < SHOTS.size() and _t >= float(SHOTS[_idx]):
		var img := root.get_texture().get_image()
		if img != null:
			img.save_png(OUT % (_idx + 1))
			print("shot %d saved %dx%d" % [_idx + 1, img.get_width(), img.get_height()])
		_idx += 1
	return _t > 1.6
