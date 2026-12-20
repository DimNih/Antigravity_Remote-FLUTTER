import 'package:material_ui/material_ui.dart';

enum HostSurface { desktopApp, ideExtension, simulator }

extension HostSurfaceX on HostSurface {
  String get label => switch (this) {
    HostSurface.desktopApp => 'Desktop App',
    HostSurface.ideExtension => 'IDE Extension',
    HostSurface.simulator => 'Simulator',
  };

  String get shortLabel => switch (this) {
    HostSurface.desktopApp => 'Desktop',
    HostSurface.ideExtension => 'IDE',
    HostSurface.simulator => 'Sim',
  };

  String get apiValue => switch (this) {
    HostSurface.desktopApp => 'desktop',
    HostSurface.ideExtension => 'ide-extension',
    HostSurface.simulator => 'simulator',
  };

  IconData get icon => switch (this) {
    HostSurface.desktopApp => Icons.desktop_windows_outlined,
    HostSurface.ideExtension => Icons.code_rounded,
    HostSurface.simulator => Icons.science_outlined,
  };
}

enum SessionRunState {
  running,
  waitingApproval,
  completed,
  failed,
  idle,
  cancelling,
}

extension SessionRunStateX on SessionRunState {
  String get label => switch (this) {
    SessionRunState.running => 'Running',
    SessionRunState.waitingApproval => 'Needs Review',
    SessionRunState.completed => 'Done',
    SessionRunState.failed => 'Failed',
    SessionRunState.idle => 'Idle',
    SessionRunState.cancelling => 'Stopping',
  };

  bool get needsAttention =>
      this == SessionRunState.waitingApproval || this == SessionRunState.failed;

  bool get isActive => this == SessionRunState.running;

  static SessionRunState fromApi(String raw) => switch (raw) {
    'RUN_STATE_RUNNING' => SessionRunState.running,
    'RUN_STATE_CANCELLING' => SessionRunState.cancelling,
    _ => SessionRunState.idle,
  };
}

enum RiskTier { autonomous, review, critical }

extension RiskTierX on RiskTier {
  String get label => switch (this) {
    RiskTier.autonomous => 'Auto',
    RiskTier.review => 'Review',
    RiskTier.critical => 'Critical',
  };
}

enum RoadmapStepState { pending, active, done, blocked }

@immutable
class HostNode {
  const HostNode({
    required this.id,
    required this.name,
    required this.url,
    required this.token,
    required this.surface,
    required this.platform,
    this.online = false,
    this.latencyMs = 0,
    this.lsConnected = false,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String url;
  final String token;
  final HostSurface surface;
  final String platform;
  final bool online;
  final int latencyMs;
  final bool lsConnected;
  final bool isDefault;

  bool get isSimulator => surface == HostSurface.simulator;

  HostNode copyWith({
    String? name,
    String? url,
    String? token,
    HostSurface? surface,
    String? platform,
    bool? online,
    int? latencyMs,
    bool? lsConnected,
  }) {
    return HostNode(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      token: token ?? this.token,
      surface: surface ?? this.surface,
      platform: platform ?? this.platform,
      online: online ?? this.online,
      latencyMs: latencyMs ?? this.latencyMs,
      lsConnected: lsConnected ?? this.lsConnected,
      isDefault: isDefault,
    );
  }
}

@immutable
class RoadmapStep {
  const RoadmapStep({
    required this.id,
    required this.label,
    required this.state,
    this.detail,
  });

  final String id;
  final String label;
  final RoadmapStepState state;
  final String? detail;

  RoadmapStep copyWith({RoadmapStepState? state, String? detail}) {
    return RoadmapStep(
      id: id,
      label: label,
      state: state ?? this.state,
      detail: detail ?? this.detail,
    );
  }
}

@immutable
class ToolTraceItem {
  const ToolTraceItem({
    required this.id,
    required this.command,
    required this.summary,
    required this.output,
    required this.duration,
    required this.succeeded,
    this.risk = RiskTier.autonomous,
    this.children = const [],
  });

  final String id;
  final String command;
  final String summary;
  final String output;
  final Duration duration;
  final bool succeeded;
  final RiskTier risk;
  final List<ToolTraceItem> children;
}

@immutable
class DiffCard {
  const DiffCard({
    required this.filePath,
    required this.intent,
    required this.addedLines,
    required this.removedLines,
    required this.snippet,
    this.risk = RiskTier.review,
  });

  final String filePath;
  final String intent;
  final int addedLines;
  final int removedLines;
  final String snippet;
  final RiskTier risk;
}

@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role, // 'user' | 'assistant' | 'system'
    required this.text,
    required this.timestamp,
    this.toolLabel,
  });

  final String id;
  final String role;
  final String text;
  final DateTime timestamp;
  final String? toolLabel;
}

