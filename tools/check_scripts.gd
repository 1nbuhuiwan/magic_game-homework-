extends Node
## 编译检查：把仓库里每个 .gd 都真编译一遍（带工程的 autoload / class_name 上下文）。
##
## 为什么不用 `--check-only --script`：那样是**脱离工程**单文件解析，
## 引用了 autoload（HeroStats / GameState …）的脚本会全部报"Identifier not found"，
## 全是误报。这里从工程里 load，才有真实的符号表。
##
## 用法：$GODOT --headless --path . res://tools/check_scripts.tscn
## 退出码：0 全过；1 有脚本编译不过。

const ROOTS := ["res://scripts", "res://tools", "res://tests"]


func _ready() -> void:
	var files: Array[String] = []
	for root in ROOTS:
		_scan(root, files)

	var bad: Array[String] = []
	for f in files:
		if f == "res://tools/check_scripts.gd":
			continue  # 正在跑的这个脚本不能重载（会崩）
		var res := ResourceLoader.load(f)
		# 注意：语法错误的脚本 load() 也可能返回一个"坏"的 GDScript 对象，
		# 所以还要看它能不能实例化 —— 编不过的脚本 can_instantiate() 是 false。
		if res == null:
			bad.append(f)
		elif res is Script and not (res as Script).can_instantiate():
			bad.append(f)

	print("SCRIPTS checked=%d bad=%d" % [files.size(), bad.size()])
	for b in bad:
		print("  BAD " + b)
	get_tree().quit(1 if bad.size() > 0 else 0)


func _scan(path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_scan(path.path_join(sub), out)
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(path.path_join(f))
