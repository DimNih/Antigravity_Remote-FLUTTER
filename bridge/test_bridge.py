"""Unit tests for the Antigravity Remote companion bridge."""

from __future__ import annotations

import json
import threading
import unittest
import urllib.error
import urllib.request

import antigravity_bridge as ab


class BridgeHttpTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.config = ab.BridgeConfig(
            host="127.0.0.1",
            port=0,
            token="test-token-123",
            mode="ide-extension",
            host_name="dev-laptop",
            demo=True,
            enable_discovery=False,
        )
        cls.state = ab.BridgeState(cls.config)
        cls.server = ab.ThreadedHTTPServer(("127.0.0.1", 0), ab.make_handler(cls.state))
        cls.port = cls.server.server_address[1]
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.shutdown()
        cls.server.server_close()

    def _request(self, method: str, path: str, body: dict | None = None, auth: bool = True):
        data = json.dumps(body).encode("utf-8") if body is not None else None
        headers = {"Content-Type": "application/json"}
        if auth:
            headers["Authorization"] = f"Bearer {self.config.token}"
        req = urllib.request.Request(
            f"http://127.0.0.1:{self.port}{path}",
            data=data,
            headers=headers,
            method=method,
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8"))

    def test_health_is_public(self) -> None:
        status, payload = self._request("GET", "/api/health", auth=False)
        self.assertEqual(status, 200)
        self.assertEqual(payload["status"], "ok")
        self.assertEqual(payload["mode"], "ide-extension")
        self.assertEqual(payload["hostName"], "dev-laptop")

    def test_conversations_requires_auth(self) -> None:
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            self._request("GET", "/api/conversations", auth=False)
        self.assertEqual(ctx.exception.code, 401)

    def test_list_and_create_demo_conversation(self) -> None:
        status, data = self._request("GET", "/api/conversations")
        self.assertEqual(status, 200)
        self.assertEqual(data["source"], "demo")
        self.assertGreaterEqual(len(data["conversations"]), 2)

        status, created = self._request(
            "POST",
            "/api/conversations",
            {"title": "Verify mobile UI", "prompt": "Run widget tests"},
        )
        self.assertEqual(status, 201)
        self.assertEqual(created["conversation"]["annotations"]["title"], "Verify mobile UI")

    def test_previews_endpoint(self) -> None:
        status, data = self._request("GET", "/api/previews")
        self.assertEqual(status, 200)
        self.assertEqual(data["source"], "demo")
        self.assertGreaterEqual(len(data["previews"]), 1)
        self.assertIn("emulatorUrl", data["previews"][0])

    def test_followup_prompt_endpoint(self) -> None:
        status, data = self._request(
            "POST",
            "/api/conversations/demo-auth-refactor/prompt",
            {"prompt": "Run unit tests and summarize failures"},
        )
        self.assertEqual(status, 200)
        self.assertEqual(data["status"], "queued")
        self.assertIn("Run unit tests", data["reply"])

    def test_projects_and_emulator_endpoints(self) -> None:
        status, proj = self._request("GET", "/api/projects")
        self.assertEqual(status, 200)
        self.assertGreaterEqual(len(proj["projects"]), 1)

        status, opened = self._request(
            "POST",
            "/api/projects/open",
            {"path": proj["projects"][0]["path"], "app": "antigravity"},
        )
        self.assertEqual(status, 200)
        self.assertTrue(opened["launched"])

        status, emu = self._request("GET", "/api/emulator/status")
        self.assertEqual(status, 200)
        self.assertTrue(emu["booted"])

        status, launched = self._request(
            "POST",
            "/api/emulator/launch",
            {"avd": "GoogleAI_API33"},
        )
        self.assertEqual(status, 200)
        self.assertTrue(launched["launched"])

    def test_patch_and_delete_conversation(self) -> None:
        status, patched = self._request("PATCH", "/api/conversations/demo-ci-fix", {"pinned": True})
        self.assertEqual(status, 200)
        self.assertTrue(patched["annotations"]["pinned"])

        status, deleted = self._request("DELETE", "/api/conversations/demo-ci-fix")
        self.assertEqual(status, 200)
        self.assertEqual(deleted["deleted"], "demo-ci-fix")


if __name__ == "__main__":
    unittest.main()

