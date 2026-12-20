import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/antigravity_models.dart';
import '../services/bridge_api_client.dart';
import '../services/simulator_data.dart';

class RemoteController extends ChangeNotifier {
  RemoteController({BridgeApiClient? apiClient})
    : _api = apiClient ?? BridgeApiClient() {
    _hosts = List<HostNode>.from(SimulatorData.initialHosts());
    _activeHostId = _hosts.first.id;
    _sessions = List<RemoteSession>.from(SimulatorData.initialSessions());
    _selectedSessionId = _sessions.first.id;
  }

  final BridgeApiClient _api;

  late List<HostNode> _hosts;
  late String _activeHostId;
  late List<RemoteSession> _sessions;
  String? _selectedSessionId;

  ThemeMode _themeMode = ThemeMode.dark;
  bool _isSyncing = false;
  bool _confirmCriticalActions = true;
  int _pollSeconds = 10;
  String? _lastError;
  DateTime _lastSyncedAt = DateTime.now();

  List<HostNode> get hosts => List.unmodifiable(_hosts);
  HostNode get activeHost =>
      _hosts.firstWhere((h) => h.id == _activeHostId, orElse: () => _hosts.first);
  List<RemoteSession> get sessions => List.unmodifiable(_sessions);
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
    );
    notifyListeners();
  }

  void sendFollowUp(String id, String prompt) {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;
    final idx = _sessions.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    final current = _sessions[idx];
    _sessions[idx] = current.copyWith(
      state: SessionRunState.running,
      summary: trimmed,
      latestCommand: 'prompt queued: $trimmed',
      updatedAt: DateTime.now(),
    );
    notifyListeners();
  }
}
