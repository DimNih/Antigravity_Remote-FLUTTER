#!/usr/bin/env python3
"""Antigravity Remote Companion Bridge.

Lightweight, zero-dependency HTTP bridge that exposes the local Google
Antigravity ConversationService (Desktop App or IDE extension) to the
Antigravity Remote Flutter client over LAN, Tailscale, or localhost.

Usage:
    python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787
    python3 bridge/antigravity_bridge.py --mode ide-extension --demo
"""

from __future__ import annotations

import argparse
import dataclasses
import http.server
import json
import os
import pathlib
import platform
import secrets
import shutil
import socket
import socketserver
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

BRIDGE_VERSION = "0.1.0"
DEFAULT_PORT = 8787
DISCOVERY_PORT = 8788
DISCOVERY_MAGIC = b"ANTIGRAVITY_REMOTE_DISCOVER_V1"


@dataclasses.dataclass
class BridgeConfig:
    host: str = "0.0.0.0"
    port: int = DEFAULT_PORT
    token: str = ""
    mode: str = "desktop"  # "desktop" | "ide-extension"
    host_name: str = ""
    ls_address: str = ""
    csrf_token: str = ""
    app_data_dir: str = ""
    workspace_root: str = ""
    demo: bool = False
    enable_discovery: bool = True

    def __post_init__(self) -> None:
        if not self.token:
            self.token = os.environ.get("ANTIGRAVITY_BRIDGE_TOKEN") or secrets.token_urlsafe(16)
        if not self.host_name:
            self.host_name = socket.gethostname() or "workstation"
        if not self.ls_address:
            self.ls_address = os.environ.get("ANTIGRAVITY_LS_ADDRESS", "").strip()
        if not self.csrf_token:
            self.csrf_token = os.environ.get("ANTIGRAVITY_CSRF_TOKEN", "").strip()
        if not self.app_data_dir:
            default_dir = pathlib.Path.home() / ".gemini" / "antigravity"
            self.app_data_dir = os.environ.get("ANTIGRAVITY_APP_DATA_DIR", str(default_dir))
        if not self.workspace_root:
            candidates = [
                pathlib.Path.home() / "Documents" / "PROJEK SAYA",
                pathlib.Path.home() / "Documents",
                pathlib.Path.home(),
            ]
            chosen = next((c for c in candidates if c.is_dir()), pathlib.Path.home())
            self.workspace_root = str(chosen)


class ConversationServiceClient:
    """Thin Connect HTTP+JSON client for local Antigravity ConversationService."""

    def __init__(self, ls_address: str, csrf_token: str, timeout: float = 10.0) -> None:
        self.ls_address = ls_address.removeprefix("http://").removeprefix("https://").rstrip("/")
        self.csrf_token = csrf_token
        self.timeout = timeout

    @property
    def configured(self) -> bool:
        return bool(self.ls_address and self.csrf_token)

    def call(self, method: str, payload: dict[str, Any]) -> dict[str, Any]:
        if not self.configured:
            raise RuntimeError(
                "ANTIGRAVITY_LS_ADDRESS / ANTIGRAVITY_CSRF_TOKEN not configured. "
                "Run this bridge inside an Antigravity environment or pass --demo."
            )
        url = f"http://{self.ls_address}/product.v1.ConversationService/{method}"
        body = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            url,
            data=body,
            method="POST",
            headers={
                "Content-Type": "application/json",
                "Connect-Protocol-Version": "1",
                "x-antigravity-csrf-token": self.csrf_token,
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                raw = resp.read().decode("utf-8")
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"LS HTTP {exc.code}: {detail}") from exc
        except urllib.error.URLError as exc:
            raise RuntimeError(f"LS unreachable ({self.ls_address}): {exc.reason}") from exc


