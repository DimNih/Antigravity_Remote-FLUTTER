import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/antigravity_models.dart';
import '../services/bridge_api_client.dart';

class RemoteController extends ChangeNotifier {
  RemoteController({
    BridgeApiClient? apiClient,
    bool isPaired = false,
    List<HostNode>? initialHosts,
    List<RemoteSession>? initialSessions,
    List<LivePreview>? initialPreviews,
    List<DesktopProject>? initialProjects,
    EmulatorStatus? initialEmulatorStatus,
    AccountUsage? initialAccountUsage,
  }) : _api = apiClient ?? BridgeApiClient() {
    _hosts = initialHosts != null ? List<HostNode>.from(initialHosts) : [];
    _activeHostId = _hosts.isNotEmpty ? _hosts.first.id : '';
    _isPaired = isPaired;
    _sessions = initialSessions != null
        ? List<RemoteSession>.from(initialSessions)
        : [];
    _previews = initialPreviews != null
        ? List<LivePreview>.from(initialPreviews)
        : [];
    _projects = initialProjects != null
        ? List<DesktopProject>.from(initialProjects)
        : [];
    _emulatorStatus = initialEmulatorStatus ??
        const EmulatorStatus(
          availableAvds: [],
          runningDevices: [],
          booted: false,
        );
    _accountUsage = initialAccountUsage;
    _selectedSessionId = _sessions.isNotEmpty ? _sessions.first.id : null;
    _startRealtimeTicker();
  }

  final BridgeApiClient _api;
  Timer? _realtimeTimer;
  Timer? _detailPollTimer;
  StreamSubscription<SessionDetailPayload>? _sseSub;
  String? _watchingSessionId;
  bool _isLoadingDetail = false;
  bool _liveStreamConnected = false;
  int _liveTick = 0;

  bool get isLoadingDetail => _isLoadingDetail;
  bool get liveStreamConnected => _liveStreamConnected;
  String? get watchingSessionId => _watchingSessionId;

  late List<HostNode> _hosts;
  late String _activeHostId;
  late List<RemoteSession> _sessions;
  late List<LivePreview> _previews;
  late List<DesktopProject> _projects;
  late EmulatorStatus _emulatorStatus;
  AccountUsage? _accountUsage;
  String? _selectedSessionId;
  late bool _isPaired;

  ThemeMode _themeMode = ThemeMode.light;
  bool _isSyncing = false;
  bool _confirmCriticalActions = true;
  bool _useEmulatorUrls = false;
  int _pollSeconds = 10;
  String? _lastError;
  DateTime _lastSyncedAt = DateTime.now();

  static const HostNode _disconnectedHost = HostNode(
    id: '',
    name: 'Not connected',
    url: '',
    token: '',
    surface: HostSurface.desktopApp,
    platform: 'remote',
    online: false,
  );

  List<HostNode> get hosts => List.unmodifiable(_hosts);
  HostNode get activeHost => _hosts.isEmpty
      ? _disconnectedHost
      : _hosts.firstWhere(
          (h) => h.id == _activeHostId,
          orElse: () => _hosts.first,
        );
  List<RemoteSession> get sessions => List.unmodifiable(_sessions);
  List<LivePreview> get previews => List.unmodifiable(_previews);
  List<DesktopProject> get projects => List.unmodifiable(_projects);
  EmulatorStatus get emulatorStatus => _emulatorStatus;
  AccountUsage? get accountUsage => _accountUsage;
  int get liveTick => _liveTick;
  bool get useEmulatorUrls => _useEmulatorUrls;
  bool get isPaired => _isPaired;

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
          _sessions[i] = s.copyWith(
            elapsed: s.elapsed + const Duration(seconds: 2),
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
    _detailPollTimer?.cancel();
    _sseSub?.cancel();
    super.dispose();
  }

