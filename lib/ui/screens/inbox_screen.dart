import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/pressable_card.dart';
import '../widgets/pulse_dot.dart';
import '../widgets/responsive_frame.dart';
import '../widgets/session_row.dart';
import 'previews_screen.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({
    super.key,
    required this.controller,
    required this.onOpenSession,
    required this.onOpenSessionsTab,
    required this.onOpenPreviews,
    required this.onOpenDevices,
    required this.onNewTask,
  });

  final RemoteController controller;
  final ValueChanged<RemoteSession> onOpenSession;
  final VoidCallback onOpenSessionsTab;
  final VoidCallback onOpenPreviews;
  final VoidCallback onOpenDevices;
  final VoidCallback onNewTask;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final _searchCtrl = TextEditingController();
  final _heroCtrl = PageController(viewportFraction: 0.90);

  @override
  void dispose() {
    _searchCtrl.dispose();
    _heroCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = context.palette;
    final query = _searchCtrl.text.trim().toLowerCase();
    final attention = c.attentionSessions
        .where(
          (s) =>
              query.isEmpty ||
              s.title.toLowerCase().contains(query) ||
              s.project.toLowerCase().contains(query),
        )
        .toList();
    final active = c.activeSessions
        .where(
          (s) =>
              query.isEmpty ||
              s.title.toLowerCase().contains(query) ||
              s.project.toLowerCase().contains(query),
        )
        .toList();

    final screenWidth = MediaQuery.sizeOf(context).width;
    final hPad = ResponsiveFrame.horizontalPadding(screenWidth);
    final isWideHero = screenWidth >= 780;

    return RefreshIndicator(
      onRefresh: c.refreshSessions,
      color: p.accent,
      child: ResponsiveFrame(
        child: ListView(
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 96),
          children: [
          // 1. Greeting header with custom Antigravity Remote logo + live sync pulse
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Image.asset(
                  'assets/logo.png',
                  width: 40,
                  height: 40,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Antigravity Remote',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    InkWell(
                      onTap: widget.onOpenDevices,
                      borderRadius: BorderRadius.circular(999),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PulseDot(
                            color: c.activeHost.online ? p.success : p.danger,
                            size: 7,
                            active: c.activeHost.online,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            c.activeHost.isSimulator
                                ? 'Live Simulator · ${Formatters.relativeTime(c.lastSyncedAt)}'
                                : '${c.activeHost.name} · ${c.activeHost.latencyMs}ms',
                            style: AppTheme.monoStyle.copyWith(
                              color: p.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  final next = c.themeMode == ThemeMode.dark
                      ? ThemeMode.light
                      : ThemeMode.dark;
                  c.setThemeMode(next);
                },
                tooltip: 'Toggle Theme',
                icon: Icon(
                  c.themeMode == ThemeMode.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  color: p.textSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2. Compact 3-column bento bar + flush emerald action block
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _BentoStatCell(
                      label: 'Active',
                      value: '${c.runningCount}',
                      color: p.running,
                      onTap: widget.onOpenSessionsTab,
                    ),
                  ),
                  VerticalDivider(width: 1, color: p.border),
                  Expanded(
                    child: _BentoStatCell(
                      label: 'Review',
                      value: '${c.pendingCount}',
                      color: c.pendingCount > 0 ? p.warning : p.textPrimary,
                      onTap: widget.onOpenSessionsTab,
                    ),
                  ),
                  VerticalDivider(width: 1, color: p.border),
                  Expanded(
                    child: _BentoStatCell(
                      label: 'Previews',
                      value: '${c.previews.length}',
                      color: p.accent,
                      onTap: widget.onOpenPreviews,
                    ),
                  ),
                  InkWell(
                    onTap: widget.onNewTask,
                    child: Container(
                      width: 68,
                      color: p.accent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_rounded, color: Colors.white, size: 22),
                          SizedBox(height: 2),
                          Text(
                            'Run',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Full-width pill search bar
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search sessions, projects, or previews…',
              prefixIcon: Icon(Icons.search_rounded, color: p.accent, size: 20),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded, size: 17),
                    ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. Quick circular shortcuts row
          SizedBox(
            height: 78,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _QuickCircle(
                  icon: Icons.language_rounded,
                  label: 'Live Web',
                  color: p.accent,
                  filled: true,
                  onTap: widget.onOpenPreviews,
                ),
                _QuickCircle(
                  icon: Icons.desktop_windows_outlined,
                  label: 'Desktop',
                  color: p.brand,
                  onTap: widget.onOpenDevices,
                ),
                _QuickCircle(
                  icon: Icons.code_rounded,
                  label: 'IDE Ext',
                  color: p.running,
                  onTap: widget.onOpenDevices,
                ),
                _QuickCircle(
                  icon: Icons.rocket_launch_outlined,
                  label: 'New Task',
                  color: p.amber,
                  onTap: widget.onNewTask,
                ),
                _QuickCircle(
                  icon: Icons.sync_rounded,
                  label: 'Sync Now',
                  color: p.success,
                  onTap: c.refreshSessions,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 5. Responsive hero cards (2-column on wide screens, peeking carousel on mobile)
          if (isWideHero)
            SizedBox(
              height: 144,
              child: Row(
                children: [
                  Expanded(
                    child: _HeroCard(
                      imageAsset: 'assets/hero_live.png',
                      gradient: [p.accent, const Color(0xFF047857)],
                      badge: c.runningCount > 0 ? 'LIVE EXECUTION' : 'READY',
                      title: active.isNotEmpty
                          ? active.first.title
                          : 'Launch a new agent task',
                      subtitle: active.isNotEmpty
                          ? 'Elapsed ${Formatters.elapsed(active.first.elapsed)} · ${active.first.project}'
                          : 'Dispatch prompts to Desktop or IDE hosts',
                      ctaLabel: active.isNotEmpty ? 'Inspect Live' : 'New Task',
                      onTap: () {
                        if (active.isNotEmpty) {
                          widget.onOpenSession(active.first);
                        } else {
                          widget.onNewTask();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _HeroCard(
                      imageAsset: 'assets/preview_api.png',
                      gradient: [p.brand, const Color(0xFF3730A3)],
                      badge: 'REMOTE PREVIEW',
                      title: 'Open Web & API on Phone',
                      subtitle:
                          '${c.previews.length} live servers ready to launch instantly',
                      ctaLabel: 'Open Previews',
                      onTap: widget.onOpenPreviews,
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 142,
              child: PageView(
                controller: _heroCtrl,
                padEnds: false,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _HeroCard(
                      imageAsset: 'assets/hero_live.png',
                      gradient: [p.accent, const Color(0xFF047857)],
                      badge: c.runningCount > 0 ? 'LIVE EXECUTION' : 'READY',
                      title: active.isNotEmpty
                          ? active.first.title
                          : 'Launch a new agent task',
                      subtitle: active.isNotEmpty
                          ? 'Elapsed ${Formatters.elapsed(active.first.elapsed)} · ${active.first.project}'
                          : 'Dispatch prompts to Desktop or IDE hosts',
                      ctaLabel: active.isNotEmpty ? 'Inspect Live' : 'New Task',
                      onTap: () {
                        if (active.isNotEmpty) {
                          widget.onOpenSession(active.first);
                        } else {
                          widget.onNewTask();
                        }
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _HeroCard(
                      imageAsset: 'assets/preview_api.png',
                      gradient: [p.brand, const Color(0xFF3730A3)],
                      badge: 'REMOTE PREVIEW',
                      title: 'Open Web & API on Phone',
                      subtitle:
                          '${c.previews.length} live servers ready to launch instantly',
                      ctaLabel: 'Open Previews',
                      onTap: widget.onOpenPreviews,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          // 6. Live Previews horizontal peeking row
          _SectionTitleRow(
            title: 'Live Previews',
            actionLabel: 'See All',
            onAction: widget.onOpenPreviews,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 138,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: c.previews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final prev = c.previews[index];
                return _PreviewMiniCard(
                  preview: prev,
                  onTap: () => openPreviewUrl(
                    context,
                    c.resolvePreviewUrl(prev),
                  ),
                  onStar: () => c.togglePreviewStar(prev.id),
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // 7. Needs Attention
          if (attention.isNotEmpty) ...[
            _SectionTitleRow(
              title: 'Needs Attention (${attention.length})',
              actionLabel: 'View All',
              onAction: widget.onOpenSessionsTab,
            ),
            const SizedBox(height: 10),
            for (final s in attention) ...[
              SessionRow(
                session: s,
                selected: c.selectedSession?.id == s.id,
                onTap: () => widget.onOpenSession(s),
                onPinTap: () => c.togglePin(s.id),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 10),
          ],

          // 8. Active Runs
          _SectionTitleRow(
            title: 'Active Runs (${active.length})',
            actionLabel: 'Sessions',
            onAction: widget.onOpenSessionsTab,
          ),
          const SizedBox(height: 10),
          for (final s in active) ...[
            SessionRow(
              session: s,
              selected: c.selectedSession?.id == s.id,
              onTap: () => widget.onOpenSession(s),
              onPinTap: () => c.togglePin(s.id),
            ),
            const SizedBox(height: 10),
          ],
        ],
        ),
      ),
    );
  }
}

class _BentoStatCell extends StatelessWidget {
  const _BentoStatCell({
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: p.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                value,
                key: ValueKey(value),
                style: AppTheme.monoStyle.copyWith(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickCircle extends StatelessWidget {
  const _QuickCircle({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: filled ? color : p.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: filled ? color : p.border,
                  width: 1,
                ),
              ),
              child: Icon(
                icon,
                color: filled ? Colors.white : color,
                size: 22,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.gradient,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.onTap,
    this.imageAsset,
  });

  final List<Color> gradient;
  final String badge;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final VoidCallback onTap;
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return PressableCard(
      onTap: onTap,
      borderRadius: 20,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageAsset != null)
              Image.asset(imageAsset!, fit: BoxFit.cover),
            // Soft left-side scrim ensures headline readability over artwork
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.58),
                    Colors.black.withValues(alpha: 0.18),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FractionallySizedBox(
                    widthFactor: 0.56,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FractionallySizedBox(
                    widthFactor: 0.56,
                    child: Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.90),
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: gradient.first,
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                    ),
                    child: Text(
                      ctaLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitleRow extends StatelessWidget {
  const _SectionTitleRow({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              actionLabel,
              style: TextStyle(
                color: p.accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PreviewMiniCard extends StatelessWidget {
  const _PreviewMiniCard({
    required this.preview,
    required this.onTap,
    required this.onStar,
  });

  final LivePreview preview;
  final VoidCallback onTap;
  final VoidCallback onStar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final thumb = preview.kind == PreviewKind.api
        ? 'assets/preview_api.png'
        : 'assets/preview_web.png';
    return PressableCard(
      onTap: onTap,
      borderRadius: 18,
      child: Container(
        width: 176,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(thumb, fit: BoxFit.cover),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.45),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: onStar,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          preview.starred
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 15,
                          color: preview.starred ? p.danger : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.amber,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'LIVE · ${preview.latencyMs}ms',
                        style: AppTheme.monoStyle.copyWith(
                          color: const Color(0xFF0F172A),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preview.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${preview.framework} · :${preview.port}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoStyle.copyWith(
                      color: p.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
