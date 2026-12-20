import 'package:antigravity_remote/main.dart';
import 'package:antigravity_remote/providers/remote_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders inbox with simulator attention and active sessions', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Inbox'), findsWidgets);
    expect(find.text('Needs Attention'), findsOneWidget);
    expect(find.text('Active Runs'), findsOneWidget);
    expect(find.text('Approve database migration guard'), findsOneWidget);
  });

  testWidgets('opens session detail and approves pending checkpoint', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    controller.setConfirmCriticalActions(false);
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Approve database migration guard'));
    await tester.pumpAndSettle();

    expect(find.text('PLAN-AHEAD ROADMAP'), findsOneWidget);
    expect(find.text('SEMANTIC DIFFS'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(controller.pendingCount, 1); // Only failed CI session remains
  });

  testWidgets('switches to Devices tab and shows bridge command', (
    WidgetTester tester,
  ) async {
    final controller = RemoteController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(AntigravityRemoteApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Devices'));
    await tester.pumpAndSettle();

    expect(find.text('Connected Hosts'), findsOneWidget);
    expect(find.text('Built-in Simulator'), findsOneWidget);
    expect(find.text('Pair Host'), findsOneWidget);
  });
}
