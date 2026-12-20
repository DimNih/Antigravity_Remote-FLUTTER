import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/responsive_frame.dart';
import '../widgets/status_widgets.dart';
import '../widgets/thumb_action_dock.dart';

class SessionDetailScreen extends StatefulWidget {
  const SessionDetailScreen({
    super.key,
    required this.controller,
    required this.sessionId,
    this.embedded = false,
  });

  final RemoteController controller;
  final String sessionId;
  final bool embedded;

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  final _promptCtrl = TextEditingController();
  final _promptFocus = FocusNode();

  @override
  void dispose() {
    _promptCtrl.dispose();
    _promptFocus.dispose();
    super.dispose();
  }

  RemoteSession? _findSession() {
    for (final s in widget.controller.sessions) {
      if (s.id == widget.sessionId) return s;
    }
    return null;
  }

  void _sendInlinePrompt(RemoteSession session) {
    final text = _promptCtrl.text.trim();
    if (text.isEmpty) return;
    widget.controller.sendFollowUp(session.id, text);
    _promptCtrl.clear();
  }

  Future<void> _confirmAndApprove(
    BuildContext context,
    RemoteSession session,
  ) async {
    if (session.risk == RiskTier.critical &&
        widget.controller.confirmCriticalActions) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirm Critical Checkpoint'),
          content: Text(
            'Approve "${session.title}"?\n\nThis checkpoint is marked CRITICAL and may modify schemas or run sensitive commands.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: context.palette.success,
                foregroundColor: Colors.white,
              ),
              child: const Text('Approve'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    widget.controller.approveSession(session.id);
  }

  void _focusPrompt() {
    _promptFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final session = _findSession();
        final p = context.palette;
        if (session == null) {
          return Center(
            child: Text(
              'Select a session to inspect',
              style: TextStyle(color: p.textMuted),
            ),
          );
        }

        final content = ResponsiveFrame(
          maxWidth: 920,
          child: Column(
            children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          session.title,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(state: session.state),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${session.project} · ${session.branch}',
                        style: AppTheme.monoStyle.copyWith(
                          color: p.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      RiskBadge(risk: session.risk),
                      Text(
                        Formatters.elapsed(session.elapsed),
                        style: AppTheme.monoStyle.copyWith(
                          color: p.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    session.summary,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  if (session.tokensUsed > 0) ...[
                    const SizedBox(height: 14),
                    _ContextMeter(session: session),
                  ],
                  if (session.roadmap.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _BlockTitle(title: 'Plan-Ahead Roadmap'),
                    const SizedBox(height: 8),
                    _RoadmapCard(steps: session.roadmap),
                  ],
                  if (session.diffs.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _BlockTitle(title: 'Semantic Diffs'),
                    const SizedBox(height: 8),
                    for (final diff in session.diffs) ...[
                      _DiffCardView(diff: diff),
                      const SizedBox(height: 10),
                    ],
                  ],
                  if (session.traces.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _BlockTitle(title: 'Tool Trace'),
                    const SizedBox(height: 8),
                    for (final trace in session.traces) ...[
                      _TraceAccordion(item: trace),
                      const SizedBox(height: 8),
                    ],
                  ],
                  if (session.messages.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _BlockTitle(title: 'Conversation'),
                    const SizedBox(height: 8),
                    for (final msg in session.messages) ...[
                      _ChatBubble(message: msg),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promptCtrl,
                      focusNode: _promptFocus,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendInlinePrompt(session),
                      decoration: const InputDecoration(
                        hintText: 'Ask Antigravity to edit, test, or fix…',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _sendInlinePrompt(session),
                    tooltip: 'Send prompt',
                    style: IconButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                  ),
                ],
              ),
            ),
            ThumbActionDock(
              session: session,
              onApprove: () => _confirmAndApprove(context, session),
              onReject: () => widget.controller.rejectSession(session.id),
              onPrompt: _focusPrompt,
            ),
          ],
          ),
        );

        if (widget.embedded) return content;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              session.surface.label,
              style: AppTheme.monoStyle.copyWith(
                color: p.textMuted,
                fontSize: 12,
              ),
            ),
            actions: [
              IconButton(
                onPressed: () => widget.controller.togglePin(session.id),
                icon: Icon(
                  session.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 18,
                  color: session.pinned ? p.accent : p.textSecondary,
                ),
              ),
            ],
          ),
          body: content,
        );
      },
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (message.role == 'system') {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
          ),
          child: Text(
            message.text,
            style: TextStyle(color: p.textMuted, fontSize: 11),
          ),
        ),
      );
    }

    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? p.accent.withValues(alpha: 0.14) : p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isUser ? p.accent.withValues(alpha: 0.45) : p.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isUser) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset('assets/logo.png', width: 14, height: 14),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  isUser ? 'You' : 'Antigravity',
                  style: TextStyle(
                    color: isUser ? p.accent : p.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (message.toolLabel != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message.toolLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.monoStyle.copyWith(
                        color: p.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            SelectableText(
              message.text,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlockTitle extends StatelessWidget {
  const _BlockTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        color: context.palette.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
      ),
    );
  }
}

class _ContextMeter extends StatelessWidget {
  const _ContextMeter({required this.session});

  final RemoteSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = session.contextRatio;
    final barColor = ratio > 0.85
        ? p.danger
        : ratio > 0.65
            ? p.warning
            : p.accent;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Context Window',
                style: TextStyle(color: p.textSecondary, fontSize: 12),
              ),
              const Spacer(),
              Text(
                '${Formatters.compactTokens(session.tokensUsed)} / ${Formatters.compactTokens(session.tokenBudget)}',
                style: AppTheme.monoStyle.copyWith(
                  color: p.textPrimary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              backgroundColor: p.surfaceElevated,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoadmapCard extends StatelessWidget {
  const _RoadmapCard({required this.steps});

  final List<RoadmapStep> steps;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            _RoadmapRow(step: steps[i], isLast: i == steps.length - 1),
          ],
        ],
      ),
    );
  }
}

