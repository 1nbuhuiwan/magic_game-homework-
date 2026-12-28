#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""tools/feishu_docs.py 的离线自检（只用标准库，不联网、不需要真凭证）。

做法：在临时目录里放一个**假的 lark-cli**（一个 Python 脚本，带 shebang 和可执行位），
把它挂到 PATH 最前面，然后真的以子进程方式调用 tools/feishu_docs.py。
假 CLI 会把自己的 argv / cwd / 环境变量记进日志，测试据此断言：

  * 首次运行走 `docs +create`（带 --parent-token / --doc-format markdown / @./相对路径）；
  * **第二次运行走 `docs +update --command overwrite` 且不再 create** —— 这是「URL 稳定」的核心保证；
  * 状态文件记录了 document_id / url，且**绝不包含 app_secret**；
  * --dry-run 完全不调用 lark-cli（既不联网也不需要凭证）；
  * 缺凭证、--only 打错、lark-cli 缺失等情况给出中文报错而不是原始栈。

运行：
    python3 tools/_feishu_docs_test.py
    python3 tools/_feishu_docs_test.py -v
"""

import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(TOOLS_DIR)
TOOL = os.path.join(TOOLS_DIR, "feishu_docs.py")
EXAMPLE_STATE = os.path.join(TOOLS_DIR, "feishu_sync.example.json")


def load_module():
    spec = importlib.util.spec_from_file_location("feishu_docs_under_test", TOOL)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


fs = load_module()


FAKE_CLI = r'''#!/usr/bin/env python3
"""假的 lark-cli，只服务于 tools/_feishu_docs_test.py。"""
import json
import os
import sys

argv = sys.argv[1:]
log_path = os.environ.get("FEISHU_FAKE_LOG")
if log_path:
    record = {
        "argv": argv,
        "cwd": os.getcwd(),
        "has_app_id": bool(os.environ.get("LARKSUITE_CLI_APP_ID")),
        "has_secret": bool(os.environ.get("LARKSUITE_CLI_APP_SECRET")),
        "no_update_notifier": os.environ.get("LARKSUITE_CLI_NO_UPDATE_NOTIFIER"),
        "has_tat": bool(os.environ.get("LARKSUITE_CLI_TENANT_ACCESS_TOKEN")),
    }
    with open(log_path, "a", encoding="utf-8") as handle:
        handle.write(json.dumps(record, ensure_ascii=False) + "\n")


def emit(payload, code=0):
    stream = sys.stderr if code else sys.stdout
    if os.environ.get("FEISHU_FAKE_NOISE"):
        stream.write("lark-cli 提示：发现新版本 v9.9.9\n")
    stream.write(json.dumps(payload, ensure_ascii=False) + "\n")
    sys.exit(code)


if argv[:1] == ["whoami"]:
    # 真 lark-cli 的 whoami 只认 --as，没有 --format（默认输出 JSON）——假 CLI 同样严格，
    # 这样"给 whoami 传了不存在的 flag"这类 bug 会被自检抓到。
    bad = [a for a in argv[1:] if a.startswith("--") and a != "--as"]
    if bad:
        emit({"ok": False, "error": {
            "type": "validation",
            "message": "unknown flag %r for \"lark-cli whoami\"" % bad[0],
            "hint": "run `lark-cli whoami --help` to see valid flags",
        }}, 1)
    configured = bool(
        os.environ.get("LARKSUITE_CLI_APP_ID")
        or os.environ.get("LARKSUITE_CLI_TENANT_ACCESS_TOKEN")
        or os.environ.get("FEISHU_FAKE_CLI_CONFIGURED")
    )
    # 真 whoami 输出的是扁平 JSON（没有 ok/data 信封）
    emit({"identity": "bot", "appId": "cli_fake", "available": configured,
          "tokenStatus": "ready" if configured else "missing"})

if argv[:2] == ["docs", "+create"]:
    emit({
        "ok": True,
        "identity": "bot",
        "data": {
            "document": {
                "document_id": "dox_fake_1",
                "revision_id": 1,
                "url": "https://example.feishu.cn/docx/dox_fake_1",
            },
            "warnings": [],
            "tips": "",
            "permission_grant": {"status": "skipped"},
        },
    })

if argv[:2] == ["docs", "+update"]:
    if os.environ.get("FEISHU_FAKE_UPDATE_FAIL"):
        emit({"ok": False, "error": {
            "type": "api", "subtype": "permission",
            "code": 99991672, "message": "no permission to edit this document",
            "hint": "去开发者后台申请权限",
            "missing_scopes": ["docx:document", "drive:drive"],
            "console_url": "https://open.feishu.cn/app/cli_fake/auth",
        }}, 1)
    emit({
        "ok": True,
        "identity": "bot",
        "data": {
            "document": {"revision_id": 2},
            "result": "partial_success" if os.environ.get("FEISHU_FAKE_PARTIAL") else "success",
            "updated_blocks_count": 42,
            "warnings": ["表格第 3 行被降级为纯文本"],
            "tips": "",
        },
    })

emit({"ok": False, "error": {"type": "cli", "message": "unsupported fake command"}}, 1)
'''


class FeishuDocsTest(unittest.TestCase):
    maxDiff = None

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="feishu-docs-test-")
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.bindir = os.path.join(self.tmp, "bin")
        os.makedirs(self.bindir)
        self.log = os.path.join(self.tmp, "cli.log")
        self.state = os.path.join(self.tmp, "state.json")
        fake = os.path.join(self.bindir, "lark-cli")
        with open(fake, "w", encoding="utf-8") as handle:
            handle.write(FAKE_CLI)
        os.chmod(fake, 0o755)

    # ---- 辅助 ---------------------------------------------------------- #

    def run_tool(self, *args, env=None, path=None):
        # PATH 里必须保留 python3（假 lark-cli 的 shebang 是 /usr/bin/env python3）
        default_path = os.pathsep.join(
            [self.bindir, os.path.dirname(sys.executable), "/usr/bin", "/bin"]
        )
        child_env = {
            "PATH": path if path is not None else default_path,
            "HOME": self.tmp,
            "PYTHONIOENCODING": "utf-8",
        }
        child_env.update(env or {})
        return subprocess.run(
            [sys.executable, TOOL, *args],
            cwd=REPO_ROOT,
            env=child_env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=120,
        )

    def clear_log(self):
        if os.path.exists(self.log):
            os.remove(self.log)

    def creds(self, **extra):
        env = {
            "LARKSUITE_CLI_APP_ID": "cli_fake_app",
            "LARKSUITE_CLI_APP_SECRET": "super-secret-value",
            "FEISHU_FOLDER_TOKEN": "fld_test_folder",
            "FEISHU_FAKE_LOG": self.log,
        }
        env.update(extra)
        return env

    def cli_calls(self):
        if not os.path.exists(self.log):
            return []
        with open(self.log, "r", encoding="utf-8") as handle:
            return [json.loads(line) for line in handle if line.strip()]

    def state_json(self):
        with open(self.state, "r", encoding="utf-8") as handle:
            return json.load(handle)

    def state_raw(self):
        with open(self.state, "r", encoding="utf-8") as handle:
            return handle.read()

    def commands(self, calls):
        return [" ".join(call["argv"]) for call in calls]

    # ---- 1. 纯函数 ------------------------------------------------------ #

    def test_extract_title_and_inline_cleanup(self):
        md = "# 交接文档 · 2026-10-09\n\n正文\n## 二级不算标题\n"
        self.assertEqual(fs.extract_title(md), "交接文档 · 2026-10-09")
        self.assertEqual(fs.extract_title("# **加粗**标题\n"), "加粗标题")
        self.assertEqual(fs.extract_title("# [链接](http://x) 标题\n"), "链接 标题")
        self.assertEqual(fs.extract_title("没有标题\n", fallback="HANDOFF.md"), "HANDOFF.md")

    def test_extract_json_tolerates_noise_and_errors(self):
        self.assertEqual(fs.extract_json('{"ok": true, "data": {"a": 1}}'), {"ok": True, "data": {"a": 1}})
        noisy = 'lark-cli 提示：发现新版本\n{"ok": true, "data": {"b": 2}}\n'
        self.assertEqual(fs.extract_json(noisy), {"ok": True, "data": {"b": 2}})
        self.assertIsNone(fs.extract_json("完全不是 json"))
        self.assertIsNone(fs.extract_json(""))

    def test_build_commands_shape(self):
        create = fs.cmd_create_args("docs/design/玩法教学.md", "玩法教学", "fld_x", "bot")
        self.assertEqual(create[:2], ["docs", "+create"])
        self.assertIn("--doc-format", create)
        self.assertIn("markdown", create)
        self.assertIn("@./docs/design/玩法教学.md", create)
        self.assertIn("--parent-token", create)
        self.assertIn("fld_x", create)
        update = fs.cmd_update_args("https://x/docx/abc", "HANDOFF.md", "overwrite", "bot")
        self.assertEqual(update[:2], ["docs", "+update"])
        self.assertIn("overwrite", update)
        self.assertIn("--doc", update)

    def test_resolve_docs_only_filter(self):
        class Args:
            only = None
            docs = None

        args = Args()
        self.assertEqual(len(fs.resolve_docs(args, {})), 13)
        args.only = ["HANDOFF.md"]
        self.assertEqual(fs.resolve_docs(args, {}), ["HANDOFF.md"])
        args.only = ["游戏说明.md"]
        self.assertEqual(fs.resolve_docs(args, {}), ["docs/design/游戏说明.md"])
        args.only = ["不存在的文件.md"]
        with self.assertRaises(fs.ToolError) as ctx:
            fs.resolve_docs(args, {})
        self.assertIn("没匹配到", str(ctx.exception))

    def test_rejects_non_https_token_endpoint(self):
        """安全审查 S2：动态 URL 只允许 https，file:// / http:// 一律拒绝。"""
        fs = load_module()
        for bad in ("file:///etc/passwd", "http://open.feishu.cn/x", "ftp://x/y"):
            with self.assertRaises(fs.ToolError) as ctx:
                fs.fetch_tenant_access_token("id", "secret", endpoint=bad)
            self.assertIn("https", str(ctx.exception))

    # ---- 2. dry-run ----------------------------------------------------- #

    def test_dry_run_needs_no_credentials_and_never_calls_cli(self):
        proc = self.run_tool("--dry-run", "--state", self.state)
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertEqual(self.cli_calls(), [], "dry-run 不应该调用 lark-cli")
        self.assertFalse(os.path.exists(self.state), "dry-run 不应该写状态文件")
        for name in ("docs/design/玩法教学.md", "docs/design/游戏说明.md", "docs/design/关卡设计手册.md",
                     "docs/art/角色美术标准.md", "HANDOFF.md"):
            self.assertIn(name, out)
        self.assertIn("新建", out)
        self.assertIn("docs +create", out)
        self.assertIn("未指定 —— 会建在默认位置", out)
        self.assertIn("--parent-position my_library", out)

    def test_dry_run_shows_update_command_when_state_exists(self):
        first = self.run_tool("--only", "HANDOFF.md", "--state", self.state, env=self.creds())
        self.assertEqual(first.returncode, 0, first.stderr.decode("utf-8"))
        self.clear_log()
        proc = self.run_tool("--dry-run", "--only", "HANDOFF.md", "--state", self.state,
                             env=self.creds())
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertEqual(self.cli_calls(), [])
        self.assertIn("刷新（overwrite）", out)
        self.assertIn("docs +update", out)
        self.assertIn("dox_fake_1", out)

    # ---- 3. 端到端：新建 -> 刷新 ---------------------------------------- #

    def test_first_run_creates_then_second_run_updates_same_document(self):
        first = self.run_tool("--only", "HANDOFF.md", "--state", self.state, env=self.creds())
        out1 = first.stdout.decode("utf-8")
        self.assertEqual(first.returncode, 0, first.stderr.decode("utf-8"))
        calls1 = self.cli_calls()
        self.assertEqual(len(calls1), 1, self.commands(calls1))
        create = calls1[0]
        self.assertEqual(create["argv"][:2], ["docs", "+create"])
        self.assertIn("--doc-format", create["argv"])
        self.assertIn("@./HANDOFF.md", create["argv"])
        self.assertIn("--parent-token", create["argv"])
        self.assertIn("fld_test_folder", create["argv"])
        self.assertIn("--as", create["argv"])
        self.assertIn("bot", create["argv"])
        self.assertIn("--title", create["argv"])
        self.assertIn("交接文档 · 2026-10-09", create["argv"])
        self.assertTrue(create["has_secret"], "app_secret 应通过环境变量传给 CLI")
        self.assertEqual(create["no_update_notifier"], "1", "应静音 CLI 的更新提示，保持 stdout 干净")
        self.assertIn("新建", out1)

        state = self.state_json()
        entry = state["documents"]["HANDOFF.md"]
        self.assertEqual(entry["document_id"], "dox_fake_1")
        self.assertEqual(entry["url"], "https://example.feishu.cn/docx/dox_fake_1")
        self.assertNotIn("super-secret-value", self.state_raw(), "状态文件绝不能含 app_secret")

        self.clear_log()
        second = self.run_tool("--only", "HANDOFF.md", "--state", self.state, env=self.creds())
        out2 = second.stdout.decode("utf-8")
        self.assertEqual(second.returncode, 0, second.stderr.decode("utf-8"))
        calls2 = self.cli_calls()
        self.assertEqual(len(calls2), 1, self.commands(calls2))
        update = calls2[0]["argv"]
        self.assertEqual(update[:2], ["docs", "+update"], "第二次必须是 update，不能重新 create")
        self.assertIn("--command", update)
        self.assertIn("overwrite", update)
        self.assertIn("https://example.feishu.cn/docx/dox_fake_1", update, "应更新同一篇文档 URL")
        self.assertIn("@./HANDOFF.md", update)
        self.assertIn("刷新", out2)

        state2 = self.state_json()
        self.assertEqual(state2["documents"]["HANDOFF.md"]["document_id"], "dox_fake_1")
        self.assertEqual(state2["documents"]["HANDOFF.md"]["revision_id"], 2)
        self.assertEqual(len(state2["documents"]), 1, "只同步一篇时不应写入别的记录")

    def test_append_mode_and_recreate(self):
        self.run_tool("--only", "HANDOFF.md", "--state", self.state, env=self.creds())
        self.clear_log()
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state, "--mode", "append",
                             env=self.creds())
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("append", self.cli_calls()[0]["argv"])
        self.clear_log()
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state, "--recreate",
                             env=self.creds())
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertEqual(self.cli_calls()[0]["argv"][:2], ["docs", "+create"])

    def test_tolerates_noisy_stdout(self):
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state,
                             env=self.creds(FEISHU_FAKE_NOISE="1"))
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("新建", proc.stdout.decode("utf-8"))

    def test_partial_success_is_reported_but_not_fatal(self):
        self.run_tool("--only", "HANDOFF.md", "--state", self.state, env=self.creds())
        self.clear_log()
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state,
                             env=self.creds(FEISHU_FAKE_PARTIAL="1"))
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("部分成功", out)
        self.assertIn("飞书返回警告", out)

    # ---- 3b. 指定账号 / 指定位置 ---------------------------------------- #

    def test_as_user_works_without_app_credentials(self):
        """--as user 走浏览器登录态，不应该强制要求 app_id/app_secret。"""
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state, "--as", "user",
            env={"FEISHU_FAKE_LOG": self.log, "FEISHU_FOLDER_TOKEN": "fld_my_folder"},
        )
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        argv = self.cli_calls()[0]["argv"]
        self.assertIn("--as", argv)
        self.assertIn("user", argv)
        self.assertIn("--parent-token", argv)
        self.assertIn("fld_my_folder", argv)
        self.assertFalse(self.cli_calls()[0]["has_secret"])

    def test_config_file_pins_identity_and_folder(self):
        config_path = os.path.join(self.tmp, "sync.config.json")
        with open(config_path, "w", encoding="utf-8") as handle:
            json.dump(
                {"as": "user", "folder_token": "fld_from_config", "docs": ["HANDOFF.md"]},
                handle,
                ensure_ascii=False,
            )
        proc = self.run_tool("--config", config_path, "--state", self.state,
                             env={"FEISHU_FAKE_LOG": self.log})
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("HANDOFF.md", out)
        self.assertNotIn("docs/design/玩法教学.md", out, "配置文件里的 docs 应替换默认清单")
        argv = self.cli_calls()[0]["argv"]
        self.assertIn("user", argv)
        self.assertIn("fld_from_config", argv)

    def test_env_as_and_folder_token(self):
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state,
            env={
                "FEISHU_FAKE_LOG": self.log,
                "FEISHU_AS": "user",
                "FEISHU_FOLDER_TOKEN": "fld_from_env",
            },
        )
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        argv = self.cli_calls()[0]["argv"]
        self.assertIn("user", argv)
        self.assertIn("fld_from_env", argv)

    def test_cli_flag_beats_config(self):
        config_path = os.path.join(self.tmp, "sync.config.json")
        with open(config_path, "w", encoding="utf-8") as handle:
            json.dump({"as": "user", "folder_token": "fld_cfg"}, handle)
        proc = self.run_tool(
            "--config", config_path, "--only", "HANDOFF.md", "--state", self.state,
            "--as", "bot", "--parent-token", "fld_flag",
            env=self.creds(),
        )
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        argv = self.cli_calls()[0]["argv"]
        self.assertIn("bot", argv)
        self.assertNotIn("user", argv)
        self.assertIn("fld_flag", argv)
        self.assertNotIn("fld_cfg", argv)

    def test_dry_run_reports_identity_and_position(self):
        proc = self.run_tool("--dry-run", "--only", "HANDOFF.md", "--state", self.state,
                             env=self.creds())
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("身份 :", out)
        self.assertIn("bot（应用身份", out)
        self.assertIn("位置 :", out)
        self.assertIn("fld_test_folder", out)
        self.assertIn("--as bot", out)

    def test_check_reports_identity_and_position(self):
        proc = self.run_tool("--check", "--state", self.state, "--as", "user",
                             env=self.creds())
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("你本人账号", out)
        self.assertIn("fld_test_folder", out)

    def test_parent_position_for_my_library(self):
        """--parent-position my_library：不用 folder token 也能指定位置（我的空间）。"""
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state, "--as", "user",
            "--parent-position", "my_library",
            env={"FEISHU_FAKE_LOG": self.log},
        )
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        argv = self.cli_calls()[0]["argv"]
        self.assertIn("--parent-position", argv)
        self.assertIn("my_library", argv)
        self.assertNotIn("--parent-token", argv, "两者互斥，不应同时传")

    def test_parent_token_and_position_are_mutually_exclusive(self):
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state, "--as", "user",
            "--parent-position", "my_library", "--parent-token", "fld_x",
            env={"FEISHU_FAKE_LOG": self.log},
        )
        err = proc.stderr.decode("utf-8")
        self.assertEqual(proc.returncode, 1)
        self.assertIn("互斥", err)
        self.assertEqual(self.cli_calls(), [])

    # ---- 4b. 凭证来源（真机踩过的坑）------------------------------------- #

    def test_uses_cli_config_when_env_credentials_absent(self):
        """没有环境变量凭证、但 lark-cli 自己已配置时应照常工作（真机回归）。"""
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state,
            env={"FEISHU_FAKE_LOG": self.log, "FEISHU_FAKE_CLI_CONFIGURED": "1",
                 "FEISHU_FOLDER_TOKEN": "fld_cfg"},
        )
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("使用 lark-cli 自己已配置的凭证", out)
        self.assertEqual(self.cli_calls()[-1]["argv"][:2], ["docs", "+create"])

    def test_preset_tenant_token_is_passed_through(self):
        """已给 TAT 时不再重复换取，且不再传 app_secret（v1.0.98 的坏路径）。"""
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state,
            env={"FEISHU_FAKE_LOG": self.log,
                 "LARKSUITE_CLI_APP_ID": "cli_fake_app",
                 "LARKSUITE_CLI_TENANT_ACCESS_TOKEN": "t-preset",
                 "FEISHU_FOLDER_TOKEN": "fld_x"},
        )
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        call = self.cli_calls()[-1]
        self.assertTrue(call["has_tat"], "应把 TAT 传给子进程")
        self.assertFalse(call["has_secret"], "不应再传 app_secret")

    def test_token_exchange_falls_back_when_unreachable(self):
        """换 TAT 失败时不能崩：退回直接把 app_secret 交给 CLI 并提示。"""
        proc = self.run_tool(
            "--only", "HANDOFF.md", "--state", self.state,
            env=dict(self.creds(), FEISHU_TOKEN_ENDPOINT="http://127.0.0.1:9/"),
        )
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("回退为直接把 app_secret", out)
        self.assertTrue(self.cli_calls()[-1]["has_secret"])

    # ---- 4. 报错路径 ---------------------------------------------------- #
    def test_missing_credentials_gives_chinese_guidance(self):
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state)
        err = proc.stderr.decode("utf-8")
        self.assertEqual(proc.returncode, 1)
        self.assertIn("LARKSUITE_CLI_APP_ID", err)
        self.assertIn("LARKSUITE_CLI_APP_SECRET", err)
        self.assertIn("feishu_docs.py --dry-run", err)
        self.assertNotIn("Traceback", err)
        self.assertEqual(self.cli_calls(), [], "缺凭证时不应该调用 lark-cli")
        self.assertFalse(os.path.exists(self.state))

    def test_missing_cli_gives_install_hint(self):
        empty = os.path.join(self.tmp, "empty-bin")
        os.makedirs(empty, exist_ok=True)
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state,
                             env=self.creds(), path=empty)
        err = proc.stderr.decode("utf-8")
        self.assertEqual(proc.returncode, 1)
        self.assertIn("找不到 lark-cli", err)
        self.assertIn("npx @larksuite/cli@latest install", err)
        self.assertNotIn("Traceback", err)

    def test_wrong_only_target_is_refused(self):
        proc = self.run_tool("--only", "并不存在的.md", "--state", self.state, env=self.creds())
        err = proc.stderr.decode("utf-8")
        self.assertEqual(proc.returncode, 1)
        self.assertIn("没匹配到", err)
        self.assertEqual(self.cli_calls(), [])

    def test_cli_error_envelope_is_surfaced(self):
        self.run_tool("--only", "HANDOFF.md", "--state", self.state, env=self.creds())
        self.clear_log()
        proc = self.run_tool("--only", "HANDOFF.md", "--state", self.state,
                             env=self.creds(FEISHU_FAKE_UPDATE_FAIL="1"))
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 1)
        self.assertIn("no permission to edit this document", out)
        self.assertIn("docx:document", out)
        self.assertIn("去开发者后台开通权限", out)
        self.assertIn("缺少权限", out)
        self.assertIn("docx:document", out)
        self.assertIn("https://open.feishu.cn/app/cli_fake/auth", out)
        self.assertIn("失败", out)

    def test_check_command_runs_whoami(self):
        proc = self.run_tool("--check", "--state", self.state, env=self.creds())
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        self.assertIn("lark-cli", out)
        self.assertIn("fld_test_folder", out)
        argv = self.cli_calls()[0]["argv"]
        self.assertEqual(argv[0], "whoami")
        # whoami 只接受 --as，传 --format 会被真 CLI 拒绝（回归：曾经就是这么写错的）
        self.assertNotIn("--format", argv)
        self.assertLessEqual(len(argv), 3, argv)
        self.assertFalse(os.path.exists(self.state), "--check 不应该写状态文件")

    def test_check_works_when_identity_is_auto(self):
        """没有应用凭证、也没指定 --as 时，whoami 不应被塞进 --as 参数。"""
        proc = self.run_tool("--check", "--state", self.state,
                             env={"FEISHU_FAKE_LOG": self.log})
        self.assertEqual(proc.returncode, 0, proc.stderr.decode("utf-8"))
        argv = self.cli_calls()[0]["argv"]
        self.assertEqual(argv, ["whoami"], argv)

    # ---- 5. 交付物一致性 ------------------------------------------------ #

    def test_example_state_file_is_valid_and_gitignored(self):
        self.assertTrue(os.path.exists(EXAMPLE_STATE), "缺少 tools/feishu_sync.example.json")
        with open(EXAMPLE_STATE, "r", encoding="utf-8") as handle:
            example = json.load(handle)
        self.assertIn("documents", example)
        self.assertIn("document_id", json.dumps(example, ensure_ascii=False))
        self.assertNotIn("secret", json.dumps(example, ensure_ascii=False).lower())

        with open(os.path.join(REPO_ROOT, ".gitignore"), "r", encoding="utf-8") as handle:
            ignored = [line.strip() for line in handle]
        self.assertIn("tools/feishu_sync.json", ignored,
                      ".gitignore 必须忽略本地状态文件（里面含文档 token）")


if __name__ == "__main__":
    unittest.main(verbosity=2 if "-v" in sys.argv else 1)
