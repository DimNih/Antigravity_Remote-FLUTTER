import 'package:antigravity_remote/models/antigravity_models.dart';

class SimulatorData {
  static List<HostNode> initialHosts() => const [
    HostNode(
      id: 'sim-local',
      name: 'Built-in Simulator',
      url: 'simulator://local',
      token: 'demo',
      surface: HostSurface.simulator,
      platform: 'offline',
      online: true,
      latencyMs: 2,
      lsConnected: true,
      isDefault: true,
    ),
    HostNode(
      id: 'laptop-desktop',
      name: 'dimas-linux-desktop',
      url: 'http://127.0.0.1:8787',
      token: '',
      surface: HostSurface.desktopApp,
      platform: 'linux',
      online: false,
      latencyMs: 0,
      lsConnected: false,
    ),
    HostNode(
      id: 'workstation-ide',
      name: 'vscode-antigravity-ext',
      url: 'http://192.168.1.40:8787',
      token: '',
      surface: HostSurface.ideExtension,
      platform: 'windows',
      online: false,
      latencyMs: 0,
      lsConnected: false,
    ),
  ];

  static List<RemoteSession> initialSessions() {
    final now = DateTime.now();
    return [
      RemoteSession(
        id: 'sim-ws-backoff',
        title: 'Approve database migration guard',
        project: 'antigravity-remote',
        branch: 'feat/sync-engine',
        summary:
            'Agent prepared a schema migration guard before applying v2 table indexes. Awaiting human approval.',
        latestCommand: 'awaiting approval: psql --migrate=dry-run',
        state: SessionRunState.waitingApproval,
        risk: RiskTier.critical,
        surface: HostSurface.desktopApp,
        updatedAt: now.subtract(const Duration(minutes: 2)),
        elapsed: const Duration(minutes: 4, seconds: 18),
        tokensUsed: 42600,
        tokenBudget: 128000,
        pinned: true,
        starred: true,
        tags: const ['migration', 'backend'],
        roadmap: const [
          RoadmapStep(
            id: 'r1',
            label: 'Inspect existing table constraints',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r2',
            label: 'Draft idempotent migration script',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r3',
            label: 'Confirm destructive index drop',
            state: RoadmapStepState.blocked,
            detail: 'Human checkpoint required before executing DDL.',
          ),
          RoadmapStep(
            id: 'r4',
            label: 'Run integration tests',
            state: RoadmapStepState.pending,
          ),
        ],
        traces: const [
          ToolTraceItem(
            id: 't1',
            command: 'read_file migrations/004_sessions.sql',
            summary: 'Checked current foreign keys and index names',
            output: 'CREATE INDEX idx_sessions_host ON sessions(host_id);',
            duration: Duration(milliseconds: 340),
            succeeded: true,
            children: [
              ToolTraceItem(
                id: 't1a',
                command: 'rg "idx_sessions_host" src/',
                summary: 'No raw SQL hint references found',
                output: '0 matches',
                duration: Duration(milliseconds: 112),
                succeeded: true,
              ),
            ],
          ),
          ToolTraceItem(
            id: 't2',
            command: 'edit_file migrations/005_sessions_idx.sql',
            summary: 'Added concurrent index build & rollback block',
            output: 'Wrote 28 lines cleanly.',
            duration: Duration(milliseconds: 620),
            succeeded: true,
            risk: RiskTier.critical,
          ),
        ],
        diffs: const [
          DiffCard(
            filePath: 'migrations/005_sessions_idx.sql',
            intent:
                'Replace blocking index rebuild with CONCURRENTLY to prevent table locks.',
            addedLines: 6,
            removedLines: 2,
            risk: RiskTier.critical,
            snippet:
                '- DROP INDEX idx_sessions_host;\n'
                '- CREATE INDEX idx_sessions_host ON sessions(host_id);\n'
                '+ BEGIN;\n'
                '+ CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_sessions_host_v2\n'
                '+   ON sessions (host_id, updated_at DESC);\n'
                '+ COMMIT;\n'
                '+ -- Safe rollback: DROP INDEX CONCURRENTLY idx_sessions_host_v2;',
          ),
        ],
        messages: [
          ChatMessage(
            id: 'm1',
            role: 'user',
            text: 'Add a safe concurrent index migration for sessions(host_id).',
            timestamp: now.subtract(const Duration(minutes: 6)),
          ),
          ChatMessage(
            id: 'm2',
            role: 'assistant',
            text:
                'I drafted migrations/005_sessions_idx.sql using CREATE INDEX CONCURRENTLY with a rollback comment. Please review and approve before execution.',
            timestamp: now.subtract(const Duration(minutes: 2)),
            toolLabel: 'edit_file · migrations/005_sessions_idx.sql',
          ),
        ],
      ),
      RemoteSession(
        id: 'sim-flutter-ui',
        title: 'Refactor adaptive split-pane layout',
        project: 'antigravity-remote',
        branch: 'main',
        summary:
            'Migrating tablet and desktop routes to a master-detail NavigationRail shell with shared selection state.',
        latestCommand: 'running: flutter test test/widget_test.dart',
        state: SessionRunState.running,
        risk: RiskTier.autonomous,
        surface: HostSurface.ideExtension,
        updatedAt: now.subtract(const Duration(seconds: 28)),
        elapsed: const Duration(minutes: 6, seconds: 42),
        tokensUsed: 68400,
        tokenBudget: 128000,
        pinned: true,
        tags: const ['flutter', 'ui'],
        roadmap: const [
          RoadmapStep(
            id: 'r1',
            label: 'Audit narrow vs wide breakpoints',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r2',
            label: 'Extract shared SessionRow widget',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r3',
            label: 'Verify responsive widget tests',
            state: RoadmapStepState.active,
            detail: 'Running golden-free layout assertions (12/14 passed)',
          ),
        ],
        traces: const [
          ToolTraceItem(
            id: 't1',
            command: 'edit_file lib/ui/screens/app_shell.dart',
            summary: 'Switched breakpoint to 880px NavigationRail',
            output: 'Applied 1 hunk (+14/-9 lines).',
            duration: Duration(milliseconds: 280),
            succeeded: true,
          ),
          ToolTraceItem(
            id: 't2',
            command: 'flutter analyze',
            summary: 'Zero warnings or lint violations',
            output: 'No issues found! (ran in 1.9s)',
            duration: Duration(milliseconds: 1900),
            succeeded: true,
          ),
        ],
        diffs: const [
          DiffCard(
            filePath: 'lib/ui/screens/app_shell.dart',
            intent:
                'Promote wide viewports to persistent rail so desktop users see list and trace side-by-side.',
            addedLines: 4,
            removedLines: 1,
            risk: RiskTier.autonomous,
            snippet:
                '- final isWide = MediaQuery.sizeOf(context).width >= 1024;\n'
                '+ final width = MediaQuery.sizeOf(context).width;\n'
                '+ final isWide = width >= 880;\n'
                '+ final showSplitPane = width >= 1040;',
          ),
        ],
      ),
      RemoteSession(
        id: 'sim-ci-error',
        title: 'Fix Gradle JDK 17 toolchain mismatch',
        project: 'FuryCube_G11-Linux',
        branch: 'ci/android-release',
        summary:
            'Release workflow failed while assembling Android APK because setup-java defaulted to JDK 21.',
        latestCommand: 'exit 1: Unsupported class file major version 65',
        state: SessionRunState.failed,
        risk: RiskTier.review,
        surface: HostSurface.desktopApp,
        updatedAt: now.subtract(const Duration(minutes: 14)),
        elapsed: const Duration(minutes: 2, seconds: 05),
        tokensUsed: 19800,
        tokenBudget: 128000,
        tags: const ['ci', 'android'],
        roadmap: const [
          RoadmapStep(
            id: 'r1',
            label: 'Fetch failing job log',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r2',
            label: 'Pin java-version: 17 in workflow',
            state: RoadmapStepState.blocked,
            detail: 'Awaiting retry after Gradle cache invalidation.',
          ),
        ],
        traces: const [
          ToolTraceItem(
            id: 't1',
            command: './gradlew assembleDebug',
            summary: 'Failed on Kotlin compiler daemon',
            output:
                'ERROR: Unsupported class file major version 65 (JDK 21 detected)',
            duration: Duration(seconds: 8),
            succeeded: false,
            risk: RiskTier.review,
          ),
        ],
        diffs: const [
          DiffCard(
            filePath: '.github/workflows/ci.yml',
            intent: 'Pin JDK 17 for stable AGP compatibility.',
            addedLines: 1,
            removedLines: 1,
            snippet: '- java-version: "21"\n+ java-version: "17"',
          ),
        ],
      ),
      RemoteSession(
        id: 'sim-bridge-done',
        title: 'Add constant-time Bearer token check',
        project: 'antigravity-remote',
        branch: 'main',
        summary:
            'Hardened companion bridge auth handler with secrets.compare_digest and added 401 unit test.',
        latestCommand: 'python3 -m unittest bridge/test_bridge.py (OK)',
        state: SessionRunState.completed,
        risk: RiskTier.autonomous,
        surface: HostSurface.desktopApp,
        updatedAt: now.subtract(const Duration(hours: 1, minutes: 12)),
        elapsed: const Duration(minutes: 3, seconds: 11),
        tokensUsed: 14200,
        tokenBudget: 128000,
        tags: const ['security', 'bridge'],
        roadmap: const [
          RoadmapStep(
            id: 'r1',
            label: 'Audit auth header parsing',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r2',
            label: 'Switch to secrets.compare_digest',
            state: RoadmapStepState.done,
          ),
          RoadmapStep(
            id: 'r3',
            label: 'Verify 401 test coverage',
            state: RoadmapStepState.done,
          ),
        ],
        traces: const [
          ToolTraceItem(
            id: 't1',
            command: 'python3 -m unittest discover -s bridge -v',
            summary: 'All 4 HTTP auth & CRUD tests passed',
            output: 'Ran 4 tests in 0.51s — OK',
            duration: Duration(milliseconds: 510),
            succeeded: true,
          ),
        ],
      ),
    ];
  }