@immutable
class SessionProgress {
  const SessionProgress({
    required this.phase,
    required this.completedSteps,
    required this.totalSteps,
    this.isThinking = false,
    this.activeTool = '',
    this.tokensUsed = 0,
    this.model = '',
  });

  final String phase;
  final int completedSteps;
  final int totalSteps;
  final bool isThinking;
  final String activeTool;
  final int tokensUsed;
  final String model;

  factory SessionProgress.fromJson(Map<String, dynamic> json) =>
      SessionProgress(
        phase: (json['phase'] ?? 'Ready').toString(),
        completedSteps: (json['completedSteps'] as num?)?.toInt() ?? 0,
        totalSteps: (json['totalSteps'] as num?)?.toInt() ?? 0,
        isThinking: json['isThinking'] == true,
        activeTool: (json['activeTool'] ?? '').toString(),
        tokensUsed: (json['tokensUsed'] as num?)?.toInt() ?? 0,
        model: (json['model'] ?? '').toString(),
      );
}

@immutable
class SessionDetailPayload {
  const SessionDetailPayload({
    required this.threadId,
    required this.activeConversationId,
    required this.state,
    required this.summary,
    required this.messages,
    required this.traces,
    required this.tokensUsed,
    this.progress,
    this.title,
  });

  final String threadId;
  final String activeConversationId;
  final SessionRunState state;
  final String summary;
  final List<ChatMessage> messages;
  final List<ToolTraceItem> traces;
  final int tokensUsed;
  final SessionProgress? progress;
  final String? title;

  factory SessionDetailPayload.fromJson(Map<String, dynamic> json) {
    final conv = (json['conversation'] as Map<String, dynamic>?) ?? const {};
    final ann = (conv['annotations'] as Map<String, dynamic>?) ?? const {};
    final st = (conv['state'] as Map<String, dynamic>?) ?? const {};
    final rawMsgs = (json['messages'] as List?) ?? const [];
    final rawTraces = (json['traces'] as List?) ?? const [];
    final progressJson = json['progress'] as Map<String, dynamic>?;

    final messages = rawMsgs.whereType<Map<String, dynamic>>().map((m) {
      final tsRaw = (m['timestamp'] ?? '').toString();
      return ChatMessage(
        id: (m['id'] ?? '').toString(),
        role: (m['role'] ?? 'assistant').toString(),
        text: (m['text'] ?? '').toString(),
        timestamp: DateTime.tryParse(tsRaw) ?? DateTime.now(),
        toolLabel: m['toolLabel']?.toString(),
      );
    }).toList();

    final traces = rawTraces.whereType<Map<String, dynamic>>().map((t) {
      return ToolTraceItem(
        id: (t['id'] ?? '').toString(),
        command: (t['command'] ?? '').toString(),
        summary: (t['summary'] ?? '').toString(),
        output: (t['output'] ?? '').toString(),
        duration: Duration(
          milliseconds: (t['durationMs'] as num?)?.toInt() ?? 0,
        ),
        succeeded: t['succeeded'] != false,
      );
    }).toList();

    final fallbackId = (conv['id'] ?? '').toString();
    final rawTitle = (ann['title'] ?? '').toString().trim();
    return SessionDetailPayload(
      threadId: (json['threadId'] ?? fallbackId).toString(),
      activeConversationId:
          (json['activeConversationId'] ?? fallbackId).toString(),
      state: SessionRunStateX.fromApi((st['runState'] ?? '').toString()),
      summary: (st['summary'] ?? '').toString(),
      messages: messages,
      traces: traces,
      tokensUsed: (json['tokensUsed'] as num?)?.toInt() ?? 0,
      progress: progressJson != null
          ? SessionProgress.fromJson(progressJson)
          : null,
      title: rawTitle.isNotEmpty ? rawTitle : null,
    );
  }
}

