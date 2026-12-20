import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/antigravity_models.dart';
import '../services/bridge_api_client.dart';
import '../services/simulator_data.dart';

class RemoteController extends ChangeNotifier {
  RemoteController({BridgeApiClient? apiClient, bool startInDemo = false})
    : _api = apiClient ?? BridgeApiClient() {
    _hosts = List<HostNode>.from(SimulatorData.initialHosts());
    _activeHostId = _hosts.first.id;
    if (startInDemo) {
      _isPaired = true;
      _sessions = List<RemoteSession>.from(SimulatorData.initialSessions());
      _previews = List<LivePreview>.from(SimulatorData.initialPreviews());
      _projects = List<DesktopProject>.from(SimulatorData.initialProjects());
      _emulatorStatus = SimulatorData.initialEmulatorStatus();
      _selectedSessionId = _sessions.first.id;
    } else {
      _isPaired = false;
      _sessions = [];
      _previews = [];
      _projects = [];
      _emulatorStatus = const EmulatorStatus(
        availableAvds: [],
        runningDevices: [],
        booted: false,
      );
      _selectedSessionId = null;
    }
    _startRealtimeTicker();
  }

  final BridgeApiClient _api;
  Timer? _realtimeTimer;
  int _liveTick = 0;

  late List<HostNode> _hosts;
  late String _activeHostId;
  late List<RemoteSession> _sessions;
  late List<LivePreview> _previews;
  late List<DesktopProject> _projects;
  late EmulatorStatus _emulatorStatus;
  String? _selectedSessionId;
  late bool _isPaired;

  ThemeMode _themeMode = ThemeMode.light;
  bool _isSyncing = false;
  bool _confirmCriticalActions = true;
  bool _useEmulatorUrls = false;
  int _pollSeconds = 10;
  String? _lastError;
  DateTime _lastSyncedAt = DateTime.now();

  List<HostNode> get hosts => List.unmodifiable(_hosts);
  HostNode get activeHost =>
      _hosts.firstWhere((h) => h.id == _activeHostId, orElse: () => _hosts.first);
  List<RemoteSession> get sessions => List.unmodifiable(_sessions);
  List<LivePreview> get previews => List.unmodifiable(_previews);
  List<DesktopProject> get projects => List.unmodifiable(_projects);
  EmulatorStatus get emulatorStatus => _emulatorStatus;
  int get liveTick => _liveTick;
  bool get useEmulatorUrls => _useEmulatorUrls;
  bool get isPaired => _isPaired;

  void enterDemoMode() {
    _activeHostId = 'sim-local';
    _isPaired = true;
    _sessions = List<RemoteSession>.from(SimulatorData.initialSessions());
    _previews = List<LivePreview>.from(SimulatorData.initialPreviews());
    _projects = List<DesktopProject>.from(SimulatorData.initialProjects());
    _emulatorStatus = SimulatorData.initialEmulatorStatus();
    _selectedSessionId = _sessions.isNotEmpty ? _sessions.first.id : null;
    _lastError = null;
    _lastSyncedAt = DateTime.now();
    notifyListeners();
  }

  void unpairToLogin() {
    _isPaired = false;
    _lastError = null;
    notifyListeners();
  }

