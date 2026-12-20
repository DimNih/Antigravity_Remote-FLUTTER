import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/new_task_sheet.dart';
import 'devices_screen.dart';
import 'inbox_screen.dart';
import 'pairing_screen.dart';
import 'previews_screen.dart';
import 'session_detail_screen.dart';
import 'sessions_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final RemoteController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  static const _titles = ['Home', 'Sessions', 'Previews', 'Devices', 'Settings'];

  void _openSession(RemoteSession session) {
    widget.controller.selectSession(session.id);
    final isSplitSessions =
        _tab == 1 && MediaQuery.sizeOf(context).width >= 1040;
    if (isSplitSessions) return;
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => SessionDetailScreen(
          controller: widget.controller,
          sessionId: session.id,
        ),
        transitionsBuilder: (_, anim, _, child) {
          final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curve,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).animate(curve),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (!widget.controller.isPaired) {
          return PairingScreen(controller: widget.controller);
        }
        final p = context.palette;
        final isWide = MediaQuery.sizeOf(context).width >= 880;
        final pending = widget.controller.pendingCount;

        final page = switch (_tab) {
          0 => InboxScreen(
              key: const ValueKey('tab-home'),
              controller: widget.controller,
              onOpenSession: _openSession,
              onOpenSessionsTab: () => setState(() => _tab = 1),
              onOpenPreviews: () => setState(() => _tab = 2),
              onOpenDevices: () => setState(() => _tab = 3),
              onNewTask: () => showNewTaskSheet(context, widget.controller),
            ),
          1 => SessionsScreen(
              key: const ValueKey('tab-sessions'),
              controller: widget.controller,
              onOpenSession: _openSession,
            ),
          2 => PreviewsScreen(
              key: const ValueKey('tab-previews'),
              controller: widget.controller,
            ),
          3 => DevicesScreen(
              key: const ValueKey('tab-devices'),
              controller: widget.controller,
            ),
          _ => SettingsScreen(
              key: const ValueKey('tab-settings'),
              controller: widget.controller,
            ),
        };

        final animatedBody = SafeArea(
          bottom: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: child,
            ),
            child: page,
          ),
        );

        final destinations = [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              backgroundColor: p.warning,
              child: const Icon(Icons.home_outlined),
            ),
            selectedIcon: const Icon(Icons.home_rounded),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers_rounded),
            label: 'Sessions',
          ),
          const NavigationDestination(
            icon: Icon(Icons.language_outlined),
            selectedIcon: Icon(Icons.language_rounded),
            label: 'Previews',
          ),
          const NavigationDestination(
            icon: Icon(Icons.devices_outlined),
            selectedIcon: Icon(Icons.devices_rounded),
            label: 'Devices',
          ),
          const NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Settings',
          ),
        ];

        return Scaffold(
          appBar: _tab == 0
              ? null
              : AppBar(
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    'assets/logo.png',
                    width: 24,
                    height: 24,
                  ),
                ),
                const SizedBox(width: 10),
                Text(_titles[_tab]),
              ],
            ),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(1),
                    child: Divider(height: 1, color: p.border),
                  ),
                  actions: [
                    if (_tab == 1)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: TextButton.icon(
                          onPressed: () =>
                              showNewTaskSheet(context, widget.controller),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('New Task'),
                        ),
                      ),
                  ],
                ),
          body: isWide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _tab,
                      onDestinationSelected: (i) => setState(() => _tab = i),
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        NavigationRailDestination(
                          icon: Badge(
                            isLabelVisible: pending > 0,
                            label: Text('$pending'),
                            backgroundColor: p.warning,
                            child: const Icon(Icons.home_outlined),
                          ),
                          selectedIcon: const Icon(Icons.home_rounded),
                          label: const Text('Home'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.layers_outlined),
                          selectedIcon: Icon(Icons.layers_rounded),
                          label: Text('Sessions'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.language_outlined),
                          selectedIcon: Icon(Icons.language_rounded),
                          label: Text('Previews'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.devices_outlined),
                          selectedIcon: Icon(Icons.devices_rounded),
                          label: Text('Devices'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.tune_outlined),
                          selectedIcon: Icon(Icons.tune_rounded),
                          label: Text('Settings'),
                        ),
                      ],
                    ),
                    VerticalDivider(width: 1, color: p.border),
                    Expanded(child: animatedBody),
                  ],
                )
              : animatedBody,
          bottomNavigationBar: isWide
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: p.border)),
                  ),
                  child: NavigationBar(
                    selectedIndex: _tab,
                    onDestinationSelected: (i) => setState(() => _tab = i),
                    destinations: destinations,
                  ),
                ),
        );
      },
    );
  }
}
