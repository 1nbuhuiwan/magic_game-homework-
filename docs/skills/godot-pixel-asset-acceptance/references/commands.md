# 常用命令（macOS）

GODOT=/Applications/Godot.app/Contents/MacOS/Godot

# 导入
$GODOT --headless --path . --import

# 森林截图（会写 user://forest_new.png）
perl -e 'alarm 40; exec @ARGV' "$GODOT" --path . res://tests/suites/forest_level_test.tscn

# UI 截图（如果有 _uishot）
perl -e 'alarm 40; exec @ARGV' "$GODOT" --path . res://tools/_uishot.tscn

# 怪物契约测试（298 PASS 基线）
$GODOT --headless --path . res://tests/suites/monster_contract_test.tscn

# 全量测试
for t in _skeleton _shark _swamp _dim _shop _melee _prog _debug _bullet _temple; do
  $GODOT --headless --path . "res://tools/$t.tscn"
done

# 只 stage 自己的文件（不要 git add -A）
git status --short
git add <具体文件>
git commit -m "<说明>"
