import 'package:antigravity_remote/main.dart';
import 'package:antigravity_remote/providers/remote_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('App starts on Pairing screen until user pairs or enters demo', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Pair your Desktop or IDE first'), findsOneWidget);
    expect(find.text('Pair & Connect'), findsOneWidget);
    expect(find.text('Continue with Simulator Demo Mode'), findsOneWidget);

    final demoBtn = find.text('Continue with Simulator Demo Mode');
    await tester.ensureVisible(demoBtn);
    await tester.tap(demoBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Live Previews'), findsOneWidget);
  });

  testWidgets('Home dashboard displays bento stats, logo, and live previews', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController(startInDemo: true);
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Antigravity Remote'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('Live Previews'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);

    // Toggle theme Dark -> Light
    await tester.tap(find.byTooltip('Toggle Theme'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.themeMode, ThemeMode.light);
  });

  testWidgets('Previews tab lists live servers and toggles emulator URL mode', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController(startInDemo: true);
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Previews').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Live Device Previews'), findsOneWidget);
    expect(find.text('Portfolio Web'), findsOneWidget);
    expect(find.text('Open Live'), findsWidgets);

    expect(controller.useEmulatorUrls, isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(controller.useEmulatorUrls, isTrue);
  });

  testWidgets('Sessions detail supports approve, trace expand, and live prompt chat', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController(startInDemo: true);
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

    // Verify roadmap & diffs & conversation are rendered
    expect(find.text('PLAN-AHEAD ROADMAP'), findsOneWidget);
    expect(find.text('SEMANTIC DIFFS'), findsOneWidget);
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

    // Wait for simulated Antigravity response + tool trace
    await tester.pump(const Duration(milliseconds: 800));
    final updated = controller.sessions.first;
    expect(
      updated.messages.any(
        (m) => m.role == 'assistant' && m.text.contains('Done processing'),
      ),
      isTrue,
    );
  });

  testWidgets('Devices tab lists hosts and New Task flow creates session', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController(startInDemo: true);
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
