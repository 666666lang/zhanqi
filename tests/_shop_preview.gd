extends Node
## 临时预览：把地图场景拉起来，强制打开商店，截一张图后退出。

var _map: Control = null
var _t := 0.0
var _shot := false


func _ready() -> void:
	var scene: PackedScene = load("res://scenes/Map.tscn")
	_map = scene.instantiate()
	add_child(_map)


func _process(delta: float) -> void:
	_t += delta
	if _map != null and not bool(_map.get("_shop_open")):
		_map.set("_shop_open", true)
		RunState.gold = 1000
		RunState.roll_shop()
		RunState.shop_items = ["big_mana_potion", "small_mana_potion", "big_potion", "small_potion"]
		RunState.shop_buy_item("small_potion")
		RunState.shop_buy(String(RunState.shop_stock[0]))
		RunState.gold = 200
		_map.queue_redraw()
	if _t > 1.5 and not _shot:
		_shot = true
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://tests/_shop_preview.png")
		print("SHOT_OK")
		get_tree().quit()
