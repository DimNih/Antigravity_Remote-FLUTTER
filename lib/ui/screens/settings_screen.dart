import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/pulse_dot.dart';
import '../widgets/responsive_frame.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final RemoteController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Timer? _usageTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.refreshAccountUsage();
    });
    _usageTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) widget.controller.refreshAccountUsage();
    });
  }

  @override
  void dispose() {
    _usageTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final p = context.palette;
    final hPad = ResponsiveFrame.horizontalPadding(MediaQuery.sizeOf(context).width);
    final usage = controller.accountUsage;

    return ResponsiveFrame(
      maxWidth: 760,
      child: ListView(
        padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 96),
        children: [
        _SettingsSection(
          title: 'Google Account & Usage',
          child: _AccountUsageCard(
            host: controller.activeHost,
            usage: usage,
            onRefresh: controller.refreshAccountUsage,
            onSyncDialog: () => _openSyncDialog(context, controller, usage),
          ),
        ),
        const SizedBox(height: 12),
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
                  'Confirm critical',
                  style: TextStyle(color: p.textPrimary, fontSize: 13.5),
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
          title: 'Host',
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'v0.4.0',
                  style: AppTheme.monoStyle.copyWith(
                    color: p.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: controller.unpairToLogin,
                icon: Icon(Icons.logout_rounded, size: 15, color: p.danger),
                label: Text(
                  'Disconnect',
                  style: TextStyle(color: p.danger, fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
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
  Future<void> _openSyncDialog(
    BuildContext context,
    RemoteController controller,
    AccountUsage? usage,
  ) async {
    final emailCtrl = TextEditingController(
      text: usage != null && usage.accountName != 'Google Account'
          ? usage.accountName
          : '',
    );
    final planCtrl = TextEditingController(
      text: usage?.plan ?? 'Google AI Pro',
    );
    final gWeek = usage?.groups
        .where((g) => g.id == 'gemini')
        .firstOrNull
        ?.weekly;
    final g5h = usage?.groups
        .where((g) => g.id == 'gemini')
        .firstOrNull
        ?.fiveHour;
    final oWeek = usage?.groups
        .where((g) => g.id == 'claude_gpt')
        .firstOrNull
        ?.weekly;
    final o5h = usage?.groups
        .where((g) => g.id == 'claude_gpt')
        .firstOrNull
        ?.fiveHour;

    final gWeekPctCtrl = TextEditingController(
      text: (gWeek?.remainingPercent ?? 87).round().toString(),
    );
    final g5hPctCtrl = TextEditingController(
      text: (g5h?.remainingPercent ?? 50).round().toString(),
    );
    final oWeekPctCtrl = TextEditingController(
      text: (oWeek?.remainingPercent ?? 50).round().toString(),
    );
    final o5hPctCtrl = TextEditingController(
      text: (o5h?.remainingPercent ?? 100).round().toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sync Google Account & Usage'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Google Account Email',
                  hintText: 'you@gmail.com',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: planCtrl,
                decoration: const InputDecoration(
                  labelText: 'Plan',
                  hintText: 'Google AI Pro',
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Gemini Models (% left)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: gWeekPctCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Weekly %',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: g5hPctCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '5h %',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Claude & GPT Models (% left)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: oWeekPctCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Weekly %',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: o5hPctCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '5h %',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      double parsePct(String s, double fb) =>
          (double.tryParse(s.trim()) ?? fb).clamp(0.0, 100.0);
      await controller.updateAccountConfig({
        if (emailCtrl.text.trim().isNotEmpty)
          'accountName': emailCtrl.text.trim(),
        if (planCtrl.text.trim().isNotEmpty) 'plan': planCtrl.text.trim(),
        'calibration': {
          'geminiWeekly': {
            'remainingPercent': parsePct(gWeekPctCtrl.text, 87),
            if (gWeek?.resetIn.isNotEmpty == true) 'resetIn': gWeek!.resetIn,
          },
          'gemini5h': {
            'remainingPercent': parsePct(g5hPctCtrl.text, 50),
            if (g5h?.resetIn.isNotEmpty == true) 'resetIn': g5h!.resetIn,
          },
          'otherWeekly': {
            'remainingPercent': parsePct(oWeekPctCtrl.text, 50),
            if (oWeek?.resetIn.isNotEmpty == true) 'resetIn': oWeek!.resetIn,
          },
          'other5h': {
            'remainingPercent': parsePct(o5hPctCtrl.text, 100),
            if (o5h?.resetIn.isNotEmpty == true) 'resetIn': o5h!.resetIn,
          },
        },
      });
    }

    emailCtrl.dispose();
    planCtrl.dispose();
    gWeekPctCtrl.dispose();
    g5hPctCtrl.dispose();
    oWeekPctCtrl.dispose();
    o5hPctCtrl.dispose();
  }
}

class _AccountUsageCard extends StatelessWidget {
  const _AccountUsageCard({
    required this.host,
    required this.usage,
    required this.onRefresh,
    required this.onSyncDialog,
  });

  final HostNode host;
  final AccountUsage? usage;
  final VoidCallback onRefresh;
  final VoidCallback onSyncDialog;

  String _fmtTokens(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(2)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = usage;
    final accountLabel = data?.accountName ?? 'Google Account';
    final planLabel = data?.plan ?? 'Google AI Pro';
    final groups = data?.groups ?? const <ModelGroupUsage>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: p.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.account_circle_outlined, color: p.accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    accountLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      PulseDot(
                        color: host.online ? p.success : p.textMuted,
                        size: 7,
                        active: host.online,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          planLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.monoStyle.copyWith(
                            color: p.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onSyncDialog,
              tooltip: 'Sync Google account & quota',
              icon: Icon(Icons.tune_rounded, size: 18, color: p.accent),
            ),
            IconButton(
              onPressed: onRefresh,
              tooltip: 'Refresh usage',
              icon: Icon(Icons.refresh_rounded, size: 18, color: p.textSecondary),
            ),
          ],
        ),
        if (groups.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (var i = 0; i < groups.length; i++) ...[
            if (i > 0) ...[
              Divider(height: 20, color: p.border),
            ],
            Text(
              groups[i].label,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            _UsageRingRow(
              label: 'Weekly limit',
              window: groups[i].weekly,
              fmtTokens: _fmtTokens,
            ),
            const SizedBox(height: 10),
            _UsageRingRow(
              label: '5h limit',
              window: groups[i].fiveHour,
              fmtTokens: _fmtTokens,
            ),
          ],
        ] else ...[
          const SizedBox(height: 14),
          Text(
            'Memuat data usage realtime…',
            style: TextStyle(color: p.textMuted, fontSize: 12),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                data == null
                    ? 'Connecting…'
                    : (data.quotaSource == 'calibrated'
                        ? 'Synced with Desktop · ${data.activeRuns} run aktif'
                        : 'Estimasi lokal · Tap ikon sync untuk samakan'),
                style: TextStyle(color: p.textMuted, fontSize: 10.5),
              ),
            ),
            if (data != null)
              Text(
                Formatters.relativeTime(data.updatedAt),
                style: AppTheme.monoStyle.copyWith(
                  color: p.textMuted,
                  fontSize: 10,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _UsageRingRow extends StatelessWidget {
  const _UsageRingRow({
    required this.label,
    required this.window,
    required this.fmtTokens,
  });

  final String label;
  final QuotaWindow window;
  final String Function(int) fmtTokens;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pct = window.remainingPercent.clamp(0.0, 100.0);
    final ringColor = pct < 15
        ? p.danger
        : (pct < 35 ? p.warning : p.success);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                window.resetIn.isNotEmpty
                    ? '${window.resetIn} · ${fmtTokens(window.usedTokens)} / ${fmtTokens(window.limitTokens)}'
                    : '${fmtTokens(window.usedTokens)} / ${fmtTokens(window.limitTokens)}',
                style: AppTheme.monoStyle.copyWith(
                  color: p.textMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '${pct.round()}% left',
          style: AppTheme.monoStyle.copyWith(
            color: p.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            value: pct / 100.0,
            strokeWidth: 2.6,
            backgroundColor: p.border,
            valueColor: AlwaysStoppedAnimation<Color>(ringColor),
          ),
        ),
      ],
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

