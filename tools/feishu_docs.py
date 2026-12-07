#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""飞书云文档发布/刷新工具（薄封装官方 lark-cli）。

和早期"自己拼 OpenAPI"的方案不同：**Markdown → 飞书新版文档（docx）的实际工作交给飞书官方命令行
工具 lark-cli**（`docs +create` / `docs +update --command overwrite`），本脚本只负责：

  1. 记住每个 md 对应的 document_id（tools/feishu_sync.json，已 gitignore）→ **重复运行更新同一篇，URL 稳定**；
  2. 批量循环、按文件过滤、清晰的中文报错；
  3. --dry-run：不联网、不需要凭证，打印每篇将要执行的命令。

凭证沿用你原来的三件套（都从环境变量读，绝不落盘到被 git 跟踪的文件）：
    LARKSUITE_CLI_APP_ID   ↔ 飞书自建应用 App ID
    LARKSUITE_CLI_APP_SECRET ↔ App Secret
    FEISHU_FOLDER_TOKEN    ↔ 目标文件夹 / 知识库节点 token（传给 --parent-token）

lark-cli 官方文档：https://github.com/larksuite/cli
本工具的说明文档：docs/飞书同步说明.md

用法：
    python3 tools/feishu_docs.py --dry-run          # 不联网，看每篇要跑什么命令
    python3 tools/feishu_docs.py --check            # 只自检环境（lark-cli / 凭证 / 身份）
    python3 tools/feishu_docs.py                    # 真同步（首次新建、之后刷新）
    python3 tools/feishu_docs.py --only HANDOFF.md  # 只同步一篇
    python3 tools/feishu_docs.py --recreate --only HANDOFF.md   # 丢掉记录，新建一篇

只依赖 Python 标准库。
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_STATE_PATH = os.path.join(REPO_ROOT, "tools", "feishu_sync.json")
STATE_VERSION = 1

#: 默认要发布的 Markdown（相对仓库根目录）
DEFAULT_DOCS = (
    "docs/design/玩法教学.md",
    "docs/design/游戏说明.md",
    "docs/design/关卡设计手册.md",
    "docs/art/角色美术标准.md",
    "docs/art/怪物美术标准.md",
    "docs/art/森林环境美术标准.md",
    "docs/art/guardians/00-护法总则.md",
    "docs/art/guardians/01-树木护法.md",
    "docs/art/guardians/02-高阶魔法护法.md",
    "docs/art/guardians/03-灵魂护法.md",
    "docs/art/guardians/04-不死护法.md",
    "docs/art/halls/魔法殿堂美术标准.md",
    "HANDOFF.md",
)

CLI_NAME = "lark-cli"
CLI_TIMEOUT = 300  # 秒；超长文档导入会慢

#: 静音官方 CLI 的更新/技能提示，避免污染 stdout 的 JSON
QUIET_ENV = {
    "LARKSUITE_CLI_NO_UPDATE_NOTIFIER": "1",
    "LARKSUITE_CLI_NO_SKILLS_NOTIFIER": "1",
}

_RE_HEADING1 = re.compile(r"^#\s+(.*?)\s*#*\s*$")
_RE_INLINE_LINK = re.compile(r"!?\[([^\]]*)\]\([^)]*\)")
_RE_INLINE_CODE = re.compile(r"`([^`]*)`")


# --------------------------------------------------------------------------- #
# 错误
# --------------------------------------------------------------------------- #


class ToolError(Exception):
    """可读的中文错误（不打印原始栈）。"""


class CliError(ToolError):
    """lark-cli 调用失败。"""


# --------------------------------------------------------------------------- #
# 文本工具
# --------------------------------------------------------------------------- #


def clean_inline(text):
    out = _RE_INLINE_LINK.sub(r"\1", text or "")
    out = _RE_INLINE_CODE.sub(r"\1", out)
    return out.replace("**", "").replace("__", "").replace("*", "").replace("`", "").strip()


