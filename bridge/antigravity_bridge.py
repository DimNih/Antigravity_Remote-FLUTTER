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
import getpass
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

BRIDGE_VERSION = "0.4.0"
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


def _unquote_arg(value: Any) -> str:
    """Clean JSON-encoded string args stored inside transcript.jsonl tool_calls."""
    text = str(value).strip()
    if len(text) >= 2 and text[0] == '"' and text[-1] == '"':
        try:
            decoded = json.loads(text)
            if isinstance(decoded, str):
                return decoded.strip()
        except json.JSONDecodeError:
            return text[1:-1].strip()
    return text


def _format_tool_call_summary(tc: dict[str, Any]) -> tuple[str, str]:
    """Return (command, summary) for a tool_call entry in transcript.jsonl."""
    name = str(tc.get("name") or tc.get("tool") or "tool")
    args = tc.get("args")
    if not isinstance(args, dict):
        return name, f"Calling {name}"
    if args.get("CommandLine"):
        cmd = _unquote_arg(args["CommandLine"]).replace("\n", " ")
        summary = _unquote_arg(args["toolSummary"]) if args.get("toolSummary") else f"Run command via {name}"
        return cmd[:160], summary
    if args.get("Path"):
        path = _unquote_arg(args["Path"])
        basename = pathlib.Path(path).name or path
        return f"{name} {basename}", f"{name} on {basename}"
    if args.get("Query"):
        query = _unquote_arg(args["Query"])
        return f"{name} {query[:80]}", f"Search via {name}"
    if args.get("focus"):
        focus = _unquote_arg(args["focus"])
        return f"{name}: {focus[:100]}", focus
    if args.get("steps") and isinstance(args["steps"], list):
        active = next(
            (_unquote_arg(s.get("title", "")) for s in args["steps"] if isinstance(s, dict) and s.get("status") == "in_progress"),
            "",
        )
        return name, f"Plan update: {active}" if active else f"Updated {len(args['steps'])} steps"
    return name, f"Executing {name}"


def _clean_user_text(raw: str) -> str:
    """Strip wrapper tags like <USER_REQUEST> and bridge context handoff headers."""
    text = raw.strip()
    start_tag = "<USER_REQUEST>"
    end_tag = "</USER_REQUEST>"
    if start_tag in text and end_tag in text:
        s = text.index(start_tag) + len(start_tag)
        e = text.index(end_tag, s)
        text = text[s:e].strip()
    marker = "[New user instruction:]"
    if "[Continuing previous remote session context:]" in text and marker in text:
        text = text.split(marker, 1)[1].strip()
    return text


def _clean_system_text(raw: str) -> str:
    text = raw.strip()
    noisy_markers = (
        "<SYSTEM_MESSAGE>",
        "[agy-fast startup snapshot]",
        "The following is a <SYSTEM_MESSAGE>",
        "priority=MESSAGE_PRIORITY_",
        "Task id \"",
    )
    if any(m in text for m in noisy_markers):
        return ""
    if len(text) > 260:
        return text[:260] + "…"
    return text


def parse_transcript_data(
    app_data_dir: str,
    conversation_id: str,
    *,
    message_limit: int = 80,
    trace_limit: int = 40,
) -> dict[str, Any]:
    """Parse real Antigravity transcript.jsonl into messages, traces, steps, tokens & progress."""
    safe_id = pathlib.Path(conversation_id).name
    if not safe_id or safe_id != conversation_id:
        return {"messages": [], "traces": [], "steps": [], "tokensUsed": 0, "model": "", "totalLines": 0, "activeTool": "", "lastTimestamp": ""}

    path = pathlib.Path(app_data_dir) / "brain" / safe_id / ".system_generated" / "logs" / "transcript.jsonl"
    if not path.is_file():
        return {"messages": [], "traces": [], "steps": [], "tokensUsed": 0, "model": "", "totalLines": 0, "activeTool": "", "lastTimestamp": ""}

    messages: list[dict[str, Any]] = []
    traces: list[dict[str, Any]] = []
    steps: list[dict[str, Any]] = []
    tokens_used = 0
    model_name = ""
    last_ts = ""
    active_tool = ""
    pending_tool_trace_idx: list[int] = []
    total_lines = 0

    try:
        raw_lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return {"messages": [], "traces": [], "steps": [], "tokensUsed": 0, "model": "", "totalLines": 0, "activeTool": "", "lastTimestamp": ""}

    for line in raw_lines:
        line = line.strip()
        if not line:
            continue
        try:
            entry = json.loads(line)
        except json.JSONDecodeError:
            continue
        if not isinstance(entry, dict):
            continue
        total_lines += 1

        entry_type = str(entry.get("type") or entry.get("role") or "").upper()
        step_idx = entry.get("step_index", total_lines)
        ts = str(entry.get("created_at") or entry.get("timestamp") or "")
        if ts:
            last_ts = ts

        if entry.get("model"):
            model_name = str(entry["model"])
        in_tok = int(entry.get("input_tokens") or 0)
        cache_tok = int(entry.get("cache_read_tokens") or 0)
        out_tok = int(entry.get("output_tokens") or 0)
        if in_tok + cache_tok + out_tok > 0:
            tokens_used = in_tok + cache_tok + out_tok

        raw_content = entry.get("text") or entry.get("content") or entry.get("message") or ""
        if isinstance(raw_content, list):
            parts = [str(p.get("text", "")) for p in raw_content if isinstance(p, dict)]
            raw_content = "\n".join(p for p in parts if p)
        content_str = str(raw_content).strip()

        if entry_type in ("USER_INPUT", "USER"):
            cleaned = _clean_user_text(content_str)
            if not cleaned:
                continue
            pending_tool_trace_idx.clear()
            active_tool = ""
            msg = {
                "id": f"{safe_id[:6]}-u-{step_idx}",
                "role": "user",
                "text": cleaned[:8000],
                "timestamp": ts,
            }
            messages.append(msg)
            steps.append(
                {
                    "id": msg["id"],
                    "role": "user",
                    "title": "You",
                    "detail": cleaned[:400],
                    "timestamp": ts,
                    "status": "done",
                }
            )
            continue

        if entry_type in ("PLANNER_RESPONSE", "ASSISTANT", "MODEL"):
            tool_calls = entry.get("tool_calls")
            if isinstance(tool_calls, list) and tool_calls:
                pending_tool_trace_idx.clear()
                for t_i, tc in enumerate(tool_calls):
                    if not isinstance(tc, dict):
                        continue
                    cmd, summary = _format_tool_call_summary(tc)
                    active_tool = str(tc.get("name") or cmd)
                    trace = {
                        "id": f"{safe_id[:6]}-tr-{step_idx}-{t_i}",
                        "command": cmd,
                        "summary": summary,
                        "output": "",
                        "durationMs": 0,
                        "succeeded": True,
                        "timestamp": ts,
                    }
                    traces.append(trace)
                    pending_tool_trace_idx.append(len(traces) - 1)
                    steps.append(
                        {
                            "id": trace["id"],
                            "role": "tool",
                            "title": active_tool,
                            "detail": summary,
                            "timestamp": ts,
                            "status": "done",
                        }
                    )
            if content_str:
                pending_tool_trace_idx.clear()
                active_tool = ""
                label = f"{model_name}" if model_name else "assistant"
                msg = {
                    "id": f"{safe_id[:6]}-a-{step_idx}",
                    "role": "assistant",
                    "text": content_str[:8000],
                    "timestamp": ts,
                    "toolLabel": label,
                }
                messages.append(msg)
                steps.append(
                    {
                        "id": msg["id"],
                        "role": "assistant",
                        "title": "Antigravity",
                        "detail": content_str[:400],
                        "timestamp": ts,
                        "status": "done",
                    }
                )
            continue

        if entry_type == "GENERIC":
            if pending_tool_trace_idx and content_str:
                idx = pending_tool_trace_idx.pop(0)
                if 0 <= idx < len(traces):
                    traces[idx]["output"] = content_str[:1200]
                    if "error" in content_str[:160].lower() or "exited with code 1" in content_str[:240].lower():
                        traces[idx]["succeeded"] = False
            if not pending_tool_trace_idx:
                active_tool = ""
            continue

        if entry_type in ("SYSTEM_MESSAGE", "SYSTEM"):
            cleaned = _clean_system_text(content_str)
            if cleaned:
                messages.append(
                    {
                        "id": f"{safe_id[:6]}-s-{step_idx}",
                        "role": "system",
                        "text": cleaned,
                        "timestamp": ts,
                    }
                )

    return {
        "messages": messages[-message_limit:],
        "traces": traces[-trace_limit:],
        "steps": steps[-message_limit:],
        "tokensUsed": tokens_used,
        "model": model_name,
        "totalLines": total_lines,
        "activeTool": active_tool,
        "lastTimestamp": last_ts,
    }