@immutable
class FollowUpResult {
  const FollowUpResult({
    required this.reply,
    required this.status,
    required this.threadId,
    required this.activeConversationId,
    this.archivedPrevious = false,
  });

  final String reply;
  final String status;
  final String threadId;
  final String activeConversationId;
  final bool archivedPrevious;
}

@immutable
class RemoteSession {
  const RemoteSession({
    required this.id,
    required this.title,
    required this.project,
    required this.branch,
    required this.summary,
    required this.latestCommand,
    required this.state,
    required this.risk,
    required this.surface,
    required this.updatedAt,
    required this.elapsed,
    required this.tokensUsed,
    required this.tokenBudget,
    this.pinned = false,
    this.starred = false,
    this.archived = false,
    this.tags = const [],
    this.roadmap = const [],
    this.traces = const [],
    this.diffs = const [],
    this.messages = const [],
    this.threadId,
    this.activeConversationId,
    this.progress,
  });

  final String id;
  final String title;
  final String project;
  final String branch;
  final String summary;
  final String latestCommand;
  final SessionRunState state;
  final RiskTier risk;
  final HostSurface surface;
  final DateTime updatedAt;
  final Duration elapsed;
  final int tokensUsed;
  final int tokenBudget;
  final bool pinned;
  final bool starred;
  final bool archived;
  final List<String> tags;
  final List<RoadmapStep> roadmap;
  final List<ToolTraceItem> traces;
  final List<DiffCard> diffs;
  final List<ChatMessage> messages;
  final String? threadId;
  final String? activeConversationId;
  final SessionProgress? progress;

  double get contextRatio =>
      tokenBudget <= 0 ? 0 : (tokensUsed / tokenBudget).clamp(0.0, 1.0);

  RemoteSession copyWith({
    String? title,
    String? summary,
    String? latestCommand,
    SessionRunState? state,
    RiskTier? risk,
    DateTime? updatedAt,
    Duration? elapsed,
    int? tokensUsed,
    bool? pinned,
    bool? starred,
    bool? archived,
    List<RoadmapStep>? roadmap,
    List<ToolTraceItem>? traces,
    List<DiffCard>? diffs,
    List<ChatMessage>? messages,
    String? threadId,
    String? activeConversationId,
    SessionProgress? progress,
  }) {
    return RemoteSession(
      id: id,
      title: title ?? this.title,
      project: project,
      branch: branch,
      summary: summary ?? this.summary,
      latestCommand: latestCommand ?? this.latestCommand,
      state: state ?? this.state,
      risk: risk ?? this.risk,
      surface: surface,
      updatedAt: updatedAt ?? this.updatedAt,
      elapsed: elapsed ?? this.elapsed,
      tokensUsed: tokensUsed ?? this.tokensUsed,
      tokenBudget: tokenBudget,
      pinned: pinned ?? this.pinned,
      starred: starred ?? this.starred,
      archived: archived ?? this.archived,
      tags: tags,
      roadmap: roadmap ?? this.roadmap,
      traces: traces ?? this.traces,
      diffs: diffs ?? this.diffs,
      messages: messages ?? this.messages,
      threadId: threadId ?? this.threadId,
      activeConversationId: activeConversationId ?? this.activeConversationId,
      progress: progress ?? this.progress,
    );
  }

