import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/session_row.dart';
import 'session_detail_screen.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({
    super.key,
    required this.controller,
    required this.onOpenSession,
  });

  final RemoteController controller;
  final ValueChanged<RemoteSession> onOpenSession;

  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  final _search = TextEditingController();
  String _filter = 'All';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<RemoteSession> _filtered() {
    final q = _search.text.trim().toLowerCase();
    return widget.controller.sessions.where((s) {
      final matchesFilter = switch (_filter) {
        'Running' => s.state == SessionRunState.running,
        'Review' => s.state.needsAttention,
        'Pinned' => s.pinned,
        'Done' => s.state == SessionRunState.completed,
        _ => true,
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return s.title.toLowerCase().contains(q) ||
          s.project.toLowerCase().contains(q) ||
          s.branch.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = _filtered();
    final isSplit = MediaQuery.sizeOf(context).width >= 1040;

    final listPane = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search sessions, repos, branches…',
              prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.textMuted),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close, size: 16),
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            children: [
              for (final chip in const ['All', 'Running', 'Review', 'Pinned', 'Done'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(chip, style: const TextStyle(fontSize: 12)),
                    selected: _filter == chip,
                    onSelected: (_) => setState(() => _filter = chip),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'No sessions match your filter.',
                    style: TextStyle(color: p.textMuted, fontSize: 13),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final s = items[index];
                    return SessionRow(
                      session: s,
                      selected: widget.controller.selectedSession?.id == s.id,
                      onPinTap: () => widget.controller.togglePin(s.id),
                      onTap: () {
                        widget.controller.selectSession(s.id);
                        if (!isSplit) {
                          widget.onOpenSession(s);
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );

    if (!isSplit) return listPane;

    final selected = widget.controller.selectedSession;
    return Row(
      children: [
        SizedBox(width: 400, child: listPane),
        VerticalDivider(width: 1, color: p.border),
        Expanded(
          child: selected == null
              ? Center(
                  child: Text(
                    'Select a session',
                    style: TextStyle(color: p.textMuted),
                  ),
                )
              : SessionDetailScreen(
                  controller: widget.controller,
                  sessionId: selected.id,
                  embedded: true,
                ),
        ),
      ],
    );
  }
}