def load_transcript_steps(app_data_dir: str, conversation_id: str, limit: int = 40) -> list[dict[str, Any]]:
    """Parse recent entries from local transcript.jsonl if present."""
    # Guard against path traversal in conversation_id.
    safe_id = pathlib.Path(conversation_id).name
    if not safe_id or safe_id != conversation_id:
        return []
    path = pathlib.Path(app_data_dir) / "brain" / safe_id / ".system_generated" / "logs" / "transcript.jsonl"
    if not path.is_file():
        return []

    steps: list[dict[str, Any]] = []
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
        for line in lines[-limit:]:
            line = line.strip()
            if not line:
                continue
            try:
                entry = json.loads(line)
            except json.JSONDecodeError:
                continue
            role = str(entry.get("role", entry.get("type", "system")))
            content = entry.get("text") or entry.get("content") or entry.get("message") or ""
            if isinstance(content, list):
                parts = [str(p.get("text", "")) for p in content if isinstance(p, dict)]
                content = "\n".join(p for p in parts if p)
            content_str = str(content).strip()
            if not content_str:
                continue
            steps.append(
                {
                    "id": str(entry.get("id", f"step-{len(steps) + 1}")),
                    "role": role,
                    "title": role.capitalize(),
                    "detail": content_str[:400],
                    "timestamp": str(entry.get("timestamp", "")),
                    "status": "done",
                }
            )
    except OSError:
        return []
    return steps


def build_demo_conversations(host_name: str, mode: str) -> list[dict[str, Any]]:
    """Deterministic demo payload when --demo is enabled."""
    now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    return [
        {
            "id": "demo-auth-refactor",
            "metadata": {
                "createTime": now,
                "projectId": "antigravity-remote",
                "environmentId": mode,
                "tags": ["flutter", "refactor"],
            },
            "annotations": {
                "title": "Refactor WebSocket reconnect backoff",
                "tags": ["active", "high-priority"],
                "pinned": True,
                "starred": True,
                "archived": False,
            },
            "state": {
                "summary": f"Updating retry jitter & heartbeat handling on {host_name}",
                "runState": "RUN_STATE_RUNNING",
                "updateTime": now,
            },
        },
        {
            "id": "demo-ci-fix",
            "metadata": {
                "createTime": now,
                "projectId": "furycube-g11-linux",
                "environmentId": mode,
                "tags": ["bugfix", "ci"],
            },
            "annotations": {
                "title": "Fix Android Gradle JDK version check",
                "tags": ["ci"],
                "pinned": False,
                "starred": False,
                "archived": False,
            },
            "state": {
                "summary": "Patched workflow matrix to pin JDK 17 and verified green build.",
                "runState": "RUN_STATE_IDLE",
                "updateTime": now,
            },
        },
    ]


COMMON_DEV_PORTS: list[tuple[int, str]] = [
    (3000, "Web App (Next/React)"),
    (3001, "Web App (Alt)"),
    (4200, "Angular Dev Server"),
    (5000, "Web / API Server"),
    (5173, "Vite Dev Server"),
    (5174, "Vite Preview"),
    (8000, "Python / FastAPI"),
    (8080, "Flutter Web / HTTP"),
    (8081, "Metro / React Native"),
    (8082, "Web / PHP Portal"),
    (8888, "Notebook / Dev Server"),
]


def detect_lan_ip() -> str:
    """Return best-effort local LAN IPv4 address for mobile preview links."""
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(("8.8.8.8", 80))
        return sock.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        sock.close()