  Future<bool> pairAndLoadLiveHost({
    required String name,
    required String url,
    required String token,
    required HostSurface surface,
  }) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    final host = HostNode(
      id: 'host-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? normalized : name.trim(),
      url: normalized,
      token: token.trim(),
      surface: surface,
      platform: 'remote',
      online: false,
    );
    _lastError = null;
    try {
      final health = await _api.checkHealth(host);
      final liveHost = host.copyWith(
        name: name.trim().isEmpty ? health.hostName : name.trim(),
        platform: health.platform,
        surface: health.mode,
        online: true,
        latencyMs: health.latencyMs,
        lsConnected: health.lsConfigured,
      );
      _hosts = [liveHost, ..._hosts.where((h) => h.url != liveHost.url)];
      _activeHostId = liveHost.id;
      _useEmulatorUrls = normalized.contains('10.0.2.2');
      _isPaired = true;
      await refreshSessions();
      return true;
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
      return false;
    }
  }

  void _startRealtimeTicker() {
    _realtimeTimer?.cancel();
    _realtimeTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _liveTick++;
      var changed = false;
      for (var i = 0; i < _sessions.length; i++) {
        final s = _sessions[i];
        if (s.state.isActive) {
          _sessions[i] = RemoteSession(
            id: s.id,
            title: s.title,
            project: s.project,
            branch: s.branch,
            summary: s.summary,
            latestCommand: s.latestCommand,
            state: s.state,
            risk: s.risk,
            surface: s.surface,
            updatedAt: s.updatedAt,
            elapsed: s.elapsed + const Duration(seconds: 2),
            tokensUsed: s.tokensUsed,
            tokenBudget: s.tokenBudget,
            pinned: s.pinned,
            starred: s.starred,
            archived: s.archived,
            tags: s.tags,
            roadmap: s.roadmap,
            traces: s.traces,
            diffs: s.diffs,
          );
          changed = true;
        }
      }
      if (changed || _liveTick % 3 == 0) {
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _realtimeTimer?.cancel();
    super.dispose();
  }
  RemoteSession? get selectedSession {
    if (_selectedSessionId == null) return null;
    for (final s in _sessions) {
      if (s.id == _selectedSessionId) return s;
    }
    return _sessions.isNotEmpty ? _sessions.first : null;
  }

  ThemeMode get themeMode => _themeMode;
  bool get isSyncing => _isSyncing;
  bool get confirmCriticalActions => _confirmCriticalActions;
  int get pollSeconds => _pollSeconds;
  String? get lastError => _lastError;
  DateTime get lastSyncedAt => _lastSyncedAt;

  List<RemoteSession> get attentionSessions => _sessions
      .where((s) => !s.archived && s.state.needsAttention)
      .toList();

  List<RemoteSession> get activeSessions =>
      _sessions.where((s) => !s.archived && s.state.isActive).toList();

  List<RemoteSession> get completedSessions =>
      _sessions.where((s) => !s.archived && !s.state.needsAttention && !s.state.isActive).toList();

  int get pendingCount => attentionSessions.length;
  int get runningCount => activeSessions.length;

  void selectSession(String id) {
    _selectedSessionId = id;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void setConfirmCriticalActions(bool value) {
    _confirmCriticalActions = value;
    notifyListeners();
  }

  void setPollSeconds(int seconds) {
    _pollSeconds = seconds;
    notifyListeners();
  }

  void setUseEmulatorUrls(bool value) {
    _useEmulatorUrls = value;
    notifyListeners();
  }

  void togglePreviewStar(String id) {
    final idx = _previews.indexWhere((p) => p.id == id);
    if (idx == -1) return;
    _previews[idx] = _previews[idx].copyWith(starred: !_previews[idx].starred);
    notifyListeners();
  }

  void addCustomPreview({
    required String name,
    required String url,
    PreviewKind kind = PreviewKind.web,
    String framework = 'Custom URL',
  }) {
    final clean = url.trim();
    if (clean.isEmpty) return;
    final parsed = Uri.tryParse(clean);
    final port = parsed?.hasPort == true ? parsed!.port : 443;
    final preview = LivePreview(
      id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? clean : name.trim(),
      kind: kind,
      framework: framework,
      port: port,
      url: clean,
      emulatorUrl: clean.replaceAll('127.0.0.1', '10.0.2.2').replaceAll('localhost', '10.0.2.2'),
      localUrl: clean,
      isLive: true,
      latencyMs: 1,
    );
    _previews = [preview, ..._previews];
    notifyListeners();
  }

  String resolvePreviewUrl(LivePreview preview) =>
      _useEmulatorUrls ? preview.emulatorUrl : preview.url;

  String emulatorFrameUrl({int? nonce}) =>
      _api.emulatorFrameUrl(activeHost, nonce: nonce);

  Future<String> openProjectOnHost(
    DesktopProject project, {
    String app = 'antigravity',
  }) async {
    if (activeHost.isSimulator) {
      return 'Simulated: opened ${project.name} in $app';
    }
    return _api.openProjectInIde(activeHost, path: project.path, app: app);
  }

  Future<String> launchHostEmulator(String avd) async {
    if (activeHost.isSimulator) {
      _emulatorStatus = EmulatorStatus(
        availableAvds: _emulatorStatus.availableAvds,
        runningDevices: ['emulator-5554'],
        booted: true,
      );
      notifyListeners();
      return 'Simulated: launched $avd on desktop';
    }
    await _api.launchEmulator(activeHost, avd);
    return 'Launching $avd on ${activeHost.name}';
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  Future<void> switchHost(String hostId) async {
    final target = _hosts.firstWhere(
      (h) => h.id == hostId,
      orElse: () => _hosts.first,
    );
    _activeHostId = target.id;
    _lastError = null;
    notifyListeners();
    await refreshSessions();
  }

  Future<bool> addAndProbeHost({
    required String name,
    required String url,
    required String token,
    required HostSurface surface,
  }) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    final draft = HostNode(
      id: 'host-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? normalized : name.trim(),
      url: normalized,
      token: token.trim(),
      surface: surface,
      platform: 'remote',
      online: false,
    );
    _hosts = [..._hosts, draft];
    _activeHostId = draft.id;
    notifyListeners();
    return probeHost(draft.id);
  }

  Future<bool> probeHost(String hostId) async {
    final idx = _hosts.indexWhere((h) => h.id == hostId);
    if (idx == -1) return false;
    final host = _hosts[idx];
    if (host.isSimulator) {
      _hosts[idx] = host.copyWith(online: true, latencyMs: 2, lsConnected: true);
      notifyListeners();
      return true;
    }

    try {
      final health = await _api.checkHealth(host);
      _hosts[idx] = host.copyWith(
        name: host.name.isEmpty ? health.hostName : host.name,
        platform: health.platform,
        surface: health.mode,
        online: true,
        latencyMs: health.latencyMs,
        lsConnected: health.lsConfigured,
      );
      _lastError = null;
      notifyListeners();
      if (_activeHostId == hostId) {
        await refreshSessions();
      }
      return true;
    } catch (e) {
      _hosts[idx] = host.copyWith(online: false, latencyMs: 0, lsConnected: false);
      _lastError = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> refreshSessions() async {
    final host = activeHost;
    _isSyncing = true;
    _lastError = null;
    notifyListeners();

    try {
      if (host.isSimulator) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        _lastSyncedAt = DateTime.now();
      } else {
        final items = await _api.listConversations(host);
        _sessions = items;
        try {
          _previews = await _api.listPreviews(host);
        } catch (_) {
          // Keep existing previews if bridge is older version without /api/previews.
        }
        try {
          _projects = await _api.listProjects(host);
        } catch (_) {}
        try {
          _emulatorStatus = await _api.getEmulatorStatus(host);
        } catch (_) {}
        if (_sessions.isNotEmpty &&
            !_sessions.any((s) => s.id == _selectedSessionId)) {
          _selectedSessionId = _sessions.first.id;
        }
        _lastSyncedAt = DateTime.now();
      }
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<RemoteSession?> createTask({
    required String title,
    required String prompt,
    String model = 'flash',
    List<String> tags = const [],
  }) async {
    final host = activeHost;
    if (host.isSimulator) {
      final created = RemoteSession(
        id: 'sim-${DateTime.now().millisecondsSinceEpoch}',
        title: title.trim().isEmpty ? 'Remote task' : title.trim(),
        project: 'antigravity-remote',
        branch: 'main',
        summary: prompt.trim(),
        latestCommand: 'running: analyzing workspace context',
        state: SessionRunState.running,
        risk: RiskTier.autonomous,
        surface: host.surface,
        updatedAt: DateTime.now(),
        elapsed: Duration.zero,
        tokensUsed: 1800,
        tokenBudget: 128000,
        tags: tags,
        roadmap: const [
          RoadmapStep(
            id: 'r1',
            label: 'Read prompt & inspect repository',
            state: RoadmapStepState.active,
          ),
          RoadmapStep(
            id: 'r2',
            label: 'Implement requested change',
            state: RoadmapStepState.pending,
          ),
          RoadmapStep(
            id: 'r3',
            label: 'Run verification tests',
            state: RoadmapStepState.pending,
          ),
        ],
        messages: [
          ChatMessage(
            id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
            role: 'user',
            text: prompt.trim(),
            timestamp: DateTime.now(),
          ),
        ],
      );
      _sessions = [created, ..._sessions];
      _selectedSessionId = created.id;
      notifyListeners();
      return created;
    }

    try {
      final created = await _api.createConversation(
        host,
        title: title,
        prompt: prompt,
        model: model,
        tags: tags,
      );
      _sessions = [created, ..._sessions];
      _selectedSessionId = created.id;
      _lastError = null;
      notifyListeners();
      return created;
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
      return null;
    }
  }

  Future<void> togglePin(String id) async {
    final idx = _sessions.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    final nextPinned = !_sessions[idx].pinned;
    _sessions[idx] = _sessions[idx].copyWith(
      pinned: nextPinned,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    if (!activeHost.isSimulator) {
      try {
        await _api.updateAnnotations(activeHost, id, {'pinned': nextPinned});
      } catch (e) {
        _lastError = e.toString();
        notifyListeners();
      }
    }
  }

  void approveSession(String id) {
    final idx = _sessions.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    final current = _sessions[idx];
    final nextRoadmap = current.roadmap
        .map(
          (step) => step.state == RoadmapStepState.blocked
              ? step.copyWith(state: RoadmapStepState.done, detail: 'Approved remotely.')
              : step,
        )
        .toList();
    _sessions[idx] = current.copyWith(
      state: SessionRunState.running,
      risk: RiskTier.autonomous,
      latestCommand: 'approved remotely: resuming execution',
      updatedAt: DateTime.now(),
      roadmap: nextRoadmap,
      messages: [
        ...current.messages,
        ChatMessage(
          id: 'sys-${DateTime.now().millisecondsSinceEpoch}',
          role: 'system',
          text: 'Checkpoint approved remotely. Agent resumed execution.',
          timestamp: DateTime.now(),
        ),
      ],
    );
    notifyListeners();
  }

  void rejectSession(String id) {
    final idx = _sessions.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    final current = _sessions[idx];
    _sessions[idx] = current.copyWith(
      state: SessionRunState.idle,
      latestCommand: 'paused: checkpoint rejected by user',
      updatedAt: DateTime.now(),
      messages: [
        ...current.messages,
        ChatMessage(
          id: 'sys-${DateTime.now().millisecondsSinceEpoch}',
          role: 'system',
          text: 'Checkpoint paused / rejected by user.',
          timestamp: DateTime.now(),
        ),
      ],
    );
    notifyListeners();
  }

  void sendFollowUp(String id, String prompt) {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;
    final idx = _sessions.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    final current = _sessions[idx];
    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: 'u-${now.millisecondsSinceEpoch}',
      role: 'user',
      text: trimmed,
      timestamp: now,
    );
    _sessions[idx] = current.copyWith(
      state: SessionRunState.running,
      summary: trimmed,
      latestCommand: 'prompt queued: $trimmed',
      updatedAt: now,
      messages: [...current.messages, userMsg],
    );
    notifyListeners();

    if (activeHost.isSimulator) {
      // Simulate Antigravity executing a real follow-up turn cleanly.
      Future<void>.delayed(const Duration(milliseconds: 650), () {
        final targetIdx = _sessions.indexWhere((s) => s.id == id);
        if (targetIdx == -1) return;
        final latest = _sessions[targetIdx];
        final doneAt = DateTime.now();
        final newTrace = ToolTraceItem(
          id: 'tr-${doneAt.millisecondsSinceEpoch}',
          command: 'antigravity.run "$trimmed"',
          summary: 'Processed prompt and verified workspace state',
          output: 'Executed follow-up instruction cleanly (simulated turn).',
          duration: const Duration(milliseconds: 650),
          succeeded: true,
        );
        final reply = ChatMessage(
          id: 'a-${doneAt.millisecondsSinceEpoch}',
          role: 'assistant',
          text:
              'Done processing: "$trimmed"\nWorkspace checks completed with no errors. Ready for your next instruction.',
          timestamp: doneAt,
          toolLabel: 'agent_turn · completed',
        );
        _sessions[targetIdx] = latest.copyWith(
          state: SessionRunState.completed,
          latestCommand: 'completed: $trimmed',
          updatedAt: doneAt,
          traces: [...latest.traces, newTrace],
          messages: [...latest.messages, reply],
        );
        notifyListeners();
      });
    } else {
      _api.sendFollowUpPrompt(activeHost, id, trimmed).then((replyText) {
        final targetIdx = _sessions.indexWhere((s) => s.id == id);
        if (targetIdx == -1) return;
        final latest = _sessions[targetIdx];
        final doneAt = DateTime.now();
        _sessions[targetIdx] = latest.copyWith(
          state: SessionRunState.running,
          latestCommand: 'dispatched: $trimmed',
          updatedAt: doneAt,
          messages: [
            ...latest.messages,
            ChatMessage(
              id: 'a-${doneAt.millisecondsSinceEpoch}',
              role: 'assistant',
              text: replyText,
              timestamp: doneAt,
              toolLabel: 'live_bridge · dispatched',
            ),
          ],
        );
        notifyListeners();
      }).catchError((Object err) {
        _lastError = err.toString();
        notifyListeners();
      });
    }
  }
}
