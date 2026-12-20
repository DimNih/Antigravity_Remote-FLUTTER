import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../providers/remote_controller.dart';
import '../widgets/responsive_frame.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final RemoteController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hPad = ResponsiveFrame.horizontalPadding(MediaQuery.sizeOf(context).width);
    return ResponsiveFrame(
      maxWidth: 760,
      child: ListView(
        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 96),
        children: [
        _SettingsSection(
          title: 'Appearance',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Theme Mode',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 16),
                    label: Text('Dark'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 16),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.settings_brightness_outlined, size: 16),
                    label: Text('Auto'),
                  ),
                ],
                selected: {controller.themeMode},
                onSelectionChanged: (set) {
                  controller.setThemeMode(set.first);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SettingsSection(
          title: 'Safety & Sync',
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Confirm critical checkpoints',
                  style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                ),
                subtitle: Text(
                  'Require confirmation dialog before approving critical actions.',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
                value: controller.confirmCriticalActions,
                onChanged: controller.setConfirmCriticalActions,
              ),
              Divider(height: 1, color: p.border),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Sync interval',
                      style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                    ),
                  ),
                  DropdownButton<int>(
                    value: controller.pollSeconds,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 5, child: Text('5s')),
                      DropdownMenuItem(value: 10, child: Text('10s')),
                      DropdownMenuItem(value: 30, child: Text('30s')),
                      DropdownMenuItem(value: 60, child: Text('60s')),
                    ],
                    onChanged: (v) {
                      if (v != null) controller.setPollSeconds(v);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SettingsSection(
          title: 'About',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Antigravity Remote v0.1.0',
                style: AppTheme.monoStyle.copyWith(
                  color: p.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Open-source cross-platform companion for Google Antigravity Desktop and IDE extensions. Built for Linux, Windows, Web, and Android.',
                style: TextStyle(color: p.textMuted, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: controller.unpairToLogin,
                icon: Icon(Icons.logout_rounded, size: 16, color: p.danger),
                label: Text(
                  'Disconnect & Re-pair Host',
                  style: TextStyle(color: p.danger, fontSize: 12.5),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: p.danger.withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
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

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.child});

  final String title;
  final Widget child;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: p.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

