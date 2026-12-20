"""Unit tests for the Antigravity Remote companion bridge."""

from __future__ import annotations

import json
import pathlib
import tempfile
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

    def test_account_usage_endpoint(self) -> None:
        status, data = self._request("GET", "/api/account")
        self.assertEqual(status, 200)
        self.assertIn("accountName", data)
        self.assertIn("tokensUsedToday", data)
        self.assertIn("remainingTokens", data)
        self.assertIn("remainingPercent", data)
        self.assertIn("groups", data)
        self.assertEqual(len(data["groups"]), 2)
        self.assertIn("weekly", data["groups"][0])
        self.assertIn("fiveHour", data["groups"][0])
        self.assertEqual(data["contextLimit"], 512000)
        self.assertGreaterEqual(data["remainingPercent"], 0.0)
        self.assertLessEqual(data["remainingPercent"], 100.0)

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
        self.assertEqual(data["threadId"], "demo-auth-refactor")
        self.assertEqual(data["activeConversationId"], "demo-auth-refactor")
        self.assertIn("Run unit tests", data["reply"])

        status, detail = self._request("GET", "/api/conversations/demo-auth-refactor")
        self.assertEqual(status, 200)
        self.assertTrue(any("Run unit tests" in m["text"] for m in detail["messages"]))
        self.assertGreaterEqual(len(detail["traces"]), 1)
        self.assertIn("phase", detail["progress"])
        self.assertGreater(detail["tokensUsed"], 0)

    def test_sse_events_streams_session_update(self) -> None:
        req = urllib.request.Request(
            f"http://127.0.0.1:{self.port}/api/events?conversationId=demo-auth-refactor",
            headers={"Authorization": f"Bearer {self.config.token}"},
        )
        with urllib.request.urlopen(req, timeout=5) as resp:
            self.assertEqual(resp.status, 200)
            lines = []
            for _ in range(8):
                line = resp.readline().decode("utf-8")
                lines.append(line)
                if line.startswith("data:") and "demo-auth-refactor" in line:
                    break
            joined = "".join(lines)
            self.assertIn("event: session_update", joined)
            self.assertIn("progress", joined)

    def test_transcript_parser_and_thread_store(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            conv_dir = pathlib.Path(tmp) / "brain" / "conv-1" / ".system_generated" / "logs"
            conv_dir.mkdir(parents=True, exist_ok=True)
            entries = [
                {
                    "type": "USER_INPUT",
                    "step_index": 0,
                    "created_at": "2026-12-20T10:00:00Z",
                    "content": "<USER_REQUEST>\nFix login bug\n</USER_REQUEST>",
                },
                {
                    "type": "PLANNER_RESPONSE",
                    "step_index": 1,
                    "created_at": "2026-12-20T10:00:02Z",
                    "model": "Gemini",
                    "input_tokens": 1000,
                    "cache_read_tokens": 200,
                    "output_tokens": 150,
                    "tool_calls": [
                        {"name": "read_file", "args": {"Path": "/repo/auth.py"}}
                    ],
                },
                {
                    "type": "GENERIC",
                    "step_index": 2,
                    "created_at": "2026-12-20T10:00:03Z",
                    "content": "def login(): pass",
                },
                {
                    "type": "PLANNER_RESPONSE",
                    "step_index": 3,
                    "created_at": "2026-12-20T10:00:05Z",
                    "model": "Gemini",
                    "input_tokens": 1200,
                    "cache_read_tokens": 200,
                    "output_tokens": 80,
                    "content": "Found and fixed the login validation bug.",
                },
            ]
            (conv_dir / "transcript.jsonl").write_text(
                "\n".join(json.dumps(e) for e in entries),
                encoding="utf-8",
            )

            parsed = ab.parse_transcript_data(tmp, "conv-1")
            self.assertEqual(len(parsed["messages"]), 2)
            self.assertEqual(parsed["messages"][0]["role"], "user")
            self.assertEqual(parsed["messages"][0]["text"], "Fix login bug")
            self.assertEqual(parsed["messages"][1]["role"], "assistant")
            self.assertEqual(len(parsed["traces"]), 1)
            self.assertEqual(parsed["traces"][0]["output"], "def login(): pass")
            self.assertEqual(parsed["tokensUsed"], 1480)

            prog = ab.build_progress_snapshot(parsed, "RUN_STATE_IDLE")
            self.assertIn("Up to date", prog["phase"])

            store = ab.ThreadStore(tmp)
            rec = store.record_continuation("conv-1", "conv-2", title="Login fix", project_id="proj")
            self.assertEqual(rec["rootId"], "conv-1")
            self.assertEqual(rec["activeId"], "conv-2")
            collapsed = store.collapse_conversations(
                [
                    {"id": "conv-1", "annotations": {"title": "Login fix"}},
                    {"id": "conv-2", "annotations": {"title": "Login fix"}},
                ]
            )
            self.assertEqual(len(collapsed), 1)
            self.assertEqual(collapsed[0]["id"], "conv-2")
            self.assertEqual(collapsed[0]["threadId"], "conv-1")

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

