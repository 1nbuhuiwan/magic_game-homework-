# Mage Odyssey —— 常用命令入口。macOS / Linux 直接 make；Windows 建议用 git-bash。
#
#   make run        起游戏
#   make test       跑全部自动测试
#   make check      跑全部静态检查（术语 / 文档引用 / 风格 / 脚本编译）
#   make ci         check + test（CI 跑的就是这一条）
#   make test-one SUITE=forest   只跑一个套件
#   make import     重新导入资源（首次 clone、换机器、换了 Godot 版本）
#   make terms      术语一致性检查（改了文档就跑一次）

GODOT ?= /Applications/Godot.app/Contents/MacOS/Godot
FRAMES ?= 6000

.PHONY: help run import test test-one baseline shots terms docs-check style lint-scripts check ci

help:            ## 列出所有目标
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

run:             ## 用引擎直接跑游戏
	$(GODOT) --path .

import:          ## 重新导入资源（首次 clone / 换机器）
	$(GODOT) --headless --path . --import

test:            ## 跑全部自动测试（Godot 套件 + Python 单测）
	TEST_FRAMES=$(FRAMES) GODOT_BIN="$(GODOT)" bash tests/run.sh

test-one:        ## 只跑一个套件: make test-one SUITE=forest
	TEST_FRAMES=$(FRAMES) GODOT_BIN="$(GODOT)" bash tests/run.sh $(SUITE)

baseline:        ## 改完测试后重写基线
	GODOT_BIN="$(GODOT)" bash tests/run.sh --update-baseline

terms:           ## 术语一致性检查（一项工作一种说法，以 GLOSSARY 为准）
	python3 tools/check_terms.py

docs-check:      ## 文档引用检查（链接 / res:// 路径 / 索引不漏）
	python3 tools/check_docs.py

style:           ## 代码与文档风格检查（BOM/CRLF/行尾空白/末尾换行）
	python3 tools/check_style.py

lint-scripts:    ## 编译检查：工程里每个 .gd 都真编译一遍
	$(GODOT) --headless --path . res://tools/check_scripts.tscn

ci-pins:         ## CI 的 action 必须 pin 到 commit SHA（安全审查 S1）
	python3 tools/check_ci_pins.py

check: terms docs-check style lint-scripts ci-pins  ## 全部静态检查，一条命令

ci: check test   ## CI 入口：静态检查 + 全量测试

shots:           ## 重新生成 docs/ 下的截图（会写仓库，慎用）
	$(GODOT) --path . res://tools/_uishot.tscn
	$(GODOT) --path . res://tools/_mapshot.tscn
	$(GODOT) --path . res://tools/_mapedge.tscn
