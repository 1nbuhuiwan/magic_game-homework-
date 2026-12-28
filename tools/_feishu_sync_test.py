#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""tools/feishu_transport.py 的离线自检：只要"动态 URL 必须 https"这一条守卫（安全审查 S2）。

不联网：只测非 https 会被拒，以及 https 会真的进到 urlopen（用打桩替换 opener）。
"""

import importlib.util
import os
import unittest
import urllib.request

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
TOOL = os.path.join(TOOLS_DIR, "feishu_transport.py")


def load_module():
    spec = importlib.util.spec_from_file_location("feishu_sync_under_test", TOOL)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class FeishuSyncSecurityTest(unittest.TestCase):
    def test_rejects_non_https_requests(self):
        fs = load_module()
        transport = fs.HttpTransport()
        for bad in ("file:///etc/passwd", "http://open.feishu.cn/x", "ftp://x/y"):
            with self.assertRaises(fs.TransportError) as ctx:
                transport.request("GET", bad)
            self.assertIn("https", str(ctx.exception))

    def test_https_requests_reach_opener(self):
        fs = load_module()
        transport = fs.HttpTransport()
        calls = []

        class FakeResponse:
            status = 200

            def read(self):
                return b'{"ok": true}'

            def __enter__(self):
                return self

            def __exit__(self, *args):
                return False

        original = urllib.request.urlopen
        urllib.request.urlopen = lambda req, timeout=None: calls.append(req.full_url) or FakeResponse()
        try:
            status, payload = transport.request("GET", "https://open.feishu.cn/open-apis/x")
        finally:
            urllib.request.urlopen = original
        self.assertEqual(status, 200)
        self.assertEqual(payload, {"ok": True})
        self.assertEqual(calls, ["https://open.feishu.cn/open-apis/x"])


if __name__ == "__main__":
    unittest.main()