  factory RemoteSession.fromBridgeJson(
    Map<String, dynamic> json, {
    HostSurface fallbackSurface = HostSurface.desktopApp,
    List<ToolTraceItem> traces = const [],
  }) {
    final metadata = (json['metadata'] as Map<String, dynamic>?) ?? const {};
    final annotations =
        (json['annotations'] as Map<String, dynamic>?) ?? const {};
    final stateObj = (json['state'] as Map<String, dynamic>?) ?? const {};

    final id = (json['id'] ?? '').toString();
    final rawTitle = (annotations['title'] ?? '').toString().trim();
    final summary = (stateObj['summary'] ?? '').toString().trim();
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (summary.isNotEmpty ? summary : 'Untitled session');
    final runState = SessionRunStateX.fromApi(
      (stateObj['runState'] ?? '').toString(),
    );
    final updateRaw = (stateObj['updateTime'] ?? metadata['createTime'] ?? '')
        .toString();
    final updatedAt = DateTime.tryParse(updateRaw) ?? DateTime.now();
    final envRaw = (metadata['environmentId'] ?? '').toString();
    final surface = switch (envRaw) {
      'ide-extension' => HostSurface.ideExtension,
      'desktop' => HostSurface.desktopApp,
      _ => fallbackSurface,
    };

    final rawTags = (annotations['tags'] as List?) ??
        (metadata['tags'] as List?) ??
        const [];
    final tags = rawTags.map((e) => e.toString()).toList();
    final project = (metadata['projectId'] ?? 'workspace').toString();

    return RemoteSession(
      id: id,
      title: title,
      project: project.isEmpty ? 'workspace' : project,
      branch: 'main',
      summary: summary.isEmpty ? 'Connected via companion bridge.' : summary,
      latestCommand: traces.isNotEmpty
          ? traces.last.command
          : (runState.isActive ? 'running agent turn…' : 'idle'),
      state: runState,
      risk: RiskTier.autonomous,
      surface: surface,
      updatedAt: updatedAt,
      elapsed: DateTime.now().difference(updatedAt).abs(),
      tokensUsed: 0,
      tokenBudget: 512000,
      pinned: annotations['pinned'] == true,
      starred: annotations['starred'] == true,
      archived: annotations['archived'] == true,
      tags: tags,
      traces: traces,
      threadId: json['threadId']?.toString(),
      activeConversationId: json['activeConversationId']?.toString(),
    );
  }
}

@immutable
class BridgeHealth {
  const BridgeHealth({
    required this.hostName,
    required this.platform,
    required this.mode,
    required this.lsConfigured,
    required this.demo,
    required this.uptimeSec,
    required this.latencyMs,
  });

  final String hostName;
  final String platform;
  final HostSurface mode;
  final bool lsConfigured;
  final bool demo;
  final int uptimeSec;
  final int latencyMs;
}

enum PreviewKind { web, android, api }

extension PreviewKindX on PreviewKind {
  String get label => switch (this) {
    PreviewKind.web => 'Web App',
    PreviewKind.android => 'Android',
    PreviewKind.api => 'API',
  };

  IconData get icon => switch (this) {
    PreviewKind.web => Icons.language_rounded,
    PreviewKind.android => Icons.android_rounded,
    PreviewKind.api => Icons.api_rounded,
  };

  static PreviewKind fromApi(String raw) => switch (raw.toLowerCase()) {
    'android' => PreviewKind.android,
    'api' => PreviewKind.api,
    _ => PreviewKind.web,
  };
}

@immutable
class LivePreview {
  const LivePreview({
    required this.id,
    required this.name,
    required this.kind,
    required this.framework,
    required this.port,
    required this.url,
    required this.emulatorUrl,
    required this.localUrl,
    this.isLive = true,
    this.latencyMs = 4,
    this.starred = false,
  });

