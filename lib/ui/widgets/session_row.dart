import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import 'status_widgets.dart';

class SessionRow extends StatelessWidget {
  const SessionRow({
    super.key,
    required this.session,
    required this.onTap,
    this.selected = false,
    this.onPinTap,
  });

  final RemoteSession session;
  final VoidCallback onTap;
  final bool selected;
  final VoidCallback? onPinTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final borderColor = selected
        ? p.accent
        : session.state.needsAttention
            ? runStateColor(session.state, p).withValues(alpha: 0.45)
            : p.border;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? p.accent.withValues(alpha: 0.08) : p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: selected ? 1.4 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                StatusDot(state: session.state, size: 8),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.relativeTime(session.updatedAt),
                  style: AppTheme.monoStyle.copyWith(
                    color: p.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: p.codeBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: p.border),
              ),
              child: Text(
                session.latestCommand,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.monoStyle.copyWith(
                  fontSize: 11,
                  color: session.state == SessionRunState.failed
                      ? p.danger
                      : p.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(session.surface.icon, size: 13, color: p.textMuted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '${session.project} · ${session.branch}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoStyle.copyWith(
                      fontSize: 11,
                      color: p.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (session.risk != RiskTier.autonomous) ...[
                  RiskBadge(risk: session.risk),
                  const SizedBox(width: 6),
                ],
                if (onPinTap != null)
                  GestureDetector(
                    onTap: onPinTap,
                    child: Icon(
                      session.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 14,
                      color: session.pinned ? p.accent : p.textMuted,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

