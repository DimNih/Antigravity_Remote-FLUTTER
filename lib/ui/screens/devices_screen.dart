import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/responsive_frame.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key, required this.controller});

  final RemoteController controller;

  Future<void> _showPairDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController(text: 'http://192.168.1.');
    final tokenCtrl = TextEditingController();
    var surface = HostSurface.desktopApp;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Pair Companion Bridge'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Host name',
                  hintText: 'e.g. work-laptop',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bridge URL',
                  hintText: 'http://192.168.1.15:8787',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(
                  labelText: 'Pairing Token',
                  hintText: 'Copy from bridge startup banner',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('Desktop App'),
                    selected: surface == HostSurface.desktopApp,
                    onSelected: (_) =>
                        setState(() => surface = HostSurface.desktopApp),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('IDE Ext'),
                    selected: surface == HostSurface.ideExtension,
                    onSelected: (_) =>
                        setState(() => surface = HostSurface.ideExtension),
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
              child: const Text('Pair & Probe'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && urlCtrl.text.trim().isNotEmpty) {
      await controller.addAndProbeHost(
        name: nameCtrl.text,
        url: urlCtrl.text,
        token: tokenCtrl.text,
        surface: surface,
      );
    }
    nameCtrl.dispose();
    urlCtrl.dispose();
    tokenCtrl.dispose();
  }

  Future<void> _showEmulatorViewer(BuildContext context) async {
    var nonce = DateTime.now().millisecondsSinceEpoch;
    final p = context.palette;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final isSim = controller.activeHost.isSimulator;
          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.cast_rounded, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Emulator Screen Viewer', style: TextStyle(fontSize: 16)),
                ),
                IconButton(
                  tooltip: 'Refresh Frame',
                  onPressed: () => setState(
                    () => nonce = DateTime.now().millisecondsSinceEpoch,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                ),
              ],
            ),
            content: SizedBox(
              width: 280,
              height: 460,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: isSim
                    ? Container(
                        color: p.codeBg,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset('assets/preview_web.png'),
                            const SizedBox(height: 14),
                            Text(
                              'Live Emulator Stream Ready',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Connect a live bridge host to stream real PNG frames from GET /api/emulator/frame.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      )
                    : Image.network(
                        controller.emulatorFrameUrl(nonce: nonce),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Center(
                          child: Text(
                            'No live frame available.\nLaunch an emulator on the desktop first.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textMuted, fontSize: 12),
                          ),
                        ),
                      ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hPad = ResponsiveFrame.horizontalPadding(MediaQuery.sizeOf(context).width);
    return ResponsiveFrame(
      maxWidth: 880,
      child: ListView(
        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 96),
        children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Connected Hosts',
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showPairDialog(context),
              icon: const Icon(Icons.add_link_rounded, size: 16),
              label: const Text('Pair Host'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final host in controller.hosts) ...[
          _HostCard(
            host: host,
            active: controller.activeHost.id == host.id,
            onSelect: () => controller.switchHost(host.id),
            onProbe: () => controller.probeHost(host.id),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 16),
        Text(
          'Desktop Projects & IDE Launcher',
          style: TextStyle(
            color: p.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        for (final proj in controller.projects) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(Icons.folder_outlined, color: p.accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        proj.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${proj.stack} · ${proj.path}',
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
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () async {
                    final msg = await controller.openProjectOnHost(proj);
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(msg)));
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: const StadiumBorder(),
                    side: BorderSide(color: p.borderStrong),
                  ),
                  child: const Text('Open IDE', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 10),
        Text(
          'Android Emulator (Remote Host)',
          style: TextStyle(
            color: p.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.phone_android_rounded, color: p.accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.emulatorStatus.booted
                          ? 'Emulator live (${controller.emulatorStatus.runningDevices.join(', ')})'
                          : 'No emulator running',
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showEmulatorViewer(context),
                    icon: const Icon(Icons.cast_rounded, size: 15),
                    label: const Text('Screen Viewer'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final avd in controller.emulatorStatus.availableAvds)
                    ActionChip(
                      avatar: const Icon(Icons.play_arrow_rounded, size: 16),
                      label: Text(avd, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () async {
                        final msg = await controller.launchHostEmulator(avd);
                        if (context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(msg)));
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Start Companion Bridge',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Run on your laptop inside an Antigravity session (Desktop App or IDE extension):',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.codeBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.border),
                ),
                child: SelectableText(
                  'python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787',
                  style: AppTheme.monoStyle.copyWith(
                    color: p.success,
                    fontSize: 11.5,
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

class _HostCard extends StatelessWidget {
  const _HostCard({
    required this.host,
    required this.active,
    required this.onSelect,
    required this.onProbe,
  });

  final HostNode host;
  final bool active;
  final VoidCallback onSelect;
  final VoidCallback onProbe;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final statusColor = host.online ? p.success : p.textMuted;
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: active ? p.accent.withValues(alpha: 0.08) : p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? p.accent : p.border,
            width: active ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: Icon(host.surface.icon, size: 18, color: p.textSecondary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          host.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${host.surface.label} · ${host.url}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.monoStyle.copyWith(
                      color: p.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (host.online)
                  Text(
                    '${host.latencyMs}ms',
                    style: AppTheme.monoStyle.copyWith(
                      color: p.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    'Offline',
                    style: AppTheme.monoStyle.copyWith(
                      color: p.textMuted,
                      fontSize: 11,
                    ),
                  ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: onProbe,
                  child: Text(
                    'Probe',
                    style: TextStyle(
                      color: p.accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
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