def extract_title(markdown, fallback="未命名文档"):
    """取第一个一级标题作为文档标题（和飞书导入的直觉一致）。"""
    for line in (markdown or "").splitlines():
        match = _RE_HEADING1.match(line)
        if match:
            title = clean_inline(match.group(1))
            if title:
                return title
    return fallback


def extract_json(text):
    """从 CLI 输出里抠出 JSON 信封（官方 CLI 可能先打印提示行）。"""
    if not text:
        return None
    text = text.strip()
    try:
        return json.loads(text)
    except ValueError:
        pass
    decoder = json.JSONDecoder()
    index = 0
    while True:
        start = text.find("{", index)
        if start < 0:
            return None
        try:
            return decoder.raw_decode(text[start:])[0]
        except ValueError:
            index = start + 1


def utc_now():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


# --------------------------------------------------------------------------- #
# 状态文件：md -> document_id
# --------------------------------------------------------------------------- #


def load_state(path):
    if not os.path.exists(path):
        return {"version": STATE_VERSION, "documents": {}}
    try:
        with open(path, "r", encoding="utf-8") as handle:
            data = json.load(handle)
    except ValueError as exc:
        raise ToolError("状态文件不是合法 JSON：%s（%s）" % (path, exc))
    if not isinstance(data, dict):
        raise ToolError("状态文件格式不对（顶层应为对象）：%s" % path)
    data.setdefault("version", STATE_VERSION)
    data.setdefault("documents", {})
    if not isinstance(data["documents"], dict):
        raise ToolError("状态文件 documents 字段应为对象：%s" % path)
    return data