  final String id;
  final String name;
  final PreviewKind kind;
  final String framework;
  final int port;
  final String url;
  final String emulatorUrl;
  final String localUrl;
  final bool isLive;
  final int latencyMs;
  final bool starred;

  LivePreview copyWith({bool? isLive, int? latencyMs, bool? starred}) {
    return LivePreview(
      id: id,
      name: name,
      kind: kind,
      framework: framework,
      port: port,
      url: url,
      emulatorUrl: emulatorUrl,
      localUrl: localUrl,
      isLive: isLive ?? this.isLive,
      latencyMs: latencyMs ?? this.latencyMs,
      starred: starred ?? this.starred,
    );
  }

  factory LivePreview.fromBridgeJson(Map<String, dynamic> json) {
    return LivePreview(
      id: (json['id'] ?? 'prev-${json['port']}').toString(),
      name: (json['name'] ?? 'Dev Server').toString(),
      kind: PreviewKindX.fromApi((json['kind'] ?? 'web').toString()),
      framework: (json['framework'] ?? 'HTTP').toString(),
      port: (json['port'] as num?)?.toInt() ?? 8080,
      url: (json['url'] ?? '').toString(),
      emulatorUrl: (json['emulatorUrl'] ?? json['url'] ?? '').toString(),
      localUrl: (json['localUrl'] ?? json['url'] ?? '').toString(),
      isLive: (json['status'] ?? 'live') == 'live',
      latencyMs: (json['latencyMs'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class DesktopProject {
  const DesktopProject({
    required this.name,
    required this.path,
    required this.stack,
  });

  final String name;
  final String path;
  final String stack;

  factory DesktopProject.fromJson(Map<String, dynamic> json) => DesktopProject(
    name: (json['name'] ?? 'Project').toString(),
    path: (json['path'] ?? '').toString(),
    stack: (json['stack'] ?? 'Folder').toString(),
  );
}

@immutable
class EmulatorStatus {
  const EmulatorStatus({
    required this.availableAvds,
    required this.runningDevices,
    required this.booted,
  });

  final List<String> availableAvds;
  final List<String> runningDevices;
  final bool booted;

  factory EmulatorStatus.fromJson(Map<String, dynamic> json) => EmulatorStatus(
    availableAvds: ((json['availableAvds'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    runningDevices: ((json['runningDevices'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    booted: json['booted'] == true,
  );
}

@immutable
class QuotaWindow {
  const QuotaWindow({
    required this.usedTokens,
    required this.limitTokens,
    required this.remainingTokens,
    required this.remainingPercent,
    this.resetIn = '',
  });

  final int usedTokens;
  final int limitTokens;
  final int remainingTokens;
  final double remainingPercent;
  final String resetIn;

  factory QuotaWindow.fromJson(Map<String, dynamic> json) => QuotaWindow(
    usedTokens: (json['usedTokens'] as num?)?.toInt() ?? 0,
    limitTokens: (json['limitTokens'] as num?)?.toInt() ?? 10000000,
    remainingTokens: (json['remainingTokens'] as num?)?.toInt() ?? 10000000,
    remainingPercent: (json['remainingPercent'] as num?)?.toDouble() ?? 100.0,
    resetIn: (json['resetIn'] ?? '').toString(),
  );
}

@immutable
class ModelGroupUsage {
  const ModelGroupUsage({
    required this.id,
    required this.label,
    required this.weekly,
    required this.fiveHour,
  });

  final String id;
  final String label;
  final QuotaWindow weekly;
  final QuotaWindow fiveHour;

  factory ModelGroupUsage.fromJson(Map<String, dynamic> json) =>
      ModelGroupUsage(
        id: (json['id'] ?? '').toString(),
        label: (json['label'] ?? 'Models').toString(),
        weekly: QuotaWindow.fromJson(
          (json['weekly'] as Map<String, dynamic>?) ?? const {},
        ),
        fiveHour: QuotaWindow.fromJson(
          (json['fiveHour'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}

@immutable
class ModelUsageItem {
  const ModelUsageItem({
    required this.id,
    required this.label,
    required this.tokens7d,
    required this.tokens5h,
    required this.steps,
  });

  final String id;
  final String label;
  final int tokens7d;
  final int tokens5h;
  final int steps;

  factory ModelUsageItem.fromJson(Map<String, dynamic> json) => ModelUsageItem(
    id: (json['id'] ?? '').toString(),
    label: (json['label'] ?? 'Model').toString(),
    tokens7d: (json['tokens7d'] as num?)?.toInt() ?? 0,
    tokens5h: (json['tokens5h'] as num?)?.toInt() ?? 0,
    steps: (json['steps'] as num?)?.toInt() ?? 0,
  );
}

@immutable
class AccountUsage {
  const AccountUsage({
    required this.accountName,
    required this.hostName,
    required this.mode,
    required this.plan,
    required this.activeModel,
    required this.tokensUsedToday,
    required this.tokenLimit,
    required this.remainingTokens,
    required this.remainingPercent,
    required this.activeRuns,
    required this.lsConfigured,
    required this.quotaSource,
    required this.updatedAt,
    this.contextUsed = 0,
    this.contextLimit = 512000,
    this.contextPercent = 0.0,
    this.groups = const [],
    this.models = const [],
  });

  final String accountName;
  final String hostName;
  final String mode;
  final String plan;
  final String activeModel;
  final int tokensUsedToday;
  final int tokenLimit;
  final int remainingTokens;
  final double remainingPercent;
  final int activeRuns;
  final bool lsConfigured;
  final String quotaSource;
  final DateTime updatedAt;
  final int contextUsed;
  final int contextLimit;
  final double contextPercent;
  final List<ModelGroupUsage> groups;
  final List<ModelUsageItem> models;

  double get usedRatio =>
      tokenLimit <= 0 ? 0.0 : (tokensUsedToday / tokenLimit).clamp(0.0, 1.0);

  factory AccountUsage.fromJson(Map<String, dynamic> json) {
    final rawGroups = (json['groups'] as List?) ?? const [];
    final rawModels = (json['models'] as List?) ?? const [];
    return AccountUsage(
      accountName: (json['accountName'] ?? 'local@host').toString(),
      hostName: (json['hostName'] ?? 'workstation').toString(),
      mode: (json['mode'] ?? 'desktop').toString(),
      plan: (json['plan'] ?? 'Local Antigravity').toString(),
      activeModel: (json['activeModel'] ?? 'Default').toString(),
      tokensUsedToday: (json['tokensUsedToday'] as num?)?.toInt() ?? 0,
      tokenLimit: (json['tokenLimit'] as num?)?.toInt() ?? 10000000,
      remainingTokens: (json['remainingTokens'] as num?)?.toInt() ?? 10000000,
      remainingPercent: (json['remainingPercent'] as num?)?.toDouble() ?? 100.0,
      activeRuns: (json['activeRuns'] as num?)?.toInt() ?? 0,
      lsConfigured: json['lsConfigured'] == true,
      quotaSource: (json['quotaSource'] ?? 'local-transcript').toString(),
      updatedAt:
          DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.now(),
      contextUsed: (json['contextUsed'] as num?)?.toInt() ?? 0,
      contextLimit: (json['contextLimit'] as num?)?.toInt() ?? 512000,
      contextPercent: (json['contextPercent'] as num?)?.toDouble() ?? 0.0,
      groups: rawGroups
          .whereType<Map<String, dynamic>>()
          .map(ModelGroupUsage.fromJson)
          .toList(),
      models: rawModels
          .whereType<Map<String, dynamic>>()
          .map(ModelUsageItem.fromJson)
          .toList(),
    );
  }
}
