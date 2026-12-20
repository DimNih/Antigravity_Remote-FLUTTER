import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/pulse_dot.dart';
import '../widgets/responsive_frame.dart';
import '../widgets/status_widgets.dart';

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
  // With reverse: true, offset 0.0 is ALWAYS the latest message at the bottom.
  final _scrollCtrl = ScrollController();
  bool _showScrollDown = false;
  bool _detailsExpanded = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScrollChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.controller.startWatchingSession(widget.sessionId);
      }
    });
  }

  @override
  void didUpdateWidget(covariant SessionDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionId != widget.sessionId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.controller.startWatchingSession(widget.sessionId);
          _jumpToLatest(animate: false);
        }
      });
    }
  }

  @override
  void dispose() {
    widget.controller.stopWatchingSession();
    _scrollCtrl.removeListener(_onScrollChanged);
    _scrollCtrl.dispose();
    _promptCtrl.dispose();
    _promptFocus.dispose();
    super.dispose();
  }

  void _onScrollChanged() {
    if (!_scrollCtrl.hasClients) return;
    final show = _scrollCtrl.offset > 160;
    if (show != _showScrollDown && mounted) {
      setState(() => _showScrollDown = show);
    }
  }

  void _jumpToLatest({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      if (animate) {
        _scrollCtrl.animateTo(
          0.0,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollCtrl.jumpTo(0.0);
      }
    });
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
    _jumpToLatest();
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
    _jumpToLatest();
  }

  void _focusPrompt() {
    _promptFocus.requestFocus();
  }

  void _showTracesSheet(BuildContext context, RemoteSession session) {
    final p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (_, controller) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: p.borderStrong,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  Icon(Icons.terminal_rounded, size: 18, color: p.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Tool Trace (${session.traces.length})',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: p.border),
            Expanded(
              child: ListView.separated(
                controller: controller,
                padding: const EdgeInsets.all(14),
                itemCount: session.traces.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, idx) =>
                    _TraceAccordion(item: session.traces[session.traces.length - 1 - idx]),
              ),
            ),
          ],
        ),
      ),
    );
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

        // Filter noisy internal XML system dumps on the client as well.
        final visibleMessages = session.messages.where((m) {
          if (m.role != 'system') return true;
          final t = m.text;
          return !t.contains('<SYSTEM_MESSAGE>') &&
              !t.contains('MESSAGE_PRIORITY_') &&
              !t.contains('Task id "');
        }).toList();

        // Build items in bottom-up order for reverse: true ListView.
        // Index 0 = bottom-most item right above composer.
        final chatWidgets = <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: _InlineChatActions(
              session: session,
              onApprove: () => _confirmAndApprove(context, session),
              onReject: () => widget.controller.rejectSession(session.id),
              onReply: _focusPrompt,
              onOpenTraces: session.traces.isNotEmpty
                  ? () => _showTracesSheet(context, session)
                  : null,
            ),
          ),
          if (session.state.isActive)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: _WorkingBubble(
                phase: session.progress?.phase ?? 'Thinking & working…',
              ),
            ),
        ];

        for (var i = visibleMessages.length - 1; i >= 0; i--) {
          chatWidgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: _ChatBubble(message: visibleMessages[i]),
            ),
          );
        }

        if (visibleMessages.isEmpty && widget.controller.isLoadingDetail) {
          chatWidgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Loading conversation history…',
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
          );
        } else if (visibleMessages.isEmpty) {
          chatWidgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    'No messages yet. Send a prompt below to start this live session.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted, fontSize: 12.5),
                  ),
                ),
              ),
            ),
          );
        }

        // Optional roadmap & diffs live cleanly above the conversation history.
        if (session.diffs.isNotEmpty) {
          chatWidgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _BlockTitle(title: 'Semantic Diffs'),
                  const SizedBox(height: 8),
                  for (final diff in session.diffs) ...[
                    _DiffCardView(diff: diff),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          );
        }
        if (session.roadmap.isNotEmpty) {
          chatWidgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _BlockTitle(title: 'Plan-Ahead Roadmap'),
                  const SizedBox(height: 8),
                  _RoadmapCard(steps: session.roadmap),
                ],
              ),
            ),
          );
        }

        final content = ResponsiveFrame(
          maxWidth: 920,
          child: Column(
            children: [
              // Compact live session header bar
              _CompactSessionHeader(
                session: session,
                liveConnected: widget.controller.liveStreamConnected,
                expanded: _detailsExpanded,
                onToggleExpand: () =>
                    setState(() => _detailsExpanded = !_detailsExpanded),
                onRefresh: () =>
                    widget.controller.refreshSessionDetail(session.id),
              ),
              // Full-height bottom-anchored live chat stream
              Expanded(
                child: Stack(
                  children: [
                    ListView.builder(
                      controller: _scrollCtrl,
                      reverse: true,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      itemCount: chatWidgets.length,
                      itemBuilder: (_, idx) => chatWidgets[idx],
                    ),
                    Positioned(
                      right: 14,
                      bottom: 10,
                      child: AnimatedScale(
                        scale: _showScrollDown ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        child: Material(
                          color: p.surface,
                          elevation: 4,
                          shape: CircleBorder(
                            side: BorderSide(color: p.borderStrong),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _jumpToLatest(),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: p.accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Clean pill composer anchored at thumb zone
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _promptCtrl,
                          focusNode: _promptFocus,
                          minLines: 1,
                          maxLines: 5,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendInlinePrompt(session),
                          decoration: InputDecoration(
                            hintText: 'Ask Antigravity…',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            filled: true,
                            fillColor: p.surfaceElevated,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: p.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: p.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: p.accent,
                                width: 1.4,
                              ),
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
                          minimumSize: const Size(44, 44),
                        ),
                        icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

        if (widget.embedded) return content;

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  session.progress?.model.isNotEmpty == true
                      ? '${session.progress!.model} · ${Formatters.elapsed(session.elapsed)}'
                      : '${session.surface.label} · ${Formatters.elapsed(session.elapsed)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.monoStyle.copyWith(
                    color: p.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () => widget.controller.togglePin(session.id),
                tooltip: session.pinned ? 'Unpin' : 'Pin',
                icon: Icon(
                  session.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 19,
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

class _CompactSessionHeader extends StatelessWidget {
  const _CompactSessionHeader({
    required this.session,
    required this.liveConnected,
    required this.expanded,
    required this.onToggleExpand,
    required this.onRefresh,
  });

  final RemoteSession session;
  final bool liveConnected;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final progress = session.progress;
    final isRunning = session.state.isActive || (progress?.isThinking ?? false);
    final badgeColor =
        isRunning ? p.accent : (liveConnected ? p.success : p.textMuted);
    final phaseText = progress?.phase ??
        (isRunning ? 'Thinking & drafting response…' : 'Live & synced');
    final ratio = session.contextRatio;
    final ctxColor = ratio > 0.85 ? p.danger : (ratio > 0.65 ? p.warning : p.accent);

    return Material(
      color: p.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PulseDot(
                  color: badgeColor,
                  size: 7.5,
                  active: isRunning || liveConnected,
                ),
                const SizedBox(width: 7),
                Text(
                  isRunning ? 'LIVE' : (liveConnected ? 'REALTIME' : 'SYNC'),
                  style: AppTheme.monoStyle.copyWith(
                    color: badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    phaseText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                StatusBadge(state: session.state),
                IconButton(
                  onPressed: onRefresh,
                  tooltip: 'Refresh',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 17,
                    color: p.textSecondary,
                  ),
                ),
                IconButton(
                  onPressed: onToggleExpand,
                  tooltip: expanded ? 'Hide details' : 'Show details',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
            if (isRunning) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  minHeight: 2.5,
                  backgroundColor: p.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                ),
              ),
            ],
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10, right: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            session.summary,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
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
                                  fontSize: 10.5,
                                ),
                              ),
                              RiskBadge(risk: session.risk),
                              if (progress != null && progress.model.isNotEmpty)
                                Text(
                                  progress.model,
                                  style: AppTheme.monoStyle.copyWith(
                                    color: p.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                            ],
                          ),
                          if (session.tokensUsed > 0) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  'Context',
                                  style: TextStyle(
                                    color: p.textMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 4,
                                      backgroundColor: p.surfaceElevated,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        ctxColor,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${(session.tokensUsed / 1000).round()}K / ${(session.tokenBudget / 1000).round()}K',
                                  style: AppTheme.monoStyle.copyWith(
                                    color: p.textMuted,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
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
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.border),
          ),
          child: Text(
            message.text,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textMuted, fontSize: 11.5, height: 1.35),
          ),
        ),
      );
    }

    final isUser = message.role == 'user';
    final screenW = MediaQuery.sizeOf(context).width;
    final maxBubbleW = isUser
        ? (screenW * 0.80).clamp(220.0, 480.0)
        : (screenW * 0.90).clamp(260.0, 680.0);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxBubbleW),
        padding: EdgeInsets.symmetric(
          horizontal: isUser ? 14 : 14,
          vertical: isUser ? 11 : 12,
        ),
        decoration: BoxDecoration(
          color: isUser ? p.accent.withValues(alpha: 0.12) : p.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: Border.all(
            color: isUser ? p.accent.withValues(alpha: 0.35) : p.border,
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
                    borderRadius: BorderRadius.circular(5),
                    child: Image.asset('assets/logo.png', width: 15, height: 15),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  isUser ? 'You' : 'Antigravity',
                  style: TextStyle(
                    color: isUser ? p.accent : p.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (message.toolLabel != null &&
                    message.toolLabel!.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        message.toolLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.monoStyle.copyWith(
                          color: p.textMuted,
                          fontSize: 9.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 7),
            if (isUser)
              SelectableText(
                message.text,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              )
            else
              _FormattedMessageText(text: message.text),
          ],
        ),
      ),
    );
  }
}

/// Lightweight dependency-free Markdown renderer for clean AI responses.
class _FormattedMessageText extends StatelessWidget {
  const _FormattedMessageText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final blocks = <Widget>[];
    final lines = text.replaceAll('\r\n', '\n').split('\n');
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];
      // Fenced code block ```...```
      if (line.trimLeft().startsWith('```')) {
        final lang = line.trimLeft().substring(3).trim();
        final codeLines = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          codeLines.add(lines[i]);
          i++;
        }
        i++; // skip closing ```
        blocks.add(_CodeBlockView(lang: lang, code: codeLines.join('\n')));
        continue;
      }

      if (line.trim().isEmpty) {
        blocks.add(const SizedBox(height: 6));
        i++;
        continue;
      }

      // Headings (#, ##, ###)
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('### ')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              trimmed.substring(4),
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
        i++;
        continue;
      }
      if (trimmed.startsWith('## ') || trimmed.startsWith('# ')) {
        final content =
            trimmed.startsWith('## ') ? trimmed.substring(3) : trimmed.substring(2);
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 3),
            child: Text(
              content,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );
        i++;
        continue;
      }

      // Bullet list items (- , * )
      if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 8),
                  child: Container(
                    width: 4.5,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: _RichInlineText(text: trimmed.substring(2)),
                ),
              ],
            ),
          ),
        );
        i++;
        continue;
      }

      // Regular paragraph line
      blocks.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: _RichInlineText(text: line),
        ),
      );
      i++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}

