import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../models/antigravity_models.dart';
import '../../providers/remote_controller.dart';
import '../widgets/pulse_dot.dart';

/// First-run pairing screen requiring the user to connect to their live
/// Antigravity Desktop App or IDE Extension bridge before entering the dashboard.
class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key, required this.controller});

  final RemoteController controller;

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  final _nameCtrl = TextEditingController(text: 'My Workstation');
  final _urlCtrl = TextEditingController(text: 'http://10.0.2.2:8787');
  final _tokenCtrl = TextEditingController();
  HostSurface _surface = HostSurface.desktopApp;
  bool _connecting = false;
  String? _error;

  static const _bridgeCmd =
      'python3 bridge/antigravity_bridge.py --host 0.0.0.0 --port 8787';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final url = _urlCtrl.text.trim();
    final token = _tokenCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'Enter your bridge URL first.');
      return;
    }
    setState(() {
      _connecting = true;
      _error = null;
    });
    final ok = await widget.controller.pairAndLoadLiveHost(
      name: _nameCtrl.text.trim(),
      url: url,
      token: token,
      surface: _surface,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _connecting = false;
        _error = widget.controller.lastError ??
            'Could not connect. Verify the bridge is running and reachable.';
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
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/logo.png',
                          width: 44,
                          height: 44,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Antigravity Remote',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                PulseDot(color: p.accent, size: 6),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Pair your Desktop or IDE first',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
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
                  const SizedBox(height: 22),

                  // Target surface selector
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
                        Text(
                          '1. SELECT ANTIGRAVITY TARGET',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _SurfaceOption(
                                icon: Icons.desktop_windows_outlined,
                                label: 'Desktop App',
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
                                label: 'IDE Extension',
                                selected: _surface == HostSurface.ideExtension,
                                onTap: () => setState(
                                  () => _surface = HostSurface.ideExtension,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '2. START BRIDGE ON YOUR LAPTOP',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: p.codeBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: p.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: SelectableText(
                                  _bridgeCmd,
                                  style: AppTheme.monoStyle.copyWith(
                                    color: p.textSecondary,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy command',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  Clipboard.setData(
                                    const ClipboardData(text: _bridgeCmd),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Bridge command copied'),
                                    ),
                                  );
                                },
                                icon: Icon(
                                  Icons.copy_rounded,
                                  size: 16,
                                  color: p.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '3. ENTER BRIDGE ADDRESS & TOKEN',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ActionChip(
                              label: const Text(
                                'Emulator (10.0.2.2)',
                                style: TextStyle(fontSize: 11),
                              ),
                              onPressed: () => setState(
                                () => _urlCtrl.text = 'http://10.0.2.2:8787',
                              ),
                            ),
                            ActionChip(
                              label: const Text(
                                'Localhost (127.0.0.1)',
                                style: TextStyle(fontSize: 11),
                              ),
                              onPressed: () => setState(
                                () => _urlCtrl.text = 'http://127.0.0.1:8787',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Host name',
                            hintText: 'e.g. dimas-laptop',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _urlCtrl,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'Bridge URL',
                            hintText: 'http://192.168.1.104:8787',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _tokenCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Pairing Token',
                            hintText: 'Paste token printed by bridge',
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: p.danger.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: p.danger.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(color: p.danger, fontSize: 12),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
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
                              _connecting ? 'Connecting…' : 'Pair & Connect',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: widget.controller.enterDemoMode,
                    child: Text(
                      'Continue with Simulator Demo Mode',
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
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
            Icon(
              icon,
              size: 16,
              color: selected ? p.accent : p.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? p.textPrimary : p.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