def save_state(path, state):
    directory = os.path.dirname(os.path.abspath(path))
    if directory and not os.path.isdir(directory):
        os.makedirs(directory, exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as handle:
        json.dump(state, handle, ensure_ascii=False, indent=2, sort_keys=True)
        handle.write("\n")
    os.replace(tmp, path)


# --------------------------------------------------------------------------- #
# 读文件 / 配置 / 凭证
# --------------------------------------------------------------------------- #


def read_markdown(rel_path):
    full = rel_path if os.path.isabs(rel_path) else os.path.join(REPO_ROOT, rel_path)
    if not os.path.isfile(full):
        raise ToolError("找不到文件：%s" % rel_path)
    with open(full, "r", encoding="utf-8") as handle:
        return handle.read()


def load_config(path):
    if not path:
        return {}
    if not os.path.exists(path):
        raise ToolError("配置文件不存在：%s" % path)
    try:
        with open(path, "r", encoding="utf-8") as handle:
            data = json.load(handle)
    except ValueError as exc:
        raise ToolError("配置文件不是合法 JSON：%s（%s）" % (path, exc))
    if not isinstance(data, dict):
        raise ToolError("配置文件顶层应为对象：%s" % path)
    return data


def resolve_docs(args, config):
    docs = list(config.get("docs") or DEFAULT_DOCS)
    docs.extend(args.docs or [])
    seen, result = set(), []
    for item in docs:
        item = str(item).strip()
        if not item or item in seen:
            continue
        seen.add(item)
        result.append(item)
    if not args.only:
        return result
    wanted = []
    for pattern in args.only:
        matched = [
            d
            for d in result
            if os.path.basename(d) == pattern
            or d == pattern
            or d.endswith("/" + pattern)
            or pattern in os.path.basename(d)
        ]
        if not matched:
            raise ToolError(
                "--only %s 没匹配到任何文档；可选项：%s" % (pattern, "、".join(result))
            )
        for item in matched:
            if item not in wanted:
                wanted.append(item)
    return wanted


def read_credentials(environ=None, required=True):
    env = os.environ if environ is None else environ
    app_id = (env.get("LARKSUITE_CLI_APP_ID") or "").strip()
    app_secret = (env.get("LARKSUITE_CLI_APP_SECRET") or "").strip()
    folder_token = (env.get("FEISHU_FOLDER_TOKEN") or "").strip()
    if required and (not app_id or not app_secret):
        raise ToolError(
            "缺少应用凭证环境变量：%s\n\n"
            "官方 lark-cli 直接从环境变量读凭证（也可用 lark-cli auth login 走浏览器授权）：\n"
            "    export LARKSUITE_CLI_APP_ID=\"cli_xxxxxxxx\"\n"
            "    export LARKSUITE_CLI_APP_SECRET=\"xxxxxxxx\"\n"
            "    export FEISHU_FOLDER_TOKEN=\"fld_xxxxxxxx\"   # 可选：文档放哪个文件夹/知识库节点\n\n"
            "想让文档直接进**你本人**的云空间，就先跑一次 `lark-cli auth login`（浏览器授权），\n"
            "然后加 `--as user` —— 这条路径不需要上面两个应用凭证变量。\n\n"
            "配置步骤见 docs/飞书同步说明.md。\n"
            "只想看将执行哪些命令、不联网、不需要凭证时：\n"
            "    python3 tools/feishu_docs.py --dry-run"
            % "、".join(
                name
                for name, value in (
                    ("LARKSUITE_CLI_APP_ID", app_id),
                    ("LARKSUITE_CLI_APP_SECRET", app_secret),
                )
                if not value
            )
        )
    return {"app_id": app_id, "app_secret": app_secret, "folder_token": folder_token}


def find_cli():
    return shutil.which(CLI_NAME)


def require_cli():
    path = find_cli()
    if path:
        return path
    raise ToolError(
        "找不到 %s，请先安装飞书官方命令行工具：\n"
        "    npx @larksuite/cli@latest install\n\n"
        "安装后可执行文件通常落在 ~/.local/bin 或 npm 全局 bin，确认它在 PATH 里。\n"
        "注意：若在受限沙箱里跑 npm 会被拒绝写 ~/.npm 缓存（报 EPERM），"
        "请在普通终端里安装。\n"
        "参考：https://github.com/larksuite/cli"
        % CLI_NAME
    )


TOKEN_ENDPOINT_DEFAULT = (
    "https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal"
)

#: 换来的 tenant_access_token 在本进程内缓存，(app_id, endpoint) -> (token, 过期时间)
_TAT_CACHE = {}


def fetch_tenant_access_token(app_id, app_secret, endpoint=None, timeout=20.0):
    """用 app_id/app_secret 换 tenant_access_token（标准库实现，带进程内缓存）。

    v1.0.98 实测：直接给 CLI 传 LARKSUITE_CLI_APP_ID + LARKSUITE_CLI_APP_SECRET 会报
    「no access token available for bot」；改成传 APP_ID + LARKSUITE_CLI_TENANT_ACCESS_TOKEN 才通。
    换 token 的地址可用 FEISHU_TOKEN_ENDPOINT 覆盖（Lark 国际版 / 私有化部署 / 自检）。
    """
    url = endpoint or os.environ.get("FEISHU_TOKEN_ENDPOINT") or TOKEN_ENDPOINT_DEFAULT
    # 安全审查 S2：动态 URL 只允许 https（urllib 支持 file://，被注入会变成读本地文件）
    if not url.startswith("https://"):
        raise ToolError("只允许 https:// 的 token 端点：%s" % url)
    now = time.time()
    cached = _TAT_CACHE.get((app_id, url))
    if cached and cached[1] - 60 > now:
        return cached[0]
    body = json.dumps({"app_id": app_id, "app_secret": app_secret}).encode("utf-8")
    request = urllib.request.Request(url, data=body, method="POST")
    request.add_header("Content-Type", "application/json; charset=utf-8")
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            payload = json.loads(response.read().decode("utf-8", "replace") or "{}")
    except (urllib.error.URLError, OSError, ValueError) as exc:
        raise ToolError("换取 tenant_access_token 失败：%s" % exc)
    if payload.get("code") != 0:
        raise ToolError(
            "换取 tenant_access_token 失败：code=%s msg=%s（检查 App ID / App Secret）"
            % (payload.get("code"), payload.get("msg"))
        )
    token = payload.get("tenant_access_token")
    if not token:
        raise ToolError("换取 tenant_access_token 失败：响应里没有 tenant_access_token")
    _TAT_CACHE[(app_id, url)] = (token, now + int(payload.get("expire") or 7200))
    return token


def cli_credentials_available(env=None):
    """lark-cli 自己是否已有可用凭证（config init / auth login 之后就是 True）。"""
    returncode, stdout, stderr = run_cli(["whoami"], env=env or build_env(None))
    if returncode != 0:
        return False
    obj = extract_json(stdout)
    return bool(isinstance(obj, dict) and obj.get("available"))


def build_env(credentials=None, log=None):
    """构造子进程环境。

    有 app_id/app_secret 时：先换成 tenant_access_token 再传给 CLI
    （实测 v1.0.98 直接传 APP_SECRET 会拿不到 token）；换不到就退回直接传，并提示。
    没有环境变量凭证时：什么都不注入，让 CLI 用它自己的 config / 登录态。
    """
    env = dict(os.environ)
    env.update(QUIET_ENV)
    app_id = (credentials or {}).get("app_id")
    app_secret = (credentials or {}).get("app_secret")
    if not (app_id and app_secret):
        # 别把 shell 里可能存在的坏组合留给子进程
        env.pop("LARKSUITE_CLI_APP_SECRET", None)
        if app_id:
            env["LARKSUITE_CLI_APP_ID"] = app_id
        return env
    env["LARKSUITE_CLI_APP_ID"] = app_id
    if env.get("LARKSUITE_CLI_TENANT_ACCESS_TOKEN"):
        env.pop("LARKSUITE_CLI_APP_SECRET", None)
        return env
    try:
        env["LARKSUITE_CLI_TENANT_ACCESS_TOKEN"] = fetch_tenant_access_token(app_id, app_secret)
        env.pop("LARKSUITE_CLI_APP_SECRET", None)
    except ToolError as exc:
        if log:
            log("      · %s；回退为直接把 app_secret 交给 CLI（该路径在 v1.0.98 可能失效）" % exc)
        env["LARKSUITE_CLI_APP_SECRET"] = app_secret
    return env


# --------------------------------------------------------------------------- #
# 调用 lark-cli
# --------------------------------------------------------------------------- #


def run_cli(args, env=None, cwd=None, check=False):
    """跑一次 lark-cli，返回 (returncode, stdout, stderr)。"""
    cli = find_cli() or CLI_NAME
    cmd = [cli] + list(args)
    try:
        proc = subprocess.run(
            cmd,
            cwd=cwd or REPO_ROOT,
            env=env or build_env(),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=CLI_TIMEOUT,
        )
    except subprocess.TimeoutExpired:
        raise CliError("lark-cli 执行超时（>%ds）：%s" % (CLI_TIMEOUT, " ".join(args)))
    except OSError as exc:
        raise CliError("无法执行 lark-cli：%s" % exc)
    out = proc.stdout.decode("utf-8", "replace")
    err = proc.stderr.decode("utf-8", "replace")
    if check and proc.returncode != 0:
        raise CliError(describe_failure(proc.returncode, out, err))
    return proc.returncode, out, err


def describe_failure(returncode, stdout, stderr):
    """把 CLI 的错误信封翻成人话（保留原始 message / hint / console_url）。"""
    envelope = extract_json(stderr) or extract_json(stdout) or {}
    error = envelope.get("error") if isinstance(envelope, dict) else None
    if isinstance(error, dict):
        bits = ["lark-cli 报错：%s" % (error.get("message") or error.get("subtype") or "未知错误")]
        if error.get("code"):
            bits.append("code=%s" % error["code"])
        if error.get("type"):
            bits.append("type=%s" % error["type"])
        scopes = error.get("missing_scopes")
        if scopes:
            bits.append("缺少权限：%s" % "、".join(scopes))
        if error.get("hint"):
            bits.append("提示：%s" % error["hint"])
        if error.get("console_url"):
            bits.append("去开发者后台开通权限：%s" % error["console_url"])
        return "\n".join(bits)
    tail = (stderr or stdout or "").strip()
    if tail:
        return "lark-cli 退出码 %s：%s" % (returncode, tail[-800:])
    return "lark-cli 退出码 %s（无输出）" % returncode


def call_json(args, env=None, cwd=None, what="lark-cli"):
    """调 lark-cli 并解析 JSON 信封，返回 data 部分。"""
    returncode, stdout, stderr = run_cli(args, env=env, cwd=cwd)
    if returncode != 0:
        raise CliError(describe_failure(returncode, stdout, stderr))
    envelope = extract_json(stdout) or extract_json(stderr)
    if not isinstance(envelope, dict):
        raise CliError("%s 没有返回可解析的 JSON：%s" % (what, (stdout or stderr).strip()[-500:]))
    if envelope.get("ok") is False:
        error = envelope.get("error") or {}
        raise CliError("lark-cli 报错：%s" % (error.get("message") or error))
    data = envelope.get("data")
    return data if isinstance(data, dict) else {}


def print_warnings(data, prefix="      ! "):
    for warning in (data or {}).get("warnings") or []:
        print("%s飞书返回警告：%s" % (prefix, warning))


# --------------------------------------------------------------------------- #
# 命令封装：创建 / 覆盖刷新 / 自检
# --------------------------------------------------------------------------- #


def cmd_create_args(rel_path, title, parent_token, identity, parent_position=None):
    args = [
        "docs",
        "+create",
        "--doc-format",
        "markdown",
        "--content",
        "@./%s" % rel_path,
        "--title",
        title,
        "--format",
        "json",
    ]
    if parent_token:
        args += ["--parent-token", parent_token]
    elif parent_position:
        # 官方 --parent-position（如 my_library = 我的空间），与 --parent-token 互斥
        args += ["--parent-position", parent_position]
    if identity:
        args += ["--as", identity]
    return args


def cmd_update_args(url_or_token, rel_path, mode, identity):
    args = [
        "docs",
        "+update",
        "--doc",
        url_or_token,
        "--command",
        mode,
        "--doc-format",
        "markdown",
        "--content",
        "@./%s" % rel_path,
        "--format",
        "json",
    ]
    if identity:
        args += ["--as", identity]
    return args


def resolve_identity(explicit, config, credentials):
    """决定用哪个身份发文档：--as > 配置文件 as > 环境变量 FEISHU_AS > auto。

    auto：有应用凭证就走 bot（应用身份）；没有凭证则交给 CLI 自己判断（通常是已 auth login 的用户）。
    """
    for value in (explicit, (config or {}).get("as"), os.environ.get("FEISHU_AS")):
        if value:
            value = str(value).strip().lower()
            if value and value != "auto":
                return value
    if credentials and credentials.get("app_id") and credentials.get("app_secret"):
        return "bot"
    return None


def resolve_folder_token(args, config, credentials):
    """目标位置：--parent-token > 配置文件 folder_token > 环境变量 FEISHU_FOLDER_TOKEN。"""
    for value in (
        getattr(args, "parent_token", None),
        (config or {}).get("folder_token"),
        (credentials or {}).get("folder_token"),
    ):
        if value and str(value).strip():
            return str(value).strip()
    return ""


def resolve_parent_position(args, config):
    """--parent-position（如 my_library = 我的空间）；与 --parent-token 互斥。"""
    for value in (getattr(args, "parent_position", None), (config or {}).get("parent_position")):
        if value and str(value).strip():
            return str(value).strip()
    return ""


def position_note(parent_token, parent_position):
    if parent_token:
        return parent_token
    if parent_position:
        return "%s（官方位置别名，如 my_library = 我的空间）" % parent_position
    return ("（未指定 —— 会建在默认位置；用 --parent-token fldcnXXX 指定文件夹，"
            "或 --parent-position my_library 放进我本人的空间）")


def identity_note(identity):
    if identity == "user":
        return "user（你本人账号，文档归你、在你自己的云空间里可见）"
    if identity == "bot":
        return "bot（应用身份，文档归应用；需靠目标文件夹共享才能被人看到）"
    return "auto（未指定，由 lark-cli 按可用凭证自己判断）"


def sync_one(rel_path, markdown, entry, args, credentials, identity,
             parent_token="", parent_position=""):
    """发布或刷新一篇。返回 (状态条目, 动作说明)。"""
    title = extract_title(markdown, fallback=os.path.basename(rel_path))
    env = build_env(credentials, log=print)
    document_id = (entry or {}).get("document_id")
    url = (entry or {}).get("url") or ""

    if not document_id or args.recreate:
        # 首次（或强制重来）：新建一篇
        data = call_json(
            cmd_create_args(rel_path, title, parent_token, identity, parent_position),
            env=env,
            what="docs +create",
        )
        document = data.get("document") or {}
        document_id = document.get("document_id")
        if not document_id:
            raise CliError("docs +create 成功但没返回 document_id：%s" % data)
        url = document.get("url") or url
        print_warnings(data)
        grant = data.get("permission_grant")
        if isinstance(grant, dict) and grant.get("status") == "skipped":
            print("      · 提示：以 bot 身份创建，未能自动授权给当前用户；"
                  "如看不到文档，请用 --parent-token 指定你有权的文件夹或到云空间分享")
        result = {
            "document_id": document_id,
            "url": url,
            "title": title,
            "revision_id": document.get("revision_id"),
            "identity": identity or "auto",
            "updated_at": utc_now(),
        }
        return result, "新建"

    # 已有记录：清空后重写（overwrite），URL 不变
    data = call_json(
        cmd_update_args(url or document_id, rel_path, args.mode, identity),
        env=env,
        what="docs +update",
    )
    outcome = data.get("result")
    if outcome and outcome not in ("success", "partial_success"):
        raise CliError("docs +update 返回 result=%s，未成功写入" % outcome)
    if outcome == "partial_success":
        print("      ! docs +update 部分成功，请到文档里核对内容")
    print_warnings(data)
    result = dict(entry or {})
    result.update(
        {
            "document_id": document_id,
            "url": url,
            "title": title,
            "revision_id": (data.get("document") or {}).get("revision_id"),
            "updated_blocks_count": data.get("updated_blocks_count"),
            "identity": identity or "auto",
            "updated_at": utc_now(),
        }
    )
    return result, "刷新"


# --------------------------------------------------------------------------- #
# 子命令
# --------------------------------------------------------------------------- #


def run_dry(docs, state, args, credentials, identity, config=None):
    """不联网、不调用 lark-cli，只打印每篇将执行的命令。"""
    parent_token = resolve_folder_token(args, config or {}, credentials)
    parent_position = resolve_parent_position(args, config or {})
    print("[DRY-RUN] 不联网、不调用 lark-cli，只预览将要执行的命令")
    print("=" * 72)
    print("身份 : %s" % identity_note(identity))
    print("位置 : %s" % position_note(parent_token, parent_position))
    print("=" * 72)
    failures = 0
    for rel_path in docs:
        try:
            markdown = read_markdown(rel_path)
        except ToolError as exc:
            print("  ✗ %s：%s" % (rel_path, exc))
            failures += 1
            continue
        entry = (state.get("documents") or {}).get(rel_path) or {}
        title = extract_title(markdown, fallback=os.path.basename(rel_path))
        lines = len(markdown.splitlines())
        size = len(markdown.encode("utf-8"))
        if entry.get("document_id") and not args.recreate:
            action = "刷新（overwrite）"
            command = cmd_update_args(
                entry.get("url") or entry["document_id"], rel_path, args.mode, identity
            )
            extra = "已有文档：%s" % (entry.get("url") or entry["document_id"])
        else:
            action = "新建"
            command = cmd_create_args(
                rel_path, title, parent_token, identity, parent_position
            )
            extra = "目标位置：%s" % position_note(parent_token, parent_position)
        print("  ✓ %s  [%s]" % (rel_path, action))
        print("      标题    : %s" % title)
        print("      规模    : %d 行 / %d 字节" % (lines, size))
        print("      %s" % extra)
        print("      命令    : %s" % shlex.join(command))
    print("=" * 72)
    print("共 %d 篇，失败 %d 篇（dry-run 不调用 lark-cli、不写任何文件）" % (len(docs), failures))
    return 1 if failures else 0


def run_check(args, credentials, identity, parent_token, parent_position=""):
    cli = require_cli()
    print("✓ lark-cli: %s" % cli)
    cli_dir = os.path.dirname(os.path.abspath(cli))
    if cli_dir not in os.environ.get("PATH", "").split(os.pathsep):
        print("      · 注意：%s 不在 PATH 里，子进程可能找不到它" % cli_dir)
    if credentials and credentials.get("app_id"):
        print("✓ 应用凭证：LARKSUITE_CLI_APP_ID=%s…（已隐藏）" % credentials["app_id"][:8])
    else:
        print("· 未提供环境变量凭证：将使用 lark-cli 自己已配置的凭证"
              "（config init 的 app 或 auth login 的登录态）；有环境变量会被换成 TAT 后使用")
    print("✓ 发文档用的身份：%s" % identity_note(identity))
    print("✓ 目标位置：%s" % position_note(parent_token, parent_position))
    whoami_args = ["whoami"]
    if identity in ("bot", "user"):
        whoami_args += ["--as", identity]  # whoami 只认 --as，没有 --format（默认就输出 JSON）
    returncode, stdout, stderr = run_cli(whoami_args, env=build_env(credentials))
    if returncode != 0:
        print("! lark-cli whoami 失败：%s" % describe_failure(returncode, stdout, stderr))
        print("  提示：想以你本人账号发文档，先跑一次 lark-cli auth login（浏览器授权）")
        return 1
    envelope = extract_json(stdout) or {}
    print("✓ lark-cli 当前身份：%s" % json.dumps(envelope.get("data") or envelope, ensure_ascii=False)[:400])
    return 0


def run_sync(docs, state, state_path, args, credentials, identity, parent_token,
             parent_position=""):
    require_cli()
    failures = []
    for rel_path in docs:
        print("→ %s" % rel_path)
        try:
            markdown = read_markdown(rel_path)
            entry = (state.get("documents") or {}).get(rel_path)
            result, action = sync_one(
                rel_path, markdown, entry, args, credentials, identity,
                parent_token, parent_position,
            )
        except (ToolError, CliError) as exc:
            print("  ✗ 失败：%s" % exc)
            failures.append((rel_path, str(exc)))
            continue
        state.setdefault("documents", {})[rel_path] = result
        if parent_token:
            state["folder_token"] = parent_token
        save_state(state_path, state)
        print("  ✓ %s :: %s" % (action, result.get("url") or result.get("document_id")))
    print("-" * 72)
    print("成功 %d 篇，失败 %d 篇" % (len(docs) - len(failures), len(failures)))
    for rel_path, message in failures:
        print("  ✗ %s：%s" % (rel_path, message))
    return 1 if failures else 0


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #


def build_parser():
    parser = argparse.ArgumentParser(
        prog="feishu_docs.py",
        description=(
            "把仓库 Markdown 发布成飞书云文档（新版 docx），重复运行刷新同一篇（URL 稳定）。"
            "转换由官方 lark-cli 完成，本工具负责状态记录与批量调度。"
        ),
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=(
            "示例：\n"
            "  python3 tools/feishu_docs.py --dry-run\n"
            "  python3 tools/feishu_docs.py --check\n"
            "  python3 tools/feishu_docs.py --only HANDOFF.md\n"
            "  python3 tools/feishu_docs.py\n"
            "  python3 tools/feishu_docs.py --recreate --only HANDOFF.md\n"
            "\n"
            "发到指定账号 / 指定位置：\n"
            "  --as user                     以你本人账号创建（先跑 lark-cli auth login）\n"
            "  --parent-token fldcnXXXX      放进指定文件夹 / 知识库节点\n"
            "  也可写进配置文件：{\"as\": \"user\", \"folder_token\": \"fldcnXXXX\", \"docs\": [...]}\n"
        ),
    )
    parser.add_argument(
        "--dry-run", action="store_true", help="不联网，只打印每篇将执行的 lark-cli 命令"
    )
    parser.add_argument(
        "--check", action="store_true", help="只自检环境（lark-cli / 凭证 / 身份），不写文档"
    )
    parser.add_argument(
        "--only", action="append", metavar="文件名", help="只处理指定文件（文件名或路径片段，可重复）"
    )
    parser.add_argument(
        "--state", default=DEFAULT_STATE_PATH, help="本地状态文件（默认 tools/feishu_sync.json）"
    )
    parser.add_argument("--config", default=None, help="可选 JSON 配置（{\"docs\": [...], \"folder_token\": \"...\", \"as\": \"user|bot\"}）")
    parser.add_argument("--docs", action="append", metavar="路径", help="额外追加要发布的 md")
    parser.add_argument(
        "--parent-token",
        default=None,
        help=(
            "目标文件夹 / 知识库节点 token（官方 flag 名就是 --parent-token，"
            "不是 --folder-token；默认取环境变量 FEISHU_FOLDER_TOKEN）"
        ),
    )
    parser.add_argument(
        "--parent-position",
        default=None,
        metavar="位置",
        help="目标位置别名，如 my_library（我的空间）；与 --parent-token 互斥（仅新建时生效）",
    )
    parser.add_argument(
        "--mode",
        default="overwrite",
        choices=("overwrite", "append"),
        help="已存在文档时的写法：overwrite=清空后重写（默认，保证与 md 一致）、append=只在末尾追加",
    )
    parser.add_argument(
        "--as",
        dest="identity",
        default=None,
        choices=("auto", "bot", "user"),
        help=(
            "以什么身份发文档：user=你本人账号（需先 lark-cli auth login）、"
            "bot=应用身份、auto=有应用凭证走 bot（默认，也可用配置文件 as 或环境变量 FEISHU_AS 固定）"
        ),
    )
    parser.add_argument("--recreate", action="store_true", help="忽略已有记录，重新新建文档")
    parser.add_argument("--verbose", action="store_true", help="出错时打印完整堆栈（调试用）")
    return parser


def main(argv=None):
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        config = load_config(args.config)
        docs = resolve_docs(args, config)
        state = load_state(args.state)
        # 先宽松地读环境变量，用它决定身份；再按身份决定是否强制要求应用凭证
        credentials = read_credentials(required=False)
        identity = resolve_identity(args.identity, config, credentials)
        parent_token = resolve_folder_token(args, config, credentials)
        parent_position = resolve_parent_position(args, config)
        if parent_token and parent_position:
            raise ToolError(
                "--parent-token 与 --parent-position 互斥（官方限制）："
                "前者指定文件夹/知识库节点 token（%s…），后者是位置别名（%s）。请只留一个。"
                % (parent_token[:12], parent_position)
            )
        has_env_creds = bool(credentials.get("app_id") and credentials.get("app_secret"))
        if not args.dry_run and not args.check and identity != "user" and not has_env_creds:
            # 环境变量没给凭证：看看 lark-cli 自己是否已经 config init / auth login 过
            if cli_credentials_available(build_env(None)):
                print("· 未提供环境变量凭证，使用 lark-cli 自己已配置的凭证")
            else:
                credentials = read_credentials(required=True)  # 触发友好的缺凭证报错

        if args.check:
            return run_check(args, credentials, identity, parent_token, parent_position)
        if args.dry_run:
            return run_dry(docs, state, args, credentials, identity, config)
        return run_sync(
            docs, state, args.state, args, credentials, identity,
            parent_token, parent_position,
        )
    except ToolError as exc:
        if args.verbose:
            raise
        print("✗ %s" % exc, file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("\n已中断（本地状态文件是原子写入，不会留下半截内容）", file=sys.stderr)
        return 130


if __name__ == "__main__":
    sys.exit(main())