class _RoadmapRow extends StatelessWidget {
  const _RoadmapRow({required this.step, required this.isLast});

  final RoadmapStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icon, color) = switch (step.state) {
      RoadmapStepState.done => (Icons.check_circle_rounded, p.success),
      RoadmapStepState.active => (Icons.radio_button_checked_rounded, p.running),
      RoadmapStepState.blocked => (Icons.warning_amber_rounded, p.warning),
      RoadmapStepState.pending => (Icons.circle_outlined, p.textMuted),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(icon, size: 16, color: color),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: p.borderStrong,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.label,
                    style: TextStyle(
                      color: step.state == RoadmapStepState.pending
                          ? p.textMuted
                          : p.textPrimary,
                      fontSize: 13,
                      fontWeight: step.state == RoadmapStepState.active ||
                              step.state == RoadmapStepState.blocked
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                  if (step.detail != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      step.detail!,
                      style: TextStyle(color: p.textMuted, fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TraceAccordion extends StatefulWidget {
  const _TraceAccordion({required this.item});

  final ToolTraceItem item;

  @override
  State<_TraceAccordion> createState() => _TraceAccordionState();
}

class _TraceAccordionState extends State<_TraceAccordion> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final item = widget.item;
    final statusColor = item.succeeded ? p.success : p.danger;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: item.succeeded ? p.border : p.danger.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Icon(
                    item.succeeded
                        ? Icons.terminal_rounded
                        : Icons.error_outline_rounded,
                    size: 15,
                    color: statusColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.command,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.monoStyle.copyWith(
                            color: p.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${item.duration.inMilliseconds}ms',
                    style: AppTheme.monoStyle.copyWith(
                      color: p.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: p.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            Divider(height: 1, color: p.border),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              color: p.codeBg,
              child: SelectableText(
                item.output,
                style: AppTheme.monoStyle.copyWith(
                  color: item.succeeded ? p.textSecondary : p.danger,
                  fontSize: 11,
                ),
              ),
            ),
            if (item.children.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Column(
                  children: [
                    for (final child in item.children) ...[
                      _TraceAccordion(item: child),
                      const SizedBox(height: 6),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _DiffCardView extends StatelessWidget {
  const _DiffCardView({required this.diff});

  final DiffCard diff;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lines = diff.snippet.split('\n');
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        diff.filePath,
                        style: AppTheme.monoStyle.copyWith(
                          color: p.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '+${diff.addedLines}',
                      style: AppTheme.monoStyle.copyWith(
                        color: p.success,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '-${diff.removedLines}',
                      style: AppTheme.monoStyle.copyWith(
                        color: p.danger,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  diff.intent,
                  style: TextStyle(color: p.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          Container(
            width: double.infinity,
            color: p.codeBg,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in lines)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    color: line.startsWith('+')
                        ? p.success.withValues(alpha: 0.12)
                        : line.startsWith('-')
                            ? p.danger.withValues(alpha: 0.12)
                            : Colors.transparent,
                    child: Text(
                      line,
                      style: AppTheme.monoStyle.copyWith(
                        fontSize: 11,
                        color: line.startsWith('+')
                            ? p.success
                            : line.startsWith('-')
                                ? p.danger
                                : p.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
