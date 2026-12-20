import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/new_task_sheet.dart';
import 'devices_screen.dart';
import 'inbox_screen.dart';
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

  static const _titles = ['Inbox', 'Sessions', 'Devices', 'Settings'];

  void _openSession(RemoteSession session) {
    widget.controller.selectSession(session.id);
    final isSplitSessions =
        _tab == 1 && MediaQuery.sizeOf(context).width >= 1040;
    if (isSplitSessions) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessionDetailScreen(
          controller: widget.controller,
          sessionId: session.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.palette;
        final isWide = MediaQuery.sizeOf(context).width >= 880;
        final pending = widget.controller.pendingCount;

        final body = switch (_tab) {
          0 => InboxScreen(
              controller: widget.controller,
              onOpenSession: _openSession,
              onOpenDevices: () => setState(() => _tab = 2),
              onNewTask: () => showNewTaskSheet(context, widget.controller),
            ),
          1 => SessionsScreen(
              controller: widget.controller,
              onOpenSession: _openSession,
            ),
          2 => DevicesScreen(controller: widget.controller),
          _ => SettingsScreen(controller: widget.controller),
        };

        final destinations = [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              backgroundColor: p.warning,
              child: const Icon(Icons.inbox_outlined),
            ),
            selectedIcon: const Icon(Icons.inbox_rounded),
            label: 'Inbox',
          ),
          const NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers_rounded),
            label: 'Sessions',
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
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(2),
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
              if (_tab <= 1)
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
                            child: const Icon(Icons.inbox_outlined),
                          ),
                          selectedIcon: const Icon(Icons.inbox_rounded),
                          label: const Text('Inbox'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.layers_outlined),
                          selectedIcon: Icon(Icons.layers_rounded),
                          label: Text('Sessions'),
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
                    Expanded(child: body),
                  ],
                )
              : body,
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

