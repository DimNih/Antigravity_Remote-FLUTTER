import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/session_row.dart';
import '../widgets/status_widgets.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({
    super.key,
    required this.controller,
    required this.onOpenSession,
    required this.onOpenDevices,
    required this.onNewTask,
  });

  final RemoteController controller;
  final ValueChanged<RemoteSession> onOpenSession;
  final VoidCallback onOpenDevices;
  final VoidCallback onNewTask;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final attention = controller.attentionSessions;
    final active = controller.activeSessions;
    final recent = controller.completedSessions;

    return RefreshIndicator(
      onRefresh: controller.refreshSessions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              HostLatencyPill(host: controller.activeHost, onTap: onOpenDevices),
              const Spacer(),
              Text(
                'synced ${Formatters.relativeTime(controller.lastSyncedAt)}',
                style: AppTheme.monoStyle.copyWith(
                  color: p.textMuted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: controller.isSyncing
                    ? null
                    : controller.refreshSessions,
                tooltip: 'Refresh',
                visualDensity: VisualDensity.compact,
                icon: controller.isSyncing
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.accent,
                        ),
                      )
                    : Icon(Icons.refresh_rounded, size: 18, color: p.textSecondary),
              ),
            ],
          ),
          if (controller.lastError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.danger.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.danger.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 16, color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.lastError!,
                      style: TextStyle(color: p.textPrimary, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    onPressed: controller.clearError,
                    icon: const Icon(Icons.close, size: 16),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 560 ? 4 : 2;
              final spacing = 8.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (cols - 1)) / cols;
              final tiles = [
                MetricTile(
                  label: 'Needs Review',
                  value: '${controller.pendingCount}',
                  accent: controller.pendingCount > 0 ? p.warning : p.textPrimary,
                ),
                MetricTile(
                  label: 'Running',
                  value: '${controller.runningCount}',
                  accent: controller.runningCount > 0 ? p.running : p.textPrimary,
                ),
                MetricTile(
                  label: 'Sessions',
                  value: '${controller.sessions.length}',
                ),
                MetricTile(
                  label: 'Online Hosts',
                  value:
                      '${controller.hosts.where((h) => h.online).length}/${controller.hosts.length}',
                  accent: p.success,
                ),
              ];
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final tile in tiles) SizedBox(width: itemWidth, child: tile),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          if (attention.isNotEmpty) ...[
            _SectionHeader(
              title: 'Needs Attention',
              count: attention.length,
              dotColor: p.warning,
            ),
            const SizedBox(height: 8),
            for (final s in attention) ...[
              SessionRow(
                session: s,
                selected: controller.selectedSession?.id == s.id,
                onTap: () => onOpenSession(s),
                onPinTap: () => controller.togglePin(s.id),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 12),
          ],
          _SectionHeader(
            title: 'Active Runs',
            count: active.length,
            dotColor: p.running,
          ),
          const SizedBox(height: 8),
          if (active.isEmpty)
            _EmptyCard(
              message: 'No agents actively executing on this host.',
              actionLabel: 'New task',
              onAction: onNewTask,
            )
          else
            for (final s in active) ...[
              SessionRow(
                session: s,
                selected: controller.selectedSession?.id == s.id,
                onTap: () => onOpenSession(s),
                onPinTap: () => controller.togglePin(s.id),
              ),
              const SizedBox(height: 8),
            ],
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionHeader(
              title: 'Recent',
              count: recent.length,
              dotColor: p.success,
            ),
            const SizedBox(height: 8),
            for (final s in recent) ...[
              SessionRow(
                session: s,
                selected: controller.selectedSession?.id == s.id,
                onTap: () => onOpenSession(s),
                onPinTap: () => controller.togglePin(s.id),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.dotColor,
  });

  final String title;
  final int count;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: p.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count',
          style: AppTheme.monoStyle.copyWith(color: p.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
          ),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