def scan_local_previews(lan_ip: str | None = None, demo: bool = False) -> list[dict[str, Any]]:
    """Probe common localhost dev ports and expose LAN + emulator preview URLs."""
    ip = lan_ip or detect_lan_ip()
    previews: list[dict[str, Any]] = []
    if demo:
        return [
            {
                "id": "prev-vite-5173",
                "name": "Portfolio Web (Vite)",
                "kind": "web",
                "framework": "Vite + React",
                "port": 5173,
                "url": f"http://{ip}:5173",
                "emulatorUrl": "http://10.0.2.2:5173",
                "localUrl": "http://127.0.0.1:5173",
                "status": "live",
                "latencyMs": 4,
            },
            {
                "id": "prev-flutter-8080",
                "name": "Antigravity Remote Web",
                "kind": "web",
                "framework": "Flutter Web",
                "port": 8080,
                "url": f"http://{ip}:8080",
                "emulatorUrl": "http://10.0.2.2:8080",
                "localUrl": "http://127.0.0.1:8080",
                "status": "live",
                "latencyMs": 3,
            },
            {
                "id": "prev-api-8000",
                "name": "Companion API Server",
                "kind": "api",
                "framework": "FastAPI / Python",
                "port": 8000,
                "url": f"http://{ip}:8000/docs",
                "emulatorUrl": "http://10.0.2.2:8000/docs",
                "localUrl": "http://127.0.0.1:8000/docs",
                "status": "live",
                "latencyMs": 6,
            },
        ]

    for port, label in COMMON_DEV_PORTS:
        started = time.perf_counter()
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            s.settimeout(0.08)
            try:
                if s.connect_ex(("127.0.0.1", port)) == 0:
                    latency = max(1, int((time.perf_counter() - started) * 1000))
                    previews.append(
                        {
                            "id": f"prev-port-{port}",
                            "name": label,
                            "kind": "web" if port not in (8000, 5000) else "api",
                            "framework": label,
                            "port": port,
                            "url": f"http://{ip}:{port}",
                            "emulatorUrl": f"http://10.0.2.2:{port}",
                            "localUrl": f"http://127.0.0.1:{port}",
                            "status": "live",
                            "latencyMs": latency,
                        }
                    )
            except OSError:
                continue
    return previews


def list_workspace_projects(root: str, demo: bool = False) -> list[dict[str, Any]]:
    """List project directories inside workspace_root with detected stack hints."""
    if demo:
        return [
            {
                "name": "Antigravity_Remote",
                "path": str(pathlib.Path(root) / "Antigravity_Remote"),
                "stack": "Flutter",
            },
            {
                "name": "FuryCube_G11-Linux",
                "path": str(pathlib.Path(root) / "FuryCube_G11-Linux"),
                "stack": "Python / Android",
            },
            {
                "name": "Portfolio-Web",
                "path": str(pathlib.Path(root) / "Portfolio-Web"),
                "stack": "Vite / React",
            },
        ]

    base = pathlib.Path(root)
    if not base.is_dir():
        return []
    projects: list[dict[str, Any]] = []
    for entry in sorted(base.iterdir(), key=lambda p: p.name.lower()):
        if not entry.is_dir() or entry.name.startswith("."):
            continue
        stack = "Folder"
        if (entry / "pubspec.yaml").is_file():
            stack = "Flutter"
        elif (entry / "package.json").is_file():
            stack = "Node / Web"
        elif (entry / "pyproject.toml").is_file() or (entry / "requirements.txt").is_file():
            stack = "Python"
        elif (entry / "build.gradle.kts").is_file() or (entry / "android").is_dir():
            stack = "Android"
        projects.append({"name": entry.name, "path": str(entry), "stack": stack})
    return projects[:50]


def _resolve_adb() -> str | None:
    found = shutil.which("adb")
    if found:
        return found
    candidate = pathlib.Path.home() / "Android" / "Sdk" / "platform-tools" / "adb"
    return str(candidate) if candidate.is_file() else None


def _resolve_emulator() -> str | None:
    found = shutil.which("emulator")
    if found:
        return found
    candidate = pathlib.Path.home() / "Android" / "Sdk" / "emulator" / "emulator"
    return str(candidate) if candidate.is_file() else None


def get_emulator_status(demo: bool = False) -> dict[str, Any]:
    """Return available AVDs and active adb emulator device state."""
    if demo:
        return {
            "availableAvds": ["GoogleAI_API33", "Medium_Phone_API_37.0"],
            "runningDevices": ["emulator-5554"],
            "booted": True,
            "source": "demo",
        }

    avds: list[str] = []
    emu_bin = _resolve_emulator()
    if emu_bin:
        try:
            out = subprocess.check_output([emu_bin, "-list-avds"], timeout=4, text=True)
            avds = [line.strip() for line in out.splitlines() if line.strip()]
        except (subprocess.SubprocessError, OSError):
            pass

    running: list[str] = []
    adb_bin = _resolve_adb()
    if adb_bin:
        try:
            out = subprocess.check_output([adb_bin, "devices"], timeout=4, text=True)
            for line in out.splitlines()[1:]:
                parts = line.split()
                if len(parts) >= 2 and parts[1] == "device":
                    running.append(parts[0])
        except (subprocess.SubprocessError, OSError):
            pass

    return {
        "availableAvds": avds,
        "runningDevices": running,
        "booted": len(running) > 0,
        "source": "live",
    }