def load_transcript_steps(app_data_dir: str, conversation_id: str, limit: int = 40) -> list[dict[str, Any]]:
    """Parse recent entries from local transcript.jsonl if present."""
    data = parse_transcript_data(app_data_dir, conversation_id, message_limit=limit, trace_limit=limit)
    return data["steps"]


def build_progress_snapshot(parsed: dict[str, Any], run_state: str) -> dict[str, Any]:
    """Compute a concise live AI response progress object for the client."""
    is_running = run_state == "RUN_STATE_RUNNING"
    is_cancelling = run_state == "RUN_STATE_CANCELLING"
    active_tool = str(parsed.get("activeTool") or "")
    completed_steps = len(parsed.get("steps") or [])
    total_steps = completed_steps + (1 if is_running else 0)
    if is_cancelling:
        phase = "Stopping current turn…"
    elif is_running and active_tool:
        phase = f"Running tool: {active_tool}"
    elif is_running:
        phase = "Thinking & drafting response…"
    elif completed_steps > 0:
        phase = f"Up to date · {completed_steps} steps"
    else:
        phase = "Ready for prompt"
    return {
        "runState": run_state,
        "phase": phase,
        "completedSteps": completed_steps,
        "totalSteps": total_steps,
        "isThinking": is_running,
        "activeTool": active_tool,
        "tokensUsed": int(parsed.get("tokensUsed") or 0),
        "model": _format_model_display(str(parsed.get("model") or "")) if parsed.get("model") else "",
        "lastTimestamp": str(parsed.get("lastTimestamp") or ""),
    }


def _transcript_signature(app_data_dir: str, conversation_ids: list[str]) -> tuple[Any, ...]:
    """Fast stat-based signature to detect live transcript updates without re-reading."""
    sig: list[Any] = []
    for cid in conversation_ids:
        safe_id = pathlib.Path(cid).name
        if not safe_id or safe_id != cid:
            continue
        p = pathlib.Path(app_data_dir) / "brain" / safe_id / ".system_generated" / "logs" / "transcript.jsonl"
        try:
            st = p.stat()
            sig.append((safe_id, st.st_mtime_ns, st.st_size))
        except OSError:
            sig.append((safe_id, 0, 0))
    return tuple(sig)