  void startWatchingSession(String id) {
    if (_watchingSessionId == id && (_sseSub != null || _detailPollTimer != null)) {
      return;
    }
    stopWatchingSession();
    _watchingSessionId = id;
    if (activeHost.isSimulator) {
      _liveStreamConnected = true;
      notifyListeners();
      return;
    }

    unawaited(refreshSessionDetail(id));
    _connectSessionSse(id);
    _detailPollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_watchingSessionId != id || activeHost.isSimulator) return;
      if (!_liveStreamConnected) {
        unawaited(refreshSessionDetail(id));
        _connectSessionSse(id);
      }
    });
  }

  void stopWatchingSession() {
    _watchingSessionId = null;
    _liveStreamConnected = false;
    _detailPollTimer?.cancel();
    _detailPollTimer = null;
    _sseSub?.cancel();
    _sseSub = null;
  }

  void _connectSessionSse(String id) {
    final host = activeHost;
    if (host.isSimulator) return;
    _sseSub?.cancel();
    _sseSub = _api
        .watchConversationEvents(host, id)
        .listen(
          (payload) {
            if (_watchingSessionId != id) return;
            _liveStreamConnected = true;
            _applyDetailPayload(id, payload);
          },
          onError: (_) {
            _liveStreamConnected = false;
            notifyListeners();
          },
          onDone: () {
            _liveStreamConnected = false;
            notifyListeners();
          },
          cancelOnError: true,
        );
  }

  Future<void> refreshSessionDetail(String id) async {
    final host = activeHost;
    if (host.isSimulator) return;
    _isLoadingDetail = true;
    notifyListeners();
    try {
      final detail = await _api.getConversationDetail(host, id);
      _applyDetailPayload(id, detail);
      _lastError = null;
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _isLoadingDetail = false;
      notifyListeners();
    }
  }

  void _applyDetailPayload(String sessionId, SessionDetailPayload detail) {
    final idx = _sessions.indexWhere(
      (s) =>
          s.id == sessionId ||
          s.threadId == detail.threadId ||
          s.activeConversationId == detail.activeConversationId,
    );
    if (idx == -1) return;
    final current = _sessions[idx];
    final List<ChatMessage> nextMessages;
    if (detail.messages.isEmpty) {
      nextMessages = current.messages;
    } else {
      final serverTexts = detail.messages
          .where((m) => m.role == 'user')
          .map((m) => m.text.trim())
          .toSet();
      final pendingLocalUsers = current.messages.where(
        (m) =>
            m.role == 'user' &&
            m.id.startsWith('u-') &&
            !serverTexts.contains(m.text.trim()),
      );
      nextMessages = [...detail.messages, ...pendingLocalUsers];
    }
    final nextTraces =
        detail.traces.isNotEmpty ? detail.traces : current.traces;
    final nextState = detail.state;
    _sessions[idx] = current.copyWith(
      title: detail.title ?? current.title,
      summary: detail.summary.trim().isNotEmpty
          ? detail.summary.trim()
          : current.summary,
      latestCommand: detail.progress?.phase ?? current.latestCommand,
      state: nextState,
      tokensUsed: detail.tokensUsed > 0 ? detail.tokensUsed : current.tokensUsed,
      messages: nextMessages,
      traces: nextTraces,
      threadId: detail.threadId,
      activeConversationId: detail.activeConversationId,
      progress: detail.progress ?? current.progress,
      updatedAt: DateTime.now(),
    );
    _lastSyncedAt = DateTime.now();
    notifyListeners();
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

  Future<void> updateAccountConfig(Map<String, dynamic> payload) async {
    final host = activeHost;
    if (host.isSimulator || host.url.isEmpty) return;
    try {
      _accountUsage = await _api.updateAccountConfig(host, payload);
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
    }
  }

  Future<void> refreshAccountUsage() async {
    final host = activeHost;
    if (host.isSimulator) {
      _accountUsage = AccountUsage(
        accountName: 'demo@simulator',
        hostName: 'Built-in Simulator',
        mode: 'simulator',
        plan: 'Demo Simulator',
        activeModel: 'Gemini Helium (Medium)',
        tokensUsedToday: 4300000,
        tokenLimit: 10000000,
        remainingTokens: 5700000,
        remainingPercent: 57.0,
        activeRuns: runningCount,
        lsConfigured: true,
        quotaSource: 'demo',
        updatedAt: DateTime.now(),
        groups: const [
          ModelGroupUsage(
            id: 'gemini',
            label: 'Gemini Models',
            weekly: QuotaWindow(
              usedTokens: 4400000,
              limitTokens: 40000000,
              remainingTokens: 35600000,
              remainingPercent: 89.0,
              resetIn: 'Resets in 6d 11h',
            ),
            fiveHour: QuotaWindow(
              usedTokens: 4300000,
              limitTokens: 10000000,
              remainingTokens: 5700000,
              remainingPercent: 57.0,
              resetIn: 'Resets in 1h 8m',
            ),
          ),
          ModelGroupUsage(
            id: 'claude_gpt',
            label: 'Claude and GPT models',
            weekly: QuotaWindow(
              usedTokens: 10000000,
              limitTokens: 20000000,
              remainingTokens: 10000000,
              remainingPercent: 50.0,
              resetIn: 'Resets in 4d 22h',
            ),
            fiveHour: QuotaWindow(
              usedTokens: 0,
              limitTokens: 5000000,
              remainingTokens: 5000000,
              remainingPercent: 100.0,
            ),
          ),
        ],
      );
      notifyListeners();
      return;
    }
    try {
      _accountUsage = await _api.getAccountUsage(host);
      notifyListeners();
    } catch (_) {}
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
        final existingById = {for (final s in _sessions) s.id: s};
        _sessions = items.map((item) {
          final prev = existingById[item.id];
          if (prev == null) return item;
          return item.copyWith(
            messages: prev.messages,
            traces: prev.traces.isNotEmpty ? prev.traces : item.traces,
            tokensUsed: prev.tokensUsed > 0 ? prev.tokensUsed : item.tokensUsed,
            threadId: item.threadId ?? prev.threadId,
            activeConversationId:
                item.activeConversationId ?? prev.activeConversationId,
            progress: prev.progress,
          );
        }).toList();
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
        try {
          _accountUsage = await _api.getAccountUsage(host);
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
      final targetConvId = current.activeConversationId ?? id;
      _sessions[idx] = _sessions[idx].copyWith(
        progress: SessionProgress(
          phase: 'Sending prompt to Antigravity…',
          completedSteps: current.progress?.completedSteps ?? current.messages.length,
          totalSteps: (current.progress?.completedSteps ?? current.messages.length) + 1,
          isThinking: true,
          tokensUsed: current.tokensUsed,
          model: current.progress?.model ?? '',
        ),
      );
      notifyListeners();

      _api.sendFollowUpPrompt(activeHost, targetConvId, trimmed).then((result) {
        final targetIdx = _sessions.indexWhere((s) => s.id == id);
        if (targetIdx == -1) return;
        final latest = _sessions[targetIdx];
        final doneAt = DateTime.now();
        _sessions[targetIdx] = latest.copyWith(
          state: SessionRunState.running,
          latestCommand: 'dispatched: $trimmed',
          updatedAt: doneAt,
          threadId: result.threadId,
          activeConversationId: result.activeConversationId,
          progress: SessionProgress(
            phase: result.archivedPrevious
                ? 'Continued same thread · Waiting for AI…'
                : 'Live turn started · Waiting for AI…',
            completedSteps: latest.progress?.completedSteps ?? latest.messages.length,
            totalSteps: (latest.progress?.completedSteps ?? latest.messages.length) + 1,
            isThinking: true,
            tokensUsed: latest.tokensUsed,
            model: latest.progress?.model ?? '',
          ),
          messages: [
            ...latest.messages,
            ChatMessage(
              id: 'sys-${doneAt.millisecondsSinceEpoch}',
              role: 'system',
              text: result.reply,
              timestamp: doneAt,
            ),
          ],
        );
        notifyListeners();
        unawaited(refreshSessionDetail(id));
        if (_watchingSessionId == id) {
          _connectSessionSse(id);
        }
      }).catchError((Object err) {
        _lastError = err.toString();
        final targetIdx = _sessions.indexWhere((s) => s.id == id);
        if (targetIdx != -1) {
          _sessions[targetIdx] = _sessions[targetIdx].copyWith(
            state: SessionRunState.failed,
            progress: SessionProgress(
              phase: 'Prompt failed: $err',
              completedSteps: _sessions[targetIdx].progress?.completedSteps ?? 0,
              totalSteps: _sessions[targetIdx].progress?.totalSteps ?? 0,
              isThinking: false,
            ),
          );
        }
        notifyListeners();
      });
    }
  }
}
