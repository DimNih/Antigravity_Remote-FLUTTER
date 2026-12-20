class Formatters {
  static String relativeTime(DateTime timestamp, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(timestamp);
    if (diff.inSeconds < 10) return 'just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  static String elapsed(Duration duration) {
    final m = duration.inMinutes;
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (m >= 60) {
      final h = duration.inHours;
      final mm = m.remainder(60).toString().padLeft(2, '0');
      return '${h}h ${mm}m';
    }
    return '${m}m ${s}s';
  }

  static String compactTokens(int tokens) {
    if (tokens >= 1000) {
      final k = tokens / 1000.0;
      return '${k.toStringAsFixed(k >= 100 ? 0 : 1)}k';
    }
    return '$tokens';
  }
}

