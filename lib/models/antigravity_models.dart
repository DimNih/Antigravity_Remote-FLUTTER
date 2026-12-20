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

  double get contextRatio =>
      tokenBudget <= 0 ? 0 : (tokensUsed / tokenBudget).clamp(0.0, 1.0);

  RemoteSession copyWith({
    String? title,
    String? summary,
    String? latestCommand,
    SessionRunState? state,
    RiskTier? risk,
    DateTime? updatedAt,
    bool? pinned,
    bool? starred,
    bool? archived,
    List<RoadmapStep>? roadmap,
    List<ToolTraceItem>? traces,
    List<DiffCard>? diffs,
    List<ChatMessage>? messages,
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
      elapsed: elapsed,
      tokensUsed: tokensUsed,
      tokenBudget: tokenBudget,
      pinned: pinned ?? this.pinned,
      starred: starred ?? this.starred,
      archived: archived ?? this.archived,
      tags: tags,
      roadmap: roadmap ?? this.roadmap,
      traces: traces ?? this.traces,
      diffs: diffs ?? this.diffs,
      messages: messages ?? this.messages,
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
      tokenBudget: 128000,
      pinned: annotations['pinned'] == true,
      starred: annotations['starred'] == true,
      archived: annotations['archived'] == true,
      tags: tags,
      traces: traces,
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
