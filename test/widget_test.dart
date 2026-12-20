import 'package:antigravity_remote/main.dart';
import 'package:antigravity_remote/providers/remote_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders redesigned Home dashboard with bento stats and previews', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Antigravity Remote'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('Live Previews'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);
  });

  testWidgets('opens Previews tab and displays live web/api preview cards', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Previews').last);
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Live Device Previews'), findsOneWidget);
    expect(find.text('Portfolio Web'), findsOneWidget);
    expect(find.text('Open Live'), findsWidgets);
  });

  testWidgets('opens session detail from Sessions tab and approves checkpoint', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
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

    expect(find.text('PLAN-AHEAD ROADMAP'), findsOneWidget);
    expect(find.text('SEMANTIC DIFFS'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.pendingCount, 1);
  });

  testWidgets('switches to Devices tab and shows bridge command', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Devices').last);
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Connected Hosts'), findsOneWidget);
    expect(find.text('Built-in Simulator'), findsOneWidget);
    expect(find.text('Pair Host'), findsOneWidget);
  });
}