class ThreadStore:
    """Persists root thread -> active Antigravity conversation mapping.

    Because the documented ConversationService API only exposes
    CreateConversation / ListConversations / GetConversation /
    UpdateConversation / DeleteConversation (no append-message endpoint),
    ThreadStore keeps every remote follow-up linked to a single logical
    thread, carries recent conversation context forward, archives superseded
    bridge-created continuations so the desktop sidebar stays clean, and
    exposes unified history across the whole thread.
    """

    def __init__(self, app_data_dir: str) -> None:
        self._lock = threading.Lock()
        self._path = pathlib.Path(app_data_dir) / "remote_threads.json"
        self._threads: dict[str, dict[str, Any]] = {}
        self._load()

    def _load(self) -> None:
        try:
            if self._path.is_file():
                raw = json.loads(self._path.read_text(encoding="utf-8"))
                if isinstance(raw, dict):
                    self._threads = {
                        str(k): v for k, v in raw.items() if isinstance(v, dict)
                    }
        except (OSError, json.JSONDecodeError):
            self._threads = {}

    def _save(self) -> None:
        try:
            self._path.parent.mkdir(parents=True, exist_ok=True)
            tmp = self._path.with_suffix(".tmp")
            tmp.write_text(json.dumps(self._threads, indent=2), encoding="utf-8")
            tmp.replace(self._path)
        except OSError:
            pass

    def resolve_root(self, conv_id: str) -> str:
        with self._lock:
            if conv_id in self._threads:
                return conv_id
            for root_id, info in self._threads.items():
                if conv_id == info.get("activeId") or conv_id in (info.get("historyIds") or []):
                    return root_id
            return conv_id

    def get_thread(self, conv_id: str) -> dict[str, Any]:
        root_id = self.resolve_root(conv_id)
        with self._lock:
            info = self._threads.get(root_id)
            if not info:
                return {
                    "rootId": root_id,
                    "activeId": root_id,
                    "historyIds": [root_id],
                    "bridgeCreatedIds": [],
                    "title": "",
                    "projectId": "",
                }
            return {
                "rootId": root_id,
                "activeId": str(info.get("activeId") or root_id),
                "historyIds": list(info.get("historyIds") or [root_id]),
                "bridgeCreatedIds": list(info.get("bridgeCreatedIds") or []),
                "title": str(info.get("title") or ""),
                "projectId": str(info.get("projectId") or ""),
            }

    def record_continuation(
        self,
        root_id: str,
        new_active_id: str,
        *,
        title: str = "",
        project_id: str = "",
    ) -> dict[str, Any]:
        with self._lock:
            existing = self._threads.get(root_id) or {
                "activeId": root_id,
                "historyIds": [root_id],
                "bridgeCreatedIds": [],
                "title": title,
                "projectId": project_id,
            }
            history = list(existing.get("historyIds") or [root_id])
            if new_active_id not in history:
                history.append(new_active_id)
            bridge_ids = list(existing.get("bridgeCreatedIds") or [])
            if new_active_id not in bridge_ids:
                bridge_ids.append(new_active_id)
            previous_active = str(existing.get("activeId") or root_id)
            info = {
                "activeId": new_active_id,
                "historyIds": history,
                "bridgeCreatedIds": bridge_ids,
                "title": title or str(existing.get("title") or ""),
                "projectId": project_id or str(existing.get("projectId") or ""),
                "updatedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            }
            self._threads[root_id] = info
            self._save()
            return {
                "rootId": root_id,
                "previousActiveId": previous_active,
                "previousWasBridgeCreated": previous_active in bridge_ids and previous_active != new_active_id,
                "activeId": new_active_id,
                "historyIds": history,
            }

    def hidden_ids(self) -> set[str]:
        """IDs superseded by a newer active conversation in the same thread."""
        with self._lock:
            hidden: set[str] = set()
            for info in self._threads.values():
                active = str(info.get("activeId") or "")
                for hid in info.get("historyIds") or []:
                    if hid and hid != active:
                        hidden.add(str(hid))
            return hidden

    def collapse_conversations(self, conversations: list[dict[str, Any]]) -> list[dict[str, Any]]:
        """Collapse multi-turn thread entries into one unified conversation row per thread."""
        hidden = self.hidden_ids()
        if not hidden:
            return conversations
        result: list[dict[str, Any]] = []
        seen_roots: set[str] = set()
        for conv in conversations:
            cid = str(conv.get("id") or "")
            if cid in hidden:
                continue
            root = self.resolve_root(cid)
            if root in seen_roots:
                continue
            seen_roots.add(root)
            info = self.get_thread(root)
            enriched = dict(conv)
            enriched["threadId"] = root
            enriched["activeConversationId"] = info["activeId"]
            if info["title"]:
                ann = dict(enriched.get("annotations") or {})
                ann.setdefault("title", info["title"])
                if not str(ann.get("title") or "").strip():
                    ann["title"] = info["title"]
                enriched["annotations"] = ann
            result.append(enriched)
        return result


def build_context_handoff_prompt(messages: list[dict[str, Any]], new_prompt: str, max_turns: int = 8) -> str:
    """Attach a concise summary of recent thread turns so the continued session keeps context."""
    recent = [m for m in messages if m.get("role") in ("user", "assistant")][-max_turns:]
    if not recent:
        return new_prompt
    lines = ["[Continuing previous remote session context:]"]
    for m in recent:
        who = "User" if m.get("role") == "user" else "Assistant"
        snippet = str(m.get("text") or "").strip().replace("\r\n", "\n")
        if len(snippet) > 400:
            snippet = snippet[:400] + "…"
        lines.append(f"{who}: {snippet}")
    lines.append("")
    lines.append(f"[New user instruction:]\n{new_prompt}")
    return "\n".join(lines)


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


def _android_sdk_roots() -> list[pathlib.Path]:
    """Return candidate Android SDK directories across Linux, macOS, and Windows."""
    roots: list[pathlib.Path] = []
    for env_key in ("ANDROID_HOME", "ANDROID_SDK_ROOT"):
        val = os.environ.get(env_key, "").strip()
        if val:
            roots.append(pathlib.Path(val))
    home = pathlib.Path.home()
    roots.append(home / "Android" / "Sdk")
    roots.append(home / "Library" / "Android" / "sdk")
    local_app_data = os.environ.get("LOCALAPPDATA", "").strip()
    if local_app_data:
        roots.append(pathlib.Path(local_app_data) / "Android" / "Sdk")
    return roots


def _resolve_adb() -> str | None:
    found = shutil.which("adb")
    if found:
        return found
    exe_name = "adb.exe" if platform.system().lower() == "windows" else "adb"
    for root in _android_sdk_roots():
        candidate = root / "platform-tools" / exe_name
        if candidate.is_file():
            return str(candidate)
    return None


def _resolve_emulator() -> str | None:
    found = shutil.which("emulator")
    if found:
        return found
    exe_name = "emulator.exe" if platform.system().lower() == "windows" else "emulator"
    for root in _android_sdk_roots():
        candidate = root / "emulator" / exe_name
        if candidate.is_file():
            return str(candidate)
    return None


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

    os_name = platform.system().lower()
    files_cmd = "explorer" if os_name == "windows" else ("open" if os_name == "darwin" else "xdg-open")
    cmd_candidates = {
        "antigravity": ["antigravity", "code"],
        "vscode": ["code", "codium"],
        "cursor": ["cursor", "code"],
        "files": [files_cmd],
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
        self.threads = ThreadStore(config.app_data_dir)
        self.started_at = time.time()
        self._demo_lock = threading.Lock()
        self._demo_conversations: dict[str, dict[str, Any]] = {}
        self._demo_messages: dict[str, list[dict[str, Any]]] = {}
        self._demo_traces: dict[str, list[dict[str, Any]]] = {}
        self._init_demo_store()

    def _init_demo_store(self) -> None:
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        for conv in build_demo_conversations(self.config.host_name, self.config.mode):
            cid = conv["id"]
            self._demo_conversations[cid] = conv
            if cid == "demo-auth-refactor":
                self._demo_messages[cid] = [
                    {
                        "id": "demo-m1",
                        "role": "user",
                        "text": "Add jittered exponential backoff to the WebSocket reconnect loop.",
                        "timestamp": now,
                    },
                    {
                        "id": "demo-m2",
                        "role": "assistant",
                        "text": "Inspecting heartbeat handler and updating retry delays with bounded jitter.",
                        "timestamp": now,
                        "toolLabel": "demo · flash",
                    },
                ]
                self._demo_traces[cid] = [
                    {
                        "id": "demo-tr1",
                        "command": "read_file bridge/antigravity_bridge.py",
                        "summary": "Inspected SSE heartbeat & reconnect loop",
                        "output": "Loaded 240 lines cleanly.",
                        "durationMs": 42,
                        "succeeded": True,
                        "timestamp": now,
                    }
                ]
            else:
                self._demo_messages[cid] = [
                    {
                        "id": "demo-ci-m1",
                        "role": "user",
                        "text": "Fix Android Gradle JDK version check in CI workflow.",
                        "timestamp": now,
                    },
                    {
                        "id": "demo-ci-m2",
                        "role": "assistant",
                        "text": "Pinned JDK 17 in the workflow matrix and confirmed green build.",
                        "timestamp": now,
                        "toolLabel": "demo · flash",
                    },
                ]
                self._demo_traces[cid] = []

    def get_demo_detail(self, conv_id: str) -> dict[str, Any]:
        with self._demo_lock:
            conv = self._demo_conversations.get(conv_id) or next(iter(self._demo_conversations.values()))
            cid = conv["id"]
            msgs = list(self._demo_messages.get(cid, []))
            traces = list(self._demo_traces.get(cid, []))
            run_state = str((conv.get("state") or {}).get("runState") or "RUN_STATE_IDLE")
            parsed = {
                "messages": msgs,
                "traces": traces,
                "steps": [
                    {
                        "id": m["id"],
                        "role": m["role"],
                        "title": "You" if m["role"] == "user" else "Antigravity",
                        "detail": m["text"][:400],
                        "timestamp": m.get("timestamp", ""),
                        "status": "done",
                    }
                    for m in msgs
                ],
                "tokensUsed": 1840 + len(msgs) * 320,
                "model": "demo-flash",
                "activeTool": "run_command" if run_state == "RUN_STATE_RUNNING" else "",
                "lastTimestamp": str((conv.get("state") or {}).get("updateTime") or ""),
            }
            return {
                "conversation": conv,
                "threadId": cid,
                "activeConversationId": cid,
                "historyIds": [cid],
                "messages": msgs,
                "traces": traces,
                "steps": parsed["steps"],
                "tokensUsed": parsed["tokensUsed"],
                "progress": build_progress_snapshot(parsed, run_state),
                "source": "demo",
            }

    def append_demo_prompt(self, conv_id: str, prompt_text: str) -> dict[str, Any]:
        now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
        with self._demo_lock:
            conv = self._demo_conversations.get(conv_id) or next(iter(self._demo_conversations.values()))
            cid = conv["id"]
            msgs = self._demo_messages.setdefault(cid, [])
            traces = self._demo_traces.setdefault(cid, [])
            msgs.append(
                {
                    "id": f"demo-u-{len(msgs) + 1}",
                    "role": "user",
                    "text": prompt_text,
                    "timestamp": now,
                }
            )
            reply_text = f"Executed follow-up prompt: {prompt_text}"
            msgs.append(
                {
                    "id": f"demo-a-{len(msgs) + 1}",
                    "role": "assistant",
                    "text": reply_text,
                    "timestamp": now,
                    "toolLabel": "demo · same-session",
                }
            )
            traces.append(
                {
                    "id": f"demo-tr-{len(traces) + 1}",
                    "command": f"antigravity.continue {prompt_text[:60]}",
                    "summary": "Continued existing session without spawning a duplicate",
                    "output": "OK",
                    "durationMs": 120,
                    "succeeded": True,
                    "timestamp": now,
                }
            )
            state_obj = dict(conv.get("state") or {})
            state_obj["summary"] = prompt_text
            state_obj["runState"] = "RUN_STATE_IDLE"
            state_obj["updateTime"] = now
            conv["state"] = state_obj
            return {
                "conversationId": cid,
                "threadId": cid,
                "activeConversationId": cid,
                "continued": False,
                "archivedPrevious": False,
                "status": "queued",
                "reply": reply_text,
                "timestamp": now,
                "source": "demo",
            }

    def load_thread_transcript(self, conv_id: str) -> tuple[dict[str, Any], dict[str, Any]]:
        """Merge transcript history chronologically across all conversations in a thread."""
        thread = self.threads.get_thread(conv_id)
        all_messages: list[dict[str, Any]] = []
        all_traces: list[dict[str, Any]] = []
        all_steps: list[dict[str, Any]] = []
        tokens_used = 0
        model_name = ""
        active_tool = ""
        last_ts = ""
        for hid in thread["historyIds"]:
            parsed = parse_transcript_data(self.config.app_data_dir, hid)
            all_messages.extend(parsed["messages"])
            all_traces.extend(parsed["traces"])
            all_steps.extend(parsed["steps"])
            if parsed["tokensUsed"] > 0:
                tokens_used = parsed["tokensUsed"]
            if parsed["model"]:
                model_name = parsed["model"]
            if hid == thread["activeId"]:
                active_tool = parsed["activeTool"]
            if parsed["lastTimestamp"]:
                last_ts = parsed["lastTimestamp"]
        merged = {
            "messages": all_messages[-120:],
            "traces": all_traces[-60:],
            "steps": all_steps[-120:],
            "tokensUsed": tokens_used,
            "model": model_name,
            "activeTool": active_tool,
            "lastTimestamp": last_ts,
        }
        return thread, merged


class ThreadedHTTPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def _format_model_display(raw_model: str) -> str:
    """Turn internal model IDs like gemini-helium-medium into friendly labels."""
    m = raw_model.strip()
    if not m:
        return "Default"
    known = {
        "gemini-helium-medium": "Gemini Helium (Medium)",
        "gemini-helium-high": "Gemini Helium (High)",
        "gemini-helium-low": "Gemini Helium (Low)",
        "gemini-4-hydrogen-tiered-high": "Gemini Hydrogen (High)",
        "gemini-4-hydrogen-tiered-medium": "Gemini Hydrogen (Medium)",
        "gemini-neon-high": "Gemini Neon (High)",
        "gemini-neon-medium": "Gemini Neon (Medium)",
        "gemini-carbon-high": "Gemini Carbon (High)",
        "gemini-carbon-medium": "Gemini Carbon (Medium)",
    }
    if m in known:
        return known[m]
    return " ".join(part.capitalize() for part in m.replace("_", "-").split("-") if part)


def _format_reset_in(seconds: float) -> str:
    """Format remaining seconds like '6d 11h' or '1h 8m'."""
    if seconds <= 0:
        return ""
    total_mins = int(seconds // 60)
    days = total_mins // (24 * 60)
    hours = (total_mins % (24 * 60)) // 60
    mins = total_mins % 60
    if days > 0:
        return f"Resets in {days}d {hours}h"
    if hours > 0:
        return f"Resets in {hours}h {mins}m"
    return f"Resets in {max(1, mins)}m"


def _parse_iso_epoch(ts: str) -> float:
    """Parse RFC 3339 / ISO-8601 UTC timestamp to epoch seconds."""
    if not ts:
        return 0.0
    try:
        clean = ts.strip().replace("Z", "+00:00")
        from datetime import datetime
        return datetime.fromisoformat(clean).timestamp()
    except (ValueError, OSError):
        return 0.0


def _build_quota_window(used: int, limit: int, oldest_ts: float, window_sec: float, now: float) -> dict[str, Any]:
    safe_limit = max(limit, 1)
    remaining = max(0, safe_limit - used)
    pct = round((remaining / safe_limit) * 100.0, 1)
    reset_in = ""
    if used > 0 and oldest_ts > 0:
        reset_sec = max(0.0, (oldest_ts + window_sec) - now)
        reset_in = _format_reset_in(reset_sec)
    return {
        "usedTokens": used,
        "limitTokens": safe_limit,
        "remainingTokens": remaining,
        "remainingPercent": pct,
        "resetIn": reset_in,
    }


def _env_int(name: str, default: int) -> int:
    try:
        return max(1, int(os.environ.get(name, str(default))))
    except ValueError:
        return default


def _account_config_path(state: BridgeState) -> pathlib.Path:
    return pathlib.Path(state.config.app_data_dir) / "remote_account.json"


def _load_account_config(state: BridgeState) -> dict[str, Any]:
    path = _account_config_path(state)
    try:
        if path.is_file():
            raw = json.loads(path.read_text(encoding="utf-8"))
            if isinstance(raw, dict):
                return raw
    except (OSError, json.JSONDecodeError):
        pass
    return {}


def _parse_reset_in_seconds(text: str) -> float:
    """Parse '6d 11h', '1h 8m', '56m', '4d 22h' into seconds."""
    import re
    total = 0.0
    for val, unit in re.findall(r"(\d+)\s*([dhm])", text.lower()):
        n = int(val)
        if unit == "d":
            total += n * 86400
        elif unit == "h":
            total += n * 3600
        elif unit == "m":
            total += n * 60
    return total


def save_account_config(state: BridgeState, payload: dict[str, Any]) -> dict[str, Any]:
    """Persist Google account label, plan, and optional usage limits/baselines."""
    current = _load_account_config(state)
    # Snapshot live rolling token counts BEFORE updating calibration so future
    # requests subtract only the new tokens consumed after calibration time.
    live_snap: dict[str, int] = {}
    if isinstance(payload.get("calibration"), dict):
        prev_usage = get_account_and_usage(state)
        for grp in prev_usage.get("groups") or []:
            gid = grp.get("id")
            if gid == "gemini":
                live_snap["geminiWeekly"] = int((grp.get("weekly") or {}).get("rawUsedTokens", (grp.get("weekly") or {}).get("usedTokens", 0)))
                live_snap["gemini5h"] = int((grp.get("fiveHour") or {}).get("rawUsedTokens", (grp.get("fiveHour") or {}).get("usedTokens", 0)))
            elif gid == "claude_gpt":
                live_snap["otherWeekly"] = int((grp.get("weekly") or {}).get("rawUsedTokens", (grp.get("weekly") or {}).get("usedTokens", 0)))
                live_snap["other5h"] = int((grp.get("fiveHour") or {}).get("rawUsedTokens", (grp.get("fiveHour") or {}).get("usedTokens", 0)))

    for key in ("accountName", "plan"):
        if key in payload and str(payload[key]).strip():
            current[key] = str(payload[key]).strip()
    for key in (
        "geminiWeeklyLimit",
        "gemini5hLimit",
        "otherWeeklyLimit",
        "other5hLimit",
    ):
        if key in payload and payload[key] is not None:
            try:
                current[key] = max(1, int(payload[key]))
            except (TypeError, ValueError):
                pass
    if isinstance(payload.get("calibration"), dict):
        cal = dict(current.get("calibration") or {})
        now = time.time()
        for group_key in ("geminiWeekly", "gemini5h", "otherWeekly", "other5h"):
            entry = payload["calibration"].get(group_key)
            if isinstance(entry, dict):
                try:
                    pct = max(0.0, min(100.0, float(entry.get("remainingPercent", 100.0))))
                except (TypeError, ValueError):
                    continue
                reset_str = str(entry.get("resetIn") or "").strip()
                reset_sec = _parse_reset_in_seconds(reset_str)
                cal[group_key] = {
                    "remainingPercent": pct,
                    "resetIn": reset_str,
                    "resetAtEpoch": (now + reset_sec) if reset_sec > 0 else 0.0,
                    "baselineRawUsed": live_snap.get(group_key, 0),
                    "recordedAt": now,
                }
        current["calibration"] = cal
    path = _account_config_path(state)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(current, indent=2), encoding="utf-8")
    tmp.replace(path)
    return get_account_and_usage(state)


def list_local_transcript_conversations(
    app_data_dir: str,
    mode: str,
    *,
    limit: int = 40,
) -> list[dict[str, Any]]:
    """List real local Antigravity sessions from transcript.jsonl when LS env is absent."""
    brain_dir = pathlib.Path(app_data_dir) / "brain"
    if not brain_dir.is_dir():
        return []
    now = time.time()
    candidates: list[tuple[float, pathlib.Path, pathlib.Path]] = []
    for entry in brain_dir.iterdir():
        if not entry.is_dir():
            continue
        t_path = entry / ".system_generated" / "logs" / "transcript.jsonl"
        if not t_path.is_file():
            continue
        try:
            candidates.append((t_path.stat().st_mtime, entry, t_path))
        except OSError:
            continue
    candidates.sort(key=lambda x: x[0], reverse=True)

    items: list[dict[str, Any]] = []
    for mtime, conv_dir, t_path in candidates[:limit]:
        cid = conv_dir.name
        title = ""
        summary = ""
        create_ts = ""
        update_ts = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(mtime))
        try:
            lines = t_path.read_text(encoding="utf-8", errors="replace").splitlines()
            for line in lines:
                line = line.strip()
                if not line:
                    continue
                try:
                    obj = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if not create_ts and obj.get("created_at"):
                    create_ts = str(obj["created_at"])
                if obj.get("type") == "USER_INPUT" and not title:
                    cleaned = _clean_user_text(str(obj.get("content") or ""))
                    if cleaned:
                        first_line = cleaned.splitlines()[0].strip()
                        title = first_line[:90]
                        summary = cleaned[:220]
                        break
        except OSError:
            continue
        if not title:
            title = f"Session {cid[:8]}"
        is_recent = (now - mtime) < 25.0
        items.append(
            {
                "id": cid,
                "metadata": {
                    "createTime": create_ts or update_ts,
                    "projectId": "local",
                    "environmentId": mode,
                    "tags": ["local-sync"],
                },
                "annotations": {
                    "title": title,
                    "tags": [],
                    "pinned": False,
                    "starred": False,
                    "archived": False,
                },
                "state": {
                    "summary": summary or title,
                    "runState": "RUN_STATE_RUNNING" if is_recent else "RUN_STATE_IDLE",
                    "updateTime": update_ts,
                },
            }
        )
    return items


def build_local_conversation_detail(state: BridgeState, conv_id: str) -> dict[str, Any]:
    """Build live conversation detail purely from local transcript.jsonl."""
    thread, merged = state.load_thread_transcript(conv_id)
    sig = _transcript_signature(state.config.app_data_dir, thread["historyIds"])
    latest_mtime = max((s[1] for s in sig), default=0) / 1e9
    is_recent = latest_mtime > 0 and (time.time() - latest_mtime) < 25.0
    run_state = "RUN_STATE_RUNNING" if is_recent else "RUN_STATE_IDLE"
    title = thread["title"]
    summary = ""
    for m in merged["messages"]:
        if m.get("role") == "user":
            txt = str(m.get("text") or "").strip()
            if txt:
                if not title:
                    title = txt.splitlines()[0][:90]
                summary = txt[:220]
                break
    update_ts = str(merged.get("lastTimestamp") or time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()))
    conv = {
        "id": thread["activeId"],
        "metadata": {
            "createTime": update_ts,
            "projectId": thread["projectId"] or "local",
            "environmentId": state.config.mode,
            "tags": ["local-sync"],
        },
        "annotations": {
            "title": title or f"Session {conv_id[:8]}",
            "pinned": False,
            "starred": False,
            "archived": False,
        },
        "state": {
            "summary": summary or title or "Synced from local transcript.",
            "runState": run_state,
            "updateTime": update_ts,
        },
    }
    return {
        "conversation": conv,
        "threadId": thread["rootId"],
        "activeConversationId": thread["activeId"],
        "historyIds": thread["historyIds"],
        "messages": merged["messages"],
        "traces": merged["traces"],
        "steps": merged["steps"],
        "tokensUsed": merged["tokensUsed"],
        "progress": build_progress_snapshot(merged, run_state),
        "source": "local-transcript",
    }


