import 'package:antigravity_remote/main.dart';
import 'package:antigravity_remote/providers/remote_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/test_data.dart';

RemoteController _seededTestController() => RemoteController(
  isPaired: true,
  initialHosts: SimulatorData.initialHosts(),
  initialSessions: SimulatorData.initialSessions(),
  initialPreviews: SimulatorData.initialPreviews(),
  initialProjects: SimulatorData.initialProjects(),
  initialEmulatorStatus: SimulatorData.initialEmulatorStatus(),
);

void main() {
  testWidgets('App starts on Pairing screen with no Demo mode button', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Antigravity'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Demo'), findsNothing);
  });

  testWidgets('Home dashboard displays bento stats, logo, and live previews', (
    WidgetTester tester,
  ) async {
    final controller = _seededTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Antigravity Remote'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('Live Previews'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);

    // Toggle theme Light -> Dark
    await tester.tap(find.byTooltip('Toggle Theme'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.themeMode, ThemeMode.dark);
  });

  testWidgets('Previews tab lists live servers and toggles emulator URL mode', (
    WidgetTester tester,
  ) async {
    final controller = _seededTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Previews').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Live Previews'), findsOneWidget);
    expect(find.text('Portfolio Web'), findsOneWidget);
    expect(find.text('Open'), findsWidgets);

    expect(controller.useEmulatorUrls, isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(controller.useEmulatorUrls, isTrue);
  });

  testWidgets('Sessions detail supports approve, trace expand, and live prompt chat', (
    WidgetTester tester,
  ) async {
    final controller = _seededTestController();
    controller.setConfirmCriticalActions(false);
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Sessions').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final card = find.text('Approve database migration guard');
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Bottom-anchored chat opens straight at the latest message with Approve visible
    expect(find.text('Approve'), findsOneWidget);
    expect(find.textContaining(RegExp(r'LIVE|REALTIME')), findsWidgets);
    // Scroll upward (positive drag in reverse: true) to inspect roadmap & diffs
    await tester.scrollUntilVisible(
      find.text('PLAN-AHEAD ROADMAP'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PLAN-AHEAD ROADMAP'), findsOneWidget);
    // Scroll back down to bottom to tap Approve
    await tester.scrollUntilVisible(
      find.text('Approve'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Approve'), findsOneWidget);

    // Approve pending checkpoint
    await tester.tap(find.text('Approve'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.pendingCount, 1);

    // Type an inline prompt directly for Antigravity AI and send
    final input = find.byType(TextField).last;
    await tester.enterText(input, 'Run unit tests and check coverage');
    await tester.tap(find.byTooltip('Send prompt'));
    await tester.pump();

    // User prompt is appended immediately
    final session = controller.sessions.first;
    expect(
      session.messages.any((m) => m.text == 'Run unit tests and check coverage'),
      isTrue,
    );

    // Wait past the 2-second realtime timer tick to ensure history is NOT wiped
    await tester.pump(const Duration(milliseconds: 2100));
    final stillThere = controller.sessions.first;
    expect(
      stillThere.messages.any((m) => m.text == 'Run unit tests and check coverage'),
      isTrue,
    );
    expect(
      stillThere.messages.any(
        (m) => m.role == 'assistant' && m.text.contains('Done processing'),
      ),
      isTrue,
    );
  });

  testWidgets('Devices tab lists hosts and New Task flow creates session', (
    WidgetTester tester,
  ) async {
    final controller = _seededTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    // Launch a new task from the Home bento "+ Run" block
    await tester.tap(find.text('Run'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('New Remote Task'), findsOneWidget);
    final sheetFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(sheetFields.first, 'Audit auth middleware');
    await tester.enterText(
      sheetFields.last,
      'Check bearer token comparison and write tests',
    );
    await tester.tap(find.text('Launch on Host'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      controller.sessions.any((s) => s.title == 'Audit auth middleware'),
      isTrue,
    );

    // Switch to Devices tab
    await tester.tap(find.text('Devices').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Connected Hosts'), findsOneWidget);
    expect(find.text('Built-in Simulator'), findsOneWidget);
  });
}