class _RichInlineText extends StatelessWidget {
  const _RichInlineText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
    var start = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: AppTheme.monoStyle.copyWith(
              color: p.accent,
              fontSize: 12,
              backgroundColor: p.surfaceElevated,
            ),
          ),
        );
      }
      start = match.end;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(
          color: p.textPrimary,
          fontSize: 13.5,
          height: 1.48,
        ),
        children: spans,
      ),
    );
  }
}

class _CodeBlockView extends StatelessWidget {
  const _CodeBlockView({required this.lang, required this.code});

  final String lang;
  final String code;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 5, 6, 4),
            child: Row(
              children: [
                Text(
                  lang.isEmpty ? 'code' : lang,
                  style: AppTheme.monoStyle.copyWith(
                    color: p.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Code copied'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 13.5,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(10),
            child: SelectableText(
              code,
              style: AppTheme.monoStyle.copyWith(
                color: p.textPrimary,
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkingBubble extends StatelessWidget {
  const _WorkingBubble({required this.phase});

  final String phase;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: p.accent,
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                phase,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineChatActions extends StatelessWidget {
  const _InlineChatActions({
    required this.session,
    required this.onApprove,
    required this.onReject,
    required this.onReply,
    this.onOpenTraces,
  });

  final RemoteSession session;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onReply;
  final VoidCallback? onOpenTraces;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final needsReview = session.state == SessionRunState.waitingApproval;
    final isRunning = session.state.isActive;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: onReject,
          icon: Icon(
            isRunning ? Icons.stop_rounded : Icons.close_rounded,
            size: 15,
            color: p.danger,
          ),
          label: Text(
            needsReview ? 'Reject' : (isRunning ? 'Stop' : 'Pause'),
            style: TextStyle(
              color: p.danger,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: p.danger.withValues(alpha: 0.4)),
            backgroundColor: p.danger.withValues(alpha: 0.05),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: onApprove,
          icon: Icon(
            needsReview ? Icons.check_rounded : Icons.play_arrow_rounded,
            size: 15,
          ),
          label: Text(
            needsReview ? 'Approve' : 'Resume',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: needsReview ? p.success : p.accent,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: onReply,
          icon: Icon(Icons.reply_rounded, size: 15, color: p.textPrimary),
          label: Text(
            'Reply',
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: p.borderStrong),
            backgroundColor: p.surface,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        if (onOpenTraces != null)
          OutlinedButton.icon(
            onPressed: onOpenTraces,
            icon: Icon(
              Icons.terminal_rounded,
              size: 14,
              color: p.textSecondary,
            ),
            label: Text(
              'Traces (${session.traces.length})',
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: p.border),
              backgroundColor: p.surface,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
      ],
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

class _RoadmapCard extends StatelessWidget {
  const _RoadmapCard({required this.steps});

  final List<RoadmapStep> steps;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            _RoadmapRow(
              step: steps[i],
              isLast: i == steps.length - 1,
            ),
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
      RoadmapStepState.blocked => (Icons.pause_circle_filled_rounded, p.warning),
      RoadmapStepState.pending => (Icons.circle_outlined, p.textMuted),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Icon(icon, size: 17, color: color),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: p.border,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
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
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 12,
                      ),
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

class _DiffCardView extends StatelessWidget {
  const _DiffCardView({required this.diff});

  final DiffCard diff;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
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
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '+${diff.addedLines}',
                      style: AppTheme.monoStyle.copyWith(
                        color: p.success,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '-${diff.removedLines}',
                      style: AppTheme.monoStyle.copyWith(
                        color: p.danger,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  diff.intent,
                  style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            color: p.surfaceElevated,
            padding: const EdgeInsets.all(10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                diff.snippet,
                style: AppTheme.monoStyle.copyWith(
                  color: p.textPrimary,
                  fontSize: 11,
                  height: 1.45,
                ),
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
    final t = widget.item;
    return Container(
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    t.succeeded
                        ? Icons.terminal_rounded
                        : Icons.error_outline_rounded,
                    size: 15,
                    color: t.succeeded ? p.running : p.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.command,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.monoStyle.copyWith(
                            color: p.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          t.summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: p.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded && t.output.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: SelectableText(
                t.output,
                style: AppTheme.monoStyle.copyWith(
                  color: p.textSecondary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
