import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'providers/remote_controller.dart';
import 'ui/screens/app_shell.dart';

void main() {
  runApp(const AntigravityRemoteApp());
}

class AntigravityRemoteApp extends StatefulWidget {
  const AntigravityRemoteApp({super.key, this.controller});

  final RemoteController? controller;

  @override
  State<AntigravityRemoteApp> createState() => _AntigravityRemoteAppState();
}

class _AntigravityRemoteAppState extends State<AntigravityRemoteApp> {
  late final RemoteController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? RemoteController();
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Antigravity Remote',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildLight(),
          darkTheme: AppTheme.buildDark(),
          themeMode: _controller.themeMode,
          home: AppShell(controller: _controller),
        );
      },
    );
  }
}