  static List<LivePreview> initialPreviews() => const [
    LivePreview(
      id: 'sim-prev-vite',
      name: 'Portfolio Web',
      kind: PreviewKind.web,
      framework: 'Vite + React',
      port: 5173,
      url: 'https://flutter.dev',
      emulatorUrl: 'http://10.0.2.2:5173',
      localUrl: 'http://127.0.0.1:5173',
      isLive: true,
      latencyMs: 4,
      starred: true,
    ),
    LivePreview(
      id: 'sim-prev-flutter-web',
      name: 'Antigravity Web UI',
      kind: PreviewKind.web,
      framework: 'Flutter Web',
      port: 8080,
      url: 'https://antigravity.google',
      emulatorUrl: 'http://10.0.2.2:8080',
      localUrl: 'http://127.0.0.1:8080',
      isLive: true,
      latencyMs: 3,
      starred: true,
    ),
    LivePreview(
      id: 'sim-prev-api',
      name: 'Companion Bridge API',
      kind: PreviewKind.api,
      framework: 'Python REST + SSE',
      port: 8787,
      url: 'http://10.0.2.2:8787/api/health',
      emulatorUrl: 'http://10.0.2.2:8787/api/health',
      localUrl: 'http://127.0.0.1:8787/api/health',
      isLive: true,
      latencyMs: 5,
    ),
    LivePreview(
      id: 'sim-prev-android',
      name: 'Android 13 Build',
      kind: PreviewKind.android,
      framework: 'Flutter APK (API 33)',
      port: 5554,
      url: 'https://github.com/DimNih/Antigravity_Remote',
      emulatorUrl: 'https://github.com/DimNih/Antigravity_Remote',
      localUrl: 'https://github.com/DimNih/Antigravity_Remote',
      isLive: true,
      latencyMs: 2,
    ),
  ];

  static List<DesktopProject> initialProjects() => const [
    DesktopProject(
      name: 'Antigravity_Remote',
      path: '/home/dimas/Documents/PROJEK SAYA/Antigravity_Remote',
      stack: 'Flutter',
    ),
    DesktopProject(
      name: 'FuryCube_G11-Linux',
      path: '/home/dimas/Documents/PROJEK SAYA/FuryCube_G11-Linux',
      stack: 'Python / Android',
    ),
    DesktopProject(
      name: 'Portfolio-Web',
      path: '/home/dimas/Documents/PROJEK SAYA/Portfolio-Web',
      stack: 'Vite / React',
    ),
  ];

  static EmulatorStatus initialEmulatorStatus() => const EmulatorStatus(
    availableAvds: ['GoogleAI_API33', 'Medium_Phone_API_37.0'],
    runningDevices: ['emulator-5554'],
    booted: true,
  );
}
