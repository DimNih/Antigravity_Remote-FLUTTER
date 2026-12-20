import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/pressable_card.dart';
import '../widgets/pulse_dot.dart';
import '../widgets/responsive_frame.dart';

Future<void> openPreviewUrl(BuildContext context, String rawUrl) async {
  final uri = Uri.tryParse(rawUrl);
  if (uri == null || !(uri.hasScheme)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Invalid URL: $rawUrl')),
    );
    return;
  }
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not open $rawUrl')),
    );
  }
}

class PreviewsScreen extends StatelessWidget {
  const PreviewsScreen({super.key, required this.controller});

  final RemoteController controller;

  Future<void> _showAddPreviewDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController(text: 'http://192.168.1.');
    final fwCtrl = TextEditingController(text: 'Web Dev Server');
    var kind = PreviewKind.web;

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add Live Preview'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Project name',
                  hintText: 'e.g. Portfolio Vite App',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL',
                  hintText: 'http://192.168.1.15:5173',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: fwCtrl,
                decoration: const InputDecoration(
                  labelText: 'Framework / label',
                  hintText: 'Next.js, Flutter Web, FastAPI…',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (final k in PreviewKind.values)
                    ChoiceChip(
                      label: Text(k.label),
                      selected: kind == k,
                      onSelected: (_) => setState(() => kind = k),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add Preview'),
            ),
          ],
        ),
      ),
    );
    if (added == true && urlCtrl.text.trim().isNotEmpty) {
      controller.addCustomPreview(
        name: nameCtrl.text,
        url: urlCtrl.text,
        kind: kind,
        framework: fwCtrl.text.trim().isEmpty ? 'Custom' : fwCtrl.text.trim(),
      );
    }
    nameCtrl.dispose();
    urlCtrl.dispose();
    fwCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final previews = controller.previews;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final hPad = ResponsiveFrame.horizontalPadding(screenWidth);
    final useTwoCols = screenWidth >= 780;

    return RefreshIndicator(
      onRefresh: controller.refreshSessions,
      child: ResponsiveFrame(
        child: ListView(
          padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 96),
          children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  p.accent.withValues(alpha: 0.92),
                  p.brand.withValues(alpha: 0.88),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Live Device Previews',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Open running Web, API, or Android dev servers directly from your phone or browser.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => _showAddPreviewDialog(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: p.accent,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  child: const Text(
                    '+ Add URL',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(Icons.phone_android_rounded, size: 18, color: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Use Android Emulator URL (10.0.2.2)',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        controller.useEmulatorUrls
                            ? 'Opening host services via 10.0.2.2'
                            : 'Opening host services via LAN / HTTPS URL',
                        style: TextStyle(color: p.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: controller.useEmulatorUrls,
                  onChanged: controller.setUseEmulatorUrls,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              if (!useTwoCols) {
                return Column(
                  children: [
                    for (final prev in previews) ...[
                      _PreviewListCard(
                        preview: prev,
                        resolvedUrl: controller.resolvePreviewUrl(prev),
                        onOpen: () => openPreviewUrl(
                          context,
                          controller.resolvePreviewUrl(prev),
                        ),
                        onCopy: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: controller.resolvePreviewUrl(prev),
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Preview URL copied')),
                          );
                        },
                        onStar: () => controller.togglePreviewStar(prev.id),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                );
              }
              const gap = 12.0;
              final itemW = (constraints.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final prev in previews)
                    SizedBox(
                      width: itemW,
                      child: _PreviewListCard(
                        preview: prev,
                        resolvedUrl: controller.resolvePreviewUrl(prev),
                        onOpen: () => openPreviewUrl(
                          context,
                          controller.resolvePreviewUrl(prev),
                        ),
                        onCopy: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: controller.resolvePreviewUrl(prev),
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Preview URL copied')),
                          );
                        },
                        onStar: () => controller.togglePreviewStar(prev.id),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        ),
      ),
    );
  }
}

class _PreviewListCard extends StatelessWidget {
  const _PreviewListCard({
    required this.preview,
    required this.resolvedUrl,
    required this.onOpen,
    required this.onCopy,
    required this.onStar,
  });

  final LivePreview preview;
  final String resolvedUrl;
  final VoidCallback onOpen;
  final VoidCallback onCopy;
  final VoidCallback onStar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final badgeColor = preview.isLive ? p.success : p.textMuted;
    final thumb = preview.kind == PreviewKind.api
        ? 'assets/preview_api.png'
        : 'assets/preview_web.png';
    return PressableCard(
      onTap: onOpen,
      borderRadius: 18,
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 112,
              width: double.infinity,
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
                    top: 10,
                    right: 10,
                    child: InkWell(
                      onTap: onStar,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          preview.starred
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 17,
                          color: preview.starred ? p.danger : Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: p.amber,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PulseDot(
                            color: badgeColor,
                            size: 6,
                            active: preview.isLive,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            preview.isLive
                                ? 'LIVE · ${preview.latencyMs}ms'
                                : 'OFFLINE',
                            style: AppTheme.monoStyle.copyWith(
                              color: const Color(0xFF0F172A),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(preview.kind.icon, color: p.accent, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          preview.name,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        ':${preview.port}',
                        style: AppTheme.monoStyle.copyWith(
                          color: p.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preview.framework,
                    style: TextStyle(color: p.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: p.codeBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border),
            ),
            child: Text(
              resolvedUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.monoStyle.copyWith(
                color: p.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('Copy URL'),
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    side: BorderSide(color: p.borderStrong),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: const Text('Open Live'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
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