def get_account_and_usage(state: BridgeState) -> dict[str, Any]:
    """Return Google account label, active model & 5h/weekly usage by model family.

    Note: The documented ConversationService API does not expose Google OAuth
    email, subscription tier, or cloud quota/reset counters. Account label,
    plan, and optional Desktop calibration are stored locally in
    remote_account.json, while live token usage is tracked from transcript.jsonl.
    """
    now = time.time()
    five_hours = 5 * 3600
    seven_days = 7 * 24 * 3600
    saved = _load_account_config(state)
    calibration = saved.get("calibration") if isinstance(saved.get("calibration"), dict) else {}

    account_name = (
        str(saved.get("accountName") or "").strip()
        or os.environ.get("ANTIGRAVITY_ACCOUNT_NAME", "").strip()
    )
    account_configured = bool(account_name)
    if not account_name:
        account_name = "Google Account"
    plan = (
        str(saved.get("plan") or "").strip()
        or os.environ.get("ANTIGRAVITY_PLAN_NAME", "").strip()
        or ("Demo Simulator" if state.config.demo else "Google AI Pro")
    )

    g_week_limit = int(saved.get("geminiWeeklyLimit") or _env_int("ANTIGRAVITY_GEMINI_WEEKLY_LIMIT", 40_000_000))
    g_5h_limit = int(saved.get("gemini5hLimit") or _env_int("ANTIGRAVITY_GEMINI_5H_LIMIT", 10_000_000))
    o_week_limit = int(saved.get("otherWeeklyLimit") or _env_int("ANTIGRAVITY_OTHER_WEEKLY_LIMIT", 20_000_000))
    o_5h_limit = int(saved.get("other5hLimit") or _env_int("ANTIGRAVITY_OTHER_5H_LIMIT", 5_000_000))

    if state.config.demo:
        with state._demo_lock:
            active_runs = sum(
                1
                for c in state._demo_conversations.values()
                if (c.get("state") or {}).get("runState") == "RUN_STATE_RUNNING"
            )
        groups = [
            {
                "id": "gemini",
                "label": "Gemini Models",
                "weekly": _build_quota_window(4_400_000, g_week_limit, now - 13 * 3600, seven_days, now),
                "fiveHour": _build_quota_window(4_300_000, g_5h_limit, now - 3.8 * 3600, five_hours, now),
            },
            {
                "id": "claude_gpt",
                "label": "Claude and GPT models",
                "weekly": _build_quota_window(10_000_000, o_week_limit, now - 50 * 3600, seven_days, now),
                "fiveHour": _build_quota_window(0, o_5h_limit, 0.0, five_hours, now),
            },
        ]
        g_5h = groups[0]["fiveHour"]
        return {
            "accountName": account_name,
            "hostName": state.config.host_name,
            "mode": state.config.mode,
            "plan": plan,
            "activeModel": "Gemini Helium (Medium)",
            "activeModelRaw": "gemini-helium-medium",
            "contextLimit": 512_000,
            "tokensUsedToday": g_5h["usedTokens"],
            "tokenLimit": g_5h["limitTokens"],
            "remainingTokens": g_5h["remainingTokens"],
            "remainingPercent": g_5h["remainingPercent"],
            "groups": groups,
            "activeRuns": active_runs,
            "lsConfigured": state.ls_client.configured,
            "source": "demo",
            "quotaSource": "demo",
            "updatedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(now)),
        }

    # Aggregate live 7d & 5h rolling windows from transcript.jsonl
    g_week_used = 0
    g_week_oldest = 0.0
    g_5h_used = 0
    g_5h_oldest = 0.0
    o_week_used = 0
    o_week_oldest = 0.0
    o_5h_used = 0
    o_5h_oldest = 0.0
    active_model_raw = ""
    active_model_ts = 0.0
    latest_context_used = 0
    active_runs = 0
    model_stats: dict[str, dict[str, Any]] = {}

    brain_dir = pathlib.Path(state.config.app_data_dir) / "brain"
    if brain_dir.is_dir():
        candidates = sorted(
            (p for p in brain_dir.iterdir() if p.is_dir()),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )[:40]
        for idx_c, conv_dir in enumerate(candidates):
            t_path = conv_dir / ".system_generated" / "logs" / "transcript.jsonl"
            if not t_path.is_file():
                continue
            try:
                lines = t_path.read_text(encoding="utf-8", errors="replace").splitlines()
            except OSError:
                continue
            conv_last_ctx = 0
            for line in lines:
                line = line.strip()
                if not line:
                    continue
                try:
                    entry = json.loads(line)
                except json.JSONDecodeError:
                    continue
                ts_epoch = _parse_iso_epoch(str(entry.get("created_at") or entry.get("timestamp") or ""))
                model_str = str(entry.get("model") or "").strip()
                if model_str and ts_epoch >= active_model_ts:
                    active_model_ts = ts_epoch
                    active_model_raw = model_str

                in_t = int(entry.get("input_tokens") or 0)
                cache_t = int(entry.get("cache_read_tokens") or 0)
                out_t = int(entry.get("output_tokens") or 0)
                if in_t + cache_t + out_t > 0:
                    conv_last_ctx = in_t + cache_t + out_t

                if ts_epoch <= 0 or (now - ts_epoch) > seven_days:
                    continue
                tokens = in_t + out_t
                if tokens <= 0:
                    continue

                m_key = model_str or "unknown"
                stat = model_stats.setdefault(
                    m_key,
                    {
                        "id": m_key,
                        "label": _format_model_display(m_key),
                        "tokens7d": 0,
                        "tokens5h": 0,
                        "steps": 0,
                    },
                )
                stat["tokens7d"] += tokens
                stat["steps"] += 1
                if (now - ts_epoch) <= five_hours:
                    stat["tokens5h"] += tokens

                is_other = any(k in model_str.lower() for k in ("claude", "gpt", "o1", "o3", "o4", "openai", "anthropic"))
                if is_other:
                    o_week_used += tokens
                    if o_week_oldest == 0.0 or ts_epoch < o_week_oldest:
                        o_week_oldest = ts_epoch
                    if (now - ts_epoch) <= five_hours:
                        o_5h_used += tokens
                        if o_5h_oldest == 0.0 or ts_epoch < o_5h_oldest:
                            o_5h_oldest = ts_epoch
                else:
                    g_week_used += tokens
                    if g_week_oldest == 0.0 or ts_epoch < g_week_oldest:
                        g_week_oldest = ts_epoch
                    if (now - ts_epoch) <= five_hours:
                        g_5h_used += tokens
                        if g_5h_oldest == 0.0 or ts_epoch < g_5h_oldest:
                            g_5h_oldest = ts_epoch
            if idx_c == 0 and conv_last_ctx > 0:
                latest_context_used = conv_last_ctx

    try:
        listed = state.ls_client.call("ListConversations", {"pageSize": 25})
        for conv in listed.get("conversations") or []:
            if isinstance(conv, dict) and (conv.get("state") or {}).get("runState") == "RUN_STATE_RUNNING":
                active_runs += 1
    except Exception:
        pass

    def _apply_cal(window: dict[str, Any], cal_key: str) -> dict[str, Any]:
        raw_used = int(window["usedTokens"])
        entry = calibration.get(cal_key)
        if not isinstance(entry, dict):
            return {**window, "rawUsedTokens": raw_used}
        limit_t = window["limitTokens"]
        base_pct = max(0.0, min(100.0, float(entry.get("remainingPercent", window["remainingPercent"]))))
        base_raw_used = int(entry.get("baselineRawUsed", raw_used))
        delta_tokens = max(0, raw_used - base_raw_used)
        base_rem_t = int(limit_t * (base_pct / 100.0))
        rem_t = max(0, base_rem_t - delta_tokens)
        pct = (rem_t / max(1, limit_t)) * 100.0

        reset_at = float(entry.get("resetAtEpoch") or 0.0)
        if reset_at > 0:
            left_sec = reset_at - now
            reset_in = _format_reset_in(left_sec) if left_sec > 0 else "Resetting…"
        else:
            reset_in = str(entry.get("resetIn") or "").strip() or window["resetIn"]
        return {
            **window,
            "rawUsedTokens": raw_used,
            "remainingPercent": round(pct, 1),
            "remainingTokens": rem_t,
            "usedTokens": max(0, limit_t - rem_t),
            "resetIn": reset_in,
        }

    groups = [
        {
            "id": "gemini",
            "label": "Gemini Models",
            "weekly": _apply_cal(
                _build_quota_window(g_week_used, g_week_limit, g_week_oldest, seven_days, now),
                "geminiWeekly",
            ),
            "fiveHour": _apply_cal(
                _build_quota_window(g_5h_used, g_5h_limit, g_5h_oldest, five_hours, now),
                "gemini5h",
            ),
        },
        {
            "id": "claude_gpt",
            "label": "Claude and GPT models",
            "weekly": _apply_cal(
                _build_quota_window(o_week_used, o_week_limit, o_week_oldest, seven_days, now),
                "otherWeekly",
            ),
            "fiveHour": _apply_cal(
                _build_quota_window(o_5h_used, o_5h_limit, o_5h_oldest, five_hours, now),
                "other5h",
            ),
        },
    ]
    models_list = sorted(model_stats.values(), key=lambda x: x["tokens7d"], reverse=True)[:8]
    g_5h = groups[0]["fiveHour"]
    context_limit = 512_000
    return {
        "accountName": account_name,
        "accountConfigured": account_configured,
        "hostName": state.config.host_name,
        "mode": state.config.mode,
        "plan": plan,
        "activeModel": _format_model_display(active_model_raw),
        "activeModelRaw": active_model_raw,
        "contextUsed": latest_context_used,
        "contextLimit": context_limit,
        "contextPercent": round(min(100.0, (latest_context_used / context_limit) * 100.0), 1),
        "tokensUsedToday": g_5h["usedTokens"],
        "tokenLimit": g_5h["limitTokens"],
        "remainingTokens": g_5h["remainingTokens"],
        "remainingPercent": g_5h["remainingPercent"],
        "groups": groups,
        "models": models_list,
        "activeRuns": active_runs,
        "lsConfigured": state.ls_client.configured,
        "source": "live",
        "quotaSource": "calibrated" if calibration else "local-transcript",
        "updatedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(now)),
    }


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

            if path == "/api/account":
                self._send_json(200, get_account_and_usage(state))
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
                qs = urllib.parse.parse_qs(parsed.query)
                watch_conv = (qs.get("conversationId", [""])[0] or "").strip()
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                self.send_header("Cache-Control", "no-cache")
                self.send_header("Connection", "keep-alive")
                self._send_cors()
                self.end_headers()
                last_sig: tuple[Any, ...] | None = None
                last_state_key = ""
                try:
                    for tick in range(180):
                        if watch_conv:
                            if state.config.demo:
                                detail = state.get_demo_detail(watch_conv)
                                key = f"{detail['progress']['runState']}:{len(detail['messages'])}:{len(detail['traces'])}"
                                if key != last_state_key:
                                    last_state_key = key
                                    msg = f"event: session_update\ndata: {json.dumps(detail)}\n\n".encode("utf-8")
                                    self.wfile.write(msg)
                                    self.wfile.flush()
                            elif not state.ls_client.configured:
                                thread = state.threads.get_thread(watch_conv)
                                sig = _transcript_signature(state.config.app_data_dir, thread["historyIds"])
                                if sig != last_sig:
                                    last_sig = sig
                                    detail = build_local_conversation_detail(state, watch_conv)
                                    msg = f"event: session_update\ndata: {json.dumps(detail)}\n\n".encode("utf-8")
                                    self.wfile.write(msg)
                                    self.wfile.flush()
                            else:
                                thread = state.threads.get_thread(watch_conv)
                                sig = _transcript_signature(state.config.app_data_dir, thread["historyIds"])
                                if sig != last_sig or tick % 5 == 0:
                                    try:
                                        conv = state.ls_client.call(
                                            "GetConversation",
                                            {"conversationId": thread["activeId"]},
                                        )
                                        run_state = str((conv.get("state") or {}).get("runState") or "RUN_STATE_IDLE")
                                    except Exception:
                                        conv = {"id": thread["activeId"]}
                                        run_state = "RUN_STATE_IDLE"
                                    state_key = f"{sig}:{run_state}"
                                    if state_key != last_state_key:
                                        last_sig = sig
                                        last_state_key = state_key
                                        _, merged = state.load_thread_transcript(thread["rootId"])
                                        payload_s = {
                                            "conversation": conv,
                                            "threadId": thread["rootId"],
                                            "activeConversationId": thread["activeId"],
                                            "historyIds": thread["historyIds"],
                                            "messages": merged["messages"],
                                            "traces": merged["traces"],
                                            "steps": merged["steps"],
                                            "tokensUsed": merged["tokensUsed"],
                                            "progress": build_progress_snapshot(merged, run_state),
                                            "source": "live",
                                        }
                                        msg = f"event: session_update\ndata: {json.dumps(payload_s)}\n\n".encode("utf-8")
                                        self.wfile.write(msg)
                                        self.wfile.flush()
                        if tick % 3 == 0:
                            payload = {
                                "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
                                "uptimeSec": int(time.time() - state.started_at),
                                "previewsCount": len(scan_local_previews(demo=state.config.demo)),
                                "lsConfigured": state.ls_client.configured,
                            }
                            msg = f"event: heartbeat\ndata: {json.dumps(payload)}\n\n".encode("utf-8")
                            self.wfile.write(msg)
                            self.wfile.flush()
                        time.sleep(1.0)
                except (BrokenPipeError, ConnectionResetError, OSError):
                    return
                return

            if path == "/api/conversations":
                qs = urllib.parse.parse_qs(parsed.query)
                if state.config.demo:
                    items = list(state._demo_conversations.values())
                    self._send_json(200, {"conversations": items, "source": "demo"})
                    return
                if not state.ls_client.configured:
                    limit = min(int(qs.get("pageSize", ["30"])[0]), 100)
                    items = list_local_transcript_conversations(
                        state.config.app_data_dir,
                        state.config.mode,
                        limit=limit,
                    )
                    self._send_json(
                        200,
                        {
                            "conversations": state.threads.collapse_conversations(items),
                            "source": "local-transcript",
                        },
                    )
                    return
                try:
                    req_body: dict[str, Any] = {
                        "pageSize": min(int(qs.get("pageSize", ["25"])[0]), 100),
                        "includeArchived": qs.get("includeArchived", ["false"])[0].lower() == "true",
                    }
                    if "projectId" in qs and qs["projectId"][0]:
                        req_body["projectId"] = qs["projectId"][0]
                    result = state.ls_client.call("ListConversations", req_body)
                    convs = result.get("conversations") or []
                    if isinstance(convs, list) and not req_body["includeArchived"]:
                        result = {**result, "conversations": state.threads.collapse_conversations(convs)}
                    self._send_json(200, {**result, "source": "live"})
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            if path.startswith("/api/conversations/"):
                conv_id = urllib.parse.unquote(path.removeprefix("/api/conversations/"))
                if state.config.demo:
                    self._send_json(200, state.get_demo_detail(conv_id))
                    return
                if not state.ls_client.configured:
                    self._send_json(200, build_local_conversation_detail(state, conv_id))
                    return
                try:
                    thread, merged = state.load_thread_transcript(conv_id)
                    conv = state.ls_client.call("GetConversation", {"conversationId": thread["activeId"]})
                    run_state = str((conv.get("state") or {}).get("runState") or "RUN_STATE_IDLE")
                    self._send_json(
                        200,
                        {
                            "conversation": conv,
                            "threadId": thread["rootId"],
                            "activeConversationId": thread["activeId"],
                            "historyIds": thread["historyIds"],
                            "messages": merged["messages"],
                            "traces": merged["traces"],
                            "steps": merged["steps"],
                            "tokensUsed": merged["tokensUsed"],
                            "progress": build_progress_snapshot(merged, run_state),
                            "source": "live",
                        },
                    )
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
                if state.config.demo:
                    self._send_json(200, state.append_demo_prompt(conv_id, prompt_text))
                    return
                if not state.ls_client.configured:
                    self._send_json(
                        503,
                        {
                            "error": "Read-only local transcript sync active. Run bridge inside an Antigravity environment to dispatch live prompts."
                        },
                    )
                    return
                try:
                    thread, merged = state.load_thread_transcript(conv_id)
                    root_id = thread["rootId"]
                    prev_active_id = thread["activeId"]
                    title = thread["title"]
                    project_id = thread["projectId"]
                    if not title or not project_id:
                        try:
                            meta_conv = state.ls_client.call(
                                "GetConversation",
                                {"conversationId": prev_active_id},
                            )
                            ann = meta_conv.get("annotations") or {}
                            meta = meta_conv.get("metadata") or {}
                            st = meta_conv.get("state") or {}
                            title = title or str(ann.get("title") or st.get("summary") or f"Remote ({root_id[:8]})")
                            project_id = project_id or str(meta.get("projectId") or "")
                        except Exception:
                            title = title or f"Remote ({root_id[:8]})"

                    handoff_prompt = build_context_handoff_prompt(merged["messages"], prompt_text)
                    create_payload: dict[str, Any] = {
                        "title": title,
                        "tags": [f"remote-thread:{root_id}"],
                        "prompt": [{"text": handoff_prompt}],
                    }
                    if project_id:
                        create_payload["projectId"] = project_id
                    if body.get("model"):
                        create_payload["model"] = str(body["model"])

                    result = state.ls_client.call("CreateConversation", create_payload)
                    new_conv = result.get("conversation") or {}
                    new_conv_id = str(new_conv.get("id") or "")
                    archived_prev = False
                    if new_conv_id:
                        rec = state.threads.record_continuation(
                            root_id,
                            new_conv_id,
                            title=title,
                            project_id=project_id,
                        )
                        if rec["previousWasBridgeCreated"]:
                            try:
                                state.ls_client.call(
                                    "UpdateConversation",
                                    {
                                        "conversationId": rec["previousActiveId"],
                                        "annotations": {"archived": True},
                                    },
                                )
                                archived_prev = True
                            except Exception:
                                archived_prev = False

                    self._send_json(
                        201,
                        {
                            **result,
                            "threadId": root_id,
                            "activeConversationId": new_conv_id or prev_active_id,
                            "previousConversationId": prev_active_id,
                            "archivedPrevious": archived_prev,
                            "continued": True,
                            "status": "dispatched",
                            "reply": "Continued same thread with prior context. Live progress will stream shortly.",
                            "source": "live",
                        },
                    )
                except Exception as exc:
                    self._send_json(502, {"error": str(exc)})
                return

            if path == "/api/account":
                try:
                    body = self._read_json_body()
                except (ValueError, json.JSONDecodeError) as exc:
                    self._send_json(400, {"error": str(exc)})
                    return
                self._send_json(200, save_account_config(state, body))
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

                if state.config.demo:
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
                if not state.ls_client.configured:
                    self._send_json(
                        503,
                        {
                            "error": "Read-only local transcript sync active. Run bridge inside an Antigravity environment to create live tasks."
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

                if state.config.demo:
                    self._send_json(200, {"conversationId": conv_id, "annotations": body, "source": "demo"})
                    return
                if not state.ls_client.configured:
                    self._send_json(
                        503,
                        {
                            "error": "Read-only local transcript sync active. Run bridge inside an Antigravity environment to edit conversations."
                        },
                    )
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
                if state.config.demo:
                    self._send_json(200, {"deleted": conv_id, "source": "demo"})
                    return
                if not state.ls_client.configured:
                    self._send_json(
                        503,
                        {
                            "error": "Read-only local transcript sync active. Run bridge inside an Antigravity environment to delete conversations."
                        },
                    )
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

    lan_ip = detect_lan_ip()
    lan_url = f"http://{lan_ip}:{config.port}"
    pair_payload = json.dumps(
        {
            "host": config.host_name,
            "url": lan_url,
            "port": config.port,
            "mode": config.mode,
            "token": config.token,
        }
    )
    print("Antigravity Remote Bridge")
    print(f"  Version   : {BRIDGE_VERSION}")
    print(f"  Host      : {config.host_name} ({platform.system().lower()} / {config.mode})")
    print(f"  Bind      : http://{config.host}:{config.port}")
    print(f"  Phone URL : {lan_url}  (use this on Android / LAN)")
    print(f"  Emulator  : http://10.0.2.2:{config.port}  (Android Emulator)")
    print(f"  USB (adb) : adb reverse tcp:{config.port} tcp:{config.port}  ->  http://127.0.0.1:{config.port}")
    if state.config.demo:
        print("  LS Conn   : demo mode (--demo)")
    elif state.ls_client.configured:
        print("  LS Conn   : connected (live read/write)")
    else:
        print("  LS Conn   : local transcript sync (real sessions, read-only)")
        print("              Tip: run inside an Antigravity shell to also send prompts.")
    print(f"  Token     : {config.token}")
    print(f"  Pairing   : {pair_payload}")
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

