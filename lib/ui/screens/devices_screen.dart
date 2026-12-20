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