def open_desktop_target(target_path: str, app: str = "antigravity") -> dict[str, Any]:
    """Open a project folder in Antigravity, VS Code, Cursor, or OS file manager."""
    resolved = pathlib.Path(target_path).expanduser().resolve()
    if not resolved.exists():
        raise FileNotFoundError(f"Path not found: {resolved}")

    cmd_candidates = {
        "antigravity": ["antigravity", "code"],
        "vscode": ["code", "codium"],
        "cursor": ["cursor", "code"],
        "files": ["xdg-open" if platform.system().lower() == "linux" else "explorer"],
    }.get(app, ["code"])

    binary = next((shutil.which(c) for c in cmd_candidates if shutil.which(c)), None)
    if not binary:
        return {"launched": False, "app": app, "path": str(resolved), "message": "No supported IDE CLI found in PATH"}

    subprocess.Popen(
        [binary, str(resolved)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    return {"launched": True, "app": pathlib.Path(binary).name, "path": str(resolved)}


class BridgeState:
    def __init__(self, config: BridgeConfig) -> None:
        self.config = config
        self.ls_client = ConversationServiceClient(config.ls_address, config.csrf_token)
        self.started_at = time.time()


class ThreadedHTTPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def make_handler(state: BridgeState) -> type[http.server.BaseHTTPRequestHandler]:
    class BridgeHandler(http.server.BaseHTTPRequestHandler):
        server_version = f"AntigravityBridge/{BRIDGE_VERSION}"

        def log_message(self, fmt: str, *args: Any) -> None:
            sys.stderr.write(f"[bridge] {self.address_string()} - {fmt % args}\n")

        def _send_cors(self) -> None:
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, PATCH, DELETE, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")

        def _send_json(self, code: int, payload: dict[str, Any]) -> None:
            data = json.dumps(payload).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self._send_cors()
            self.end_headers()
            self.wfile.write(data)

        def _is_authorized(self, parsed: urllib.parse.ParseResult) -> bool:
            expected = state.config.token
            auth = self.headers.get("Authorization", "")
            if auth.startswith("Bearer ") and secrets.compare_digest(auth[7:].strip(), expected):
                return True
            query = urllib.parse.parse_qs(parsed.query)
            tok = query.get("token", [""])[0]
            if tok and secrets.compare_digest(tok, expected):
                return True
            return False

        def _read_json_body(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length", "0") or "0")
            if length <= 0:
                return {}
            if length > 2 * 1024 * 1024:
                raise ValueError("Payload too large")
            raw = self.rfile.read(length).decode("utf-8")
            data = json.loads(raw)
            if not isinstance(data, dict):
                raise ValueError("JSON body must be an object")
            return data

        def do_OPTIONS(self) -> None:  # noqa: N802
            self.send_response(204)
            self._send_cors()
            self.end_headers()

        def do_GET(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/") or "/"

            if path == "/api/health":
                self._send_json(
                    200,
                    {
                        "status": "ok",
                        "bridgeVersion": BRIDGE_VERSION,
                        "hostName": state.config.host_name,
                        "platform": platform.system().lower(),
                        "mode": state.config.mode,
                        "demo": state.config.demo,
                        "lsConfigured": state.ls_client.configured,
                        "uptimeSec": int(time.time() - state.started_at),
                    },
                )
                return

            if not self._is_authorized(parsed):
                self._send_json(401, {"error": "Unauthorized. Provide Bearer token."})
                return

            if path == "/api/projects":
                projects = list_workspace_projects(
                    state.config.workspace_root,
                    demo=state.config.demo,
                )
                self._send_json(
                    200,
                    {
                        "workspaceRoot": state.config.workspace_root,
                        "projects": projects,
                        "source": "demo" if state.config.demo else "live",
                    },
                )
                return

            if path == "/api/emulator/status":
                self._send_json(200, get_emulator_status(demo=state.config.demo))
                return

            if path == "/api/emulator/frame":
                adb_bin = _resolve_adb()
                if state.config.demo or not adb_bin:
                    self._send_json(503, {"error": "No live adb emulator available"})
                    return
                try:
                    png = subprocess.check_output(
                        [adb_bin, "exec-out", "screencap", "-p"],
                        timeout=6,
                    )
                    self.send_response(200)
                    self.send_header("Content-Type", "image/png")
                    self.send_header("Cache-Control", "no-store")
                    self.send_header("Content-Length", str(len(png)))
                    self._send_cors()
                    self.end_headers()
                    self.wfile.write(png)
                except Exception as exc:
                    self._send_json(502, {"error": f"Failed to capture emulator frame: {exc}"})
                return

            if path == "/api/previews":
                previews = scan_local_previews(demo=state.config.demo)
                self._send_json(
                    200,
                    {
                        "previews": previews,
                        "lanIp": detect_lan_ip(),
                        "source": "demo" if state.config.demo else "live",
                    },
                )
                return

            if path == "/api/events":
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                self.send_header("Cache-Control", "no-cache")
                self.send_header("Connection", "keep-alive")
                self._send_cors()
                self.end_headers()
                try:
                    for _ in range(30):
                        payload = {
                            "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
                            "uptimeSec": int(time.time() - state.started_at),
                            "previewsCount": len(scan_local_previews(demo=state.config.demo)),
                            "lsConfigured": state.ls_client.configured,
                        }
                        msg = f"data: {json.dumps(payload)}\n\n".encode("utf-8")
                        self.wfile.write(msg)
                        self.wfile.flush()
                        time.sleep(2.0)
                except (BrokenPipeError, ConnectionResetError, OSError):
                    return
                return

            if path == "/api/conversations":
                qs = urllib.parse.parse_qs(parsed.query)
                if state.config.demo or not state.ls_client.configured:
                    items = build_demo_conversations(state.config.host_name, state.config.mode)
                    self._send_json(200, {"conversations": items, "source": "demo"})
                    return
                try:
                    req_body: dict[str, Any] = {
                        "pageSize": min(int(qs.get("pageSize", ["25"])[0]), 100),
                        "includeArchived": qs.get("includeArchived", ["false"])[0].lower() == "true",
                    }
                    if "projectId" in qs and qs["projectId"][0]:
                        req_body["projectId"] = qs["projectId"][0]
                    result = state.ls_client.call("ListConversations", req_body)
                    self._send_json(200, {**result, "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            if path.startswith("/api/conversations/"):
                conv_id = urllib.parse.unquote(path.removeprefix("/api/conversations/"))
                if state.config.demo or not state.ls_client.configured:
                    items = build_demo_conversations(state.config.host_name, state.config.mode)
                    match = next((c for c in items if c["id"] == conv_id), items[0])
                    self._send_json(200, {"conversation": match, "steps": [], "source": "demo"})
                    return
                try:
                    conv = state.ls_client.call("GetConversation", {"conversationId": conv_id})
                    steps = load_transcript_steps(state.config.app_data_dir, conv_id)
                    self._send_json(200, {"conversation": conv, "steps": steps, "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            self._send_json(404, {"error": f"Unknown endpoint: {path}"})

        def do_POST(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/") or "/"
            if not self._is_authorized(parsed):
                self._send_json(401, {"error": "Unauthorized. Provide Bearer token."})
                return

            if path.startswith("/api/conversations/") and path.endswith("/prompt"):
                conv_id = urllib.parse.unquote(
                    path.removeprefix("/api/conversations/").removesuffix("/prompt")
                )
                try:
                    body = self._read_json_body()
                except (ValueError, json.JSONDecodeError) as exc:
                    self._send_json(400, {"error": str(exc)})
                    return
                prompt_text = str(body.get("prompt", "")).strip()
                if not prompt_text:
                    self._send_json(400, {"error": "prompt is required"})
                    return
                if state.config.demo or not state.ls_client.configured:
                    now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
                    self._send_json(
                        200,
                        {
                            "conversationId": conv_id,
                            "status": "queued",
                            "reply": f"Executed follow-up prompt: {prompt_text}",
                            "timestamp": now,
                            "source": "demo",
                        },
                    )
                    return
                try:
                    result = state.ls_client.call(
                        "CreateConversation",
                        {
                            "title": f"Follow-up ({conv_id[:8]})",
                            "tags": ["remote-followup"],
                            "prompt": [{"text": prompt_text}],
                        },
                    )
                    self._send_json(201, {**result, "status": "dispatched", "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            if path == "/api/projects/open":
                try:
                    body = self._read_json_body()
                except (ValueError, json.JSONDecodeError) as exc:
                    self._send_json(400, {"error": str(exc)})
                    return
                target_path = str(body.get("path") or state.config.workspace_root)
                app = str(body.get("app") or "antigravity")
                if state.config.demo:
                    self._send_json(
                        200,
                        {"launched": True, "app": app, "path": target_path, "source": "demo"},
                    )
                    return
                try:
                    res = open_desktop_target(target_path, app=app)
                    self._send_json(200, {**res, "source": "live"})
                except FileNotFoundError as exc:
                    self._send_json(404, {"error": str(exc)})
                except Exception as exc:
                    self._send_json(500, {"error": str(exc)})
                return

            if path == "/api/emulator/launch":
                try:
                    body = self._read_json_body()
                except (ValueError, json.JSONDecodeError) as exc:
                    self._send_json(400, {"error": str(exc)})
                    return
                avd = str(body.get("avd") or "").strip()
                if state.config.demo:
                    self._send_json(
                        200,
                        {"launched": True, "avd": avd or "GoogleAI_API33", "source": "demo"},
                    )
                    return
                emu_bin = _resolve_emulator()
                if not emu_bin or not avd:
                    self._send_json(400, {"error": "Emulator binary or avd name missing"})
                    return
                subprocess.Popen(
                    [emu_bin, "-avd", avd, "-no-boot-anim"],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )
                self._send_json(200, {"launched": True, "avd": avd, "source": "live"})
                return

            if path == "/api/conversations":
                try:
                    body = self._read_json_body()
                except (ValueError, json.JSONDecodeError) as exc:
                    self._send_json(400, {"error": str(exc)})
                    return

                prompt_text = str(body.get("prompt", "")).strip()
                payload: dict[str, Any] = {}
                if body.get("title"):
                    payload["title"] = str(body["title"])
                if body.get("model"):
                    payload["model"] = str(body["model"])
                if body.get("projectId"):
                    payload["projectId"] = str(body["projectId"])
                if isinstance(body.get("tags"), list):
                    payload["tags"] = [str(t) for t in body["tags"]]
                if prompt_text:
                    payload["prompt"] = [{"text": prompt_text}]

                if state.config.demo or not state.ls_client.configured:
                    now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
                    conv_id = f"demo-{secrets.token_hex(3)}"
                    self._send_json(
                        201,
                        {
                            "conversation": {
                                "id": conv_id,
                                "metadata": {"createTime": now, "tags": payload.get("tags", [])},
                                "annotations": {"title": payload.get("title", "New remote task")},
                                "state": {
                                    "summary": prompt_text or "Waiting for prompt...",
                                    "runState": "RUN_STATE_RUNNING",
                                    "updateTime": now,
                                },
                            },
                            "source": "demo",
                        },
                    )
                    return

                try:
                    result = state.ls_client.call("CreateConversation", payload)
                    self._send_json(201, {**result, "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            self._send_json(404, {"error": f"Unknown endpoint: {path}"})

        def do_PATCH(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/") or "/"
            if not self._is_authorized(parsed):
                self._send_json(401, {"error": "Unauthorized. Provide Bearer token."})
                return

            if path.startswith("/api/conversations/"):
                conv_id = urllib.parse.unquote(path.removeprefix("/api/conversations/"))
                try:
                    body = self._read_json_body()
                except (ValueError, json.JSONDecodeError) as exc:
                    self._send_json(400, {"error": str(exc)})
                    return

                if state.config.demo or not state.ls_client.configured:
                    self._send_json(200, {"conversationId": conv_id, "annotations": body, "source": "demo"})
                    return

                try:
                    result = state.ls_client.call(
                        "UpdateConversation",
                        {"conversationId": conv_id, "annotations": body},
                    )
                    self._send_json(200, {**result, "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            self._send_json(404, {"error": f"Unknown endpoint: {path}"})

        def do_DELETE(self) -> None:  # noqa: N802
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/") or "/"
            if not self._is_authorized(parsed):
                self._send_json(401, {"error": "Unauthorized. Provide Bearer token."})
                return

            if path.startswith("/api/conversations/"):
                conv_id = urllib.parse.unquote(path.removeprefix("/api/conversations/"))
                if state.config.demo or not state.ls_client.configured:
                    self._send_json(200, {"deleted": conv_id, "source": "demo"})
                    return
                try:
                    result = state.ls_client.call("DeleteConversation", {"conversationId": conv_id})
                    self._send_json(200, {**result, "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            self._send_json(404, {"error": f"Unknown endpoint: {path}"})

    return BridgeHandler


def run_discovery_beacon(config: BridgeConfig, stop_event: threading.Event) -> None:
    """Reply to UDP broadcast discovery probes on the local LAN."""
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.bind(("", DISCOVERY_PORT))
    except OSError as exc:
        sys.stderr.write(f"[bridge] UDP discovery disabled: {exc}\n")
        return
    sock.settimeout(1.0)
    while not stop_event.is_set():
        try:
            data, addr = sock.recvfrom(1024)
            if DISCOVERY_MAGIC in data:
                reply = json.dumps(
                    {
                        "service": "antigravity-remote-bridge",
                        "version": BRIDGE_VERSION,
                        "hostName": config.host_name,
                        "platform": platform.system().lower(),
                        "mode": config.mode,
                        "port": config.port,
                    }
                ).encode("utf-8")
                sock.sendto(reply, addr)
        except TimeoutError:
            continue
        except OSError:
            break
    sock.close()


def parse_args(argv: list[str] | None = None) -> BridgeConfig:
    parser = argparse.ArgumentParser(description="Antigravity Remote Companion Bridge")
    parser.add_argument("--host", default="0.0.0.0", help="Bind address (default: 0.0.0.0)")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT, help=f"HTTP port (default: {DEFAULT_PORT})")
    parser.add_argument("--token", default="", help="Bearer pairing token (auto-generated if omitted)")
    parser.add_argument(
        "--mode",
        choices=["desktop", "ide-extension"],
        default="desktop",
        help="Target Antigravity surface advertised to clients",
    )
    parser.add_argument("--name", default="", help="Friendly host display name")
    parser.add_argument("--demo", action="store_true", help="Serve mock conversations without a live LS")
    parser.add_argument("--no-discovery", action="store_true", help="Disable UDP LAN discovery responder")
    args = parser.parse_args(argv)
    return BridgeConfig(
        host=args.host,
        port=args.port,
        token=args.token,
        mode=args.mode,
        host_name=args.name,
        demo=args.demo,
        enable_discovery=not args.no_discovery,
    )


def main(argv: list[str] | None = None) -> int:
    config = parse_args(argv)
    state = BridgeState(config)
    server = ThreadedHTTPServer((config.host, config.port), make_handler(state))
    stop_event = threading.Event()

    if config.enable_discovery:
        threading.Thread(
            target=run_discovery_beacon,
            args=(config, stop_event),
            daemon=True,
        ).start()

    pair_payload = json.dumps(
        {
            "host": config.host_name,
            "port": config.port,
            "mode": config.mode,
            "token": config.token,
        }
    )
    print("Antigravity Remote Bridge")
    print(f"  Version : {BRIDGE_VERSION}")
    print(f"  Host    : {config.host_name} ({platform.system().lower()} / {config.mode})")
    print(f"  Listen  : http://{config.host}:{config.port}")
    print(f"  LS Conn : {'connected' if state.ls_client.configured else 'not detected (demo fallback)'}")
    print(f"  Token   : {config.token}")
    print(f"  Pairing : {pair_payload}")
    print("Press Ctrl+C to stop.\n", flush=True)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n[bridge] Shutting down...")
    finally:
        stop_event.set()
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

