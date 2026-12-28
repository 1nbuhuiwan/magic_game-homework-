"""飞书同步工具共用的 HTTP 传输层。"""

import json
import urllib.error
import urllib.request


class SyncError(Exception):
    """工具自身的可读错误（不打印原始栈）。"""


class TransportError(SyncError):
    """网络层错误（连接失败 / 超时 / 非 JSON 响应）。"""


class HttpTransport:
    """最小 HTTP 传输：一次请求 -> (status, 解析后的 JSON 或 None)。"""

    def __init__(self, timeout=30.0):
        self.timeout = timeout

    def request(self, method, url, body=None, headers=None):
        # 安全审查 S2：动态 URL 只允许 https（防止 file:// 读取本地文件）
        if not url.startswith("https://"):
            raise TransportError("只允许 https:// 的请求：%s" % url)
        data = None
        if body is not None:
            data = json.dumps(body, ensure_ascii=False).encode("utf-8")
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Content-Type", "application/json; charset=utf-8")
        for key, value in (headers or {}).items():
            req.add_header(key, value)
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                raw = resp.read().decode("utf-8", "replace")
                status = getattr(resp, "status", 200) or 200
        except urllib.error.HTTPError as exc:
            raw = exc.read().decode("utf-8", "replace")
            status = exc.code
        except urllib.error.URLError as exc:
            raise TransportError("网络请求失败：%s（%s）" % (exc, url))
        except OSError as exc:
            raise TransportError("网络请求失败：%s（%s）" % (exc, url))
        try:
            payload = json.loads(raw) if raw.strip() else None
        except ValueError:
            payload = None
        return status, payload
