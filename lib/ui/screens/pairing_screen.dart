import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/pulse_dot.dart';

class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key, required this.controller});

  final RemoteController controller;

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  final _urlCtrl = TextEditingController(text: 'http://10.0.2.2:8787');
  final _tokenCtrl = TextEditingController();
  HostSurface _surface = HostSurface.desktopApp;
  bool _connecting = false;
  String? _error;

  static const _bridgeCmd =
      'python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787';

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'Bridge URL required');
      return;
    }
    final parsed = Uri.tryParse(url);
    if (parsed != null && parsed.host == '0.0.0.0') {
      setState(
        () => _error =
            '0.0.0.0 cannot be reached from a phone. Use the Phone URL (LAN IP) printed by the bridge.',
      );
      return;
    }
    setState(() {
      _connecting = true;
      _error = null;
    });
    final ok = await widget.controller.pairAndLoadLiveHost(
      name: _surface.label,
      url: url,
      token: _tokenCtrl.text.trim(),
      surface: _surface,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _connecting = false;
        _error = widget.controller.lastError ?? 'Connection failed';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset('assets/logo.png', width: 40, height: 40),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Antigravity',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PulseDot(color: p.accent, size: 7),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Toggle Theme',
                        onPressed: () {
                          final next = widget.controller.themeMode == ThemeMode.dark
                              ? ThemeMode.light
                              : ThemeMode.dark;
                          widget.controller.setThemeMode(next);
                        },
                        icon: Icon(
                          widget.controller.themeMode == ThemeMode.dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          color: p.textSecondary,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SurfaceOption(
                                icon: Icons.desktop_windows_outlined,
                                label: 'Desktop',
                                selected: _surface == HostSurface.desktopApp,
                                onTap: () => setState(
                                  () => _surface = HostSurface.desktopApp,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SurfaceOption(
                                icon: Icons.code_rounded,
                                label: 'IDE',
                                selected: _surface == HostSurface.ideExtension,
                                onTap: () => setState(
                                  () => _surface = HostSurface.ideExtension,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _urlCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'Bridge URL',
                            hintText: 'http://192.168.1.x:8787',
                            helperText:
                                'Phone: laptop LAN IP (same Wi-Fi) · Emulator: 10.0.2.2',
                            helperMaxLines: 2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _tokenCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Token',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              label: const Text('10.0.2.2', style: TextStyle(fontSize: 11)),
                              onPressed: () => setState(
                                () => _urlCtrl.text = 'http://10.0.2.2:8787',
                              ),
                            ),
                            ActionChip(
                              label: const Text('USB / Local', style: TextStyle(fontSize: 11)),
                              onPressed: () => setState(
                                () => _urlCtrl.text = 'http://127.0.0.1:8787',
                              ),
                            ),
                            ActionChip(
                              avatar: Icon(Icons.copy_rounded, size: 14, color: p.accent),
                              label: const Text('Bridge CLI', style: TextStyle(fontSize: 11)),
                              onPressed: () {
                                Clipboard.setData(
                                  const ClipboardData(text: _bridgeCmd),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Copied')),
                                );
                              },
                            ),
                          ],
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.danger, fontSize: 12),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _connecting ? null : _connect,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            _connecting ? 'Connecting…' : 'Connect',
                            style: const TextStyle(
                              fontSize: 14,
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
          ),
        ),
      ),
    );
  }
}

class _SurfaceOption extends StatelessWidget {
  const _SurfaceOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? p.accent.withValues(alpha: 0.14) : p.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? p.accent : p.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? p.accent : p.textMuted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? p.textPrimary : p.textSecondary,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
