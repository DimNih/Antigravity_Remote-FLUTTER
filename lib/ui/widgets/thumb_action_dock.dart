import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';

/// Sticky thumb-zone action bar for rapid mobile approvals and prompt redirects.
class ThumbActionDock extends StatelessWidget {
  const ThumbActionDock({
    super.key,
    required this.session,
    required this.onApprove,
    required this.onReject,
    required this.onPrompt,
  });

  final RemoteSession session;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onPrompt;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final needsReview = session.state == SessionRunState.waitingApproval;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onReject,
                icon: Icon(Icons.close_rounded, size: 16, color: p.danger),
                label: Text(
                  needsReview ? 'Reject' : 'Pause',
                  style: TextStyle(color: p.danger, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: p.danger.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onPrompt,
                icon: Icon(Icons.reply_rounded, size: 16, color: p.textPrimary),
                label: Text(
                  'Prompt',
                  style: TextStyle(color: p.textPrimary, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: p.borderStrong),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: onApprove,
                icon: const Icon(Icons.check_rounded, size: 16),
                label: Text(
                  needsReview ? 'Approve' : 'Resume',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: needsReview ? p.success : p.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

