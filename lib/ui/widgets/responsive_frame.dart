import 'package:material_ui/material_ui.dart';

/// Centers page content on wide desktop/web screens and scales horizontal
/// padding gracefully across phone, tablet, and desktop breakpoints.
class ResponsiveFrame extends StatelessWidget {
  const ResponsiveFrame({
    super.key,
    required this.child,
    this.maxWidth = 1120,
  });

  final Widget child;
  final double maxWidth;

  static double horizontalPadding(double width) {
    if (width >= 1040) return 28;
    if (width >= 720) return 24;
    return 16;
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

