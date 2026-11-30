extends Interactable
## 魔法铺的店主。按 F 打开魔法铺界面（把卷轴祝成祝福卷轴）。
##
## 和普通 NPC 一样走 Interactable 那套接口，只是 interact() 不推对话，
## 而是把场景里的魔法铺界面打开。


func interact() -> void:
	for shop in get_tree().get_nodes_in_group("magic_shop"):
		if shop.has_method("open"):
			shop.open()
			return
	push_warning("场景里没有魔法铺界面（缺 MagicShop 节点）。")


func get_prompt() -> String:
	return prompt
