import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';

Color runStateColor(SessionRunState state, AppPalette p) => switch (state) {
  SessionRunState.running => p.running,
  SessionRunState.waitingApproval => p.warning,
  SessionRunState.completed => p.success,
  SessionRunState.failed => p.danger,
  SessionRunState.cancelling => p.warning,
  SessionRunState.idle => p.textMuted,
};

Color riskColor(RiskTier risk, AppPalette p) => switch (risk) {
  RiskTier.autonomous => p.success,
  RiskTier.review => p.warning,
  RiskTier.critical => p.danger,
};

class StatusDot extends StatelessWidget {
  const StatusDot({
    super.key,
    required this.state,
    this.size = 8,
  });

  final SessionRunState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = runStateColor(state, p);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: state.isActive
            ? Border.all(color: color.withValues(alpha: 0.35), width: 3)
            : null,
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.state});

  final SessionRunState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = runStateColor(state, p);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusDot(state: state, size: 6),
          const SizedBox(width: 5),
          Text(
            state.label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class RiskBadge extends StatelessWidget {
  const RiskBadge({super.key, required this.risk});

  final RiskTier risk;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = riskColor(risk, p);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        risk.label.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class HostLatencyPill extends StatelessWidget {
  const HostLatencyPill({
    super.key,
    required this.host,
    this.onTap,
  });

  final HostNode host;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dotColor = host.online ? p.success : p.danger;
    final label = host.isSimulator
        ? 'Simulator'
        : host.online
            ? '${host.surface.shortLabel} · ${host.latencyMs}ms'
            : '${host.surface.shortLabel} · Offline';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTheme.monoStyle.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          Text(
            value,
            style: AppTheme.monoStyle.copyWith(
              color: accent ?? p.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

