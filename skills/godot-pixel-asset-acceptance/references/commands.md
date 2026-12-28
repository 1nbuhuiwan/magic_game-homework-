# 参考命令（美术验收）

## 盘点图片（只读）
```bash
# 用项目 venv 里的 Pillow 打印尺寸/模式/透明 bbox
.venv-art/bin/python - <<'PY'
import glob
from PIL import Image
for p in sorted(glob.glob('assets/sprites/temple/gates/*.png')):
    im = Image.open(p)
    print(p, im.size, im.mode, im.getbbox())
PY
```

## 导入与检查
```bash
make import                                                   # 生成 .import / .godot 缓存
make check                                                    # 文档引用/风格/脚本编译
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tools/check_scripts.tscn
```

## 跑相关套件与基线
```bash
make test-one SUITE=temple_gate
make baseline        # 仅当断言数变化
make test            # 全量（无头）
```

## 临时实机截图探针（用完删除）
- 探针脚本放 `tools/_<name>.gd` + 同名 `.tscn`，截图写 `user://<name>.png`（`img.save_png(ProjectSettings.globalize_path("user://..."))` 仅用于非 headless 的 `--path .` 截图探针；**测试**里一律用 `Shot.shot`）。
- 交付前删除探针（含 Godot 生成的 `.gd.uid`）。
