import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../providers/remote_controller.dart';

Future<void> showNewTaskSheet(
  BuildContext context,
  RemoteController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _NewTaskSheet(controller: controller),
  );
}

class _NewTaskSheet extends StatefulWidget {
  const _NewTaskSheet({required this.controller});

  final RemoteController controller;

  @override
  State<_NewTaskSheet> createState() => _NewTaskSheetState();
}

class _ModelFamily {
  const _ModelFamily({
    required this.label,
    required this.efforts,
    required this.idBuilder,
  });

  final String label;
  final List<String> efforts;
  final String Function(String effort) idBuilder;
}

final List<_ModelFamily> _antigravityModels = [
  _ModelFamily(
    label: 'Gemini Helium',
    efforts: const ['Low', 'Medium', 'High', 'XHigh'],
    idBuilder: (e) => 'Gemini Helium ($e)',
  ),
  _ModelFamily(
    label: 'Gemini Hydrogen',
    efforts: const ['Low', 'Medium', 'High', 'XHigh'],
    idBuilder: (e) => 'Gemini Hydrogen ($e)',
  ),
  _ModelFamily(
    label: 'Gemini Neon',
    efforts: const ['Low', 'Medium', 'High', 'XHigh'],
    idBuilder: (e) => 'Gemini Neon ($e)',
  ),
  _ModelFamily(
    label: 'Gemini Carbon',
    efforts: const ['Low', 'Medium', 'High'],
    idBuilder: (e) => 'Gemini Carbon ($e)',
  ),
  _ModelFamily(
    label: 'Orchestrator',
    efforts: const ['Neon', 'Carbon'],
    idBuilder: (e) => 'Orchestrator ($e)',
  ),
  _ModelFamily(
    label: 'Tier Alias',
    efforts: const ['flash_lite', 'flash', 'pro'],
    idBuilder: (e) => e,
  ),
];

class _NewTaskSheetState extends State<_NewTaskSheet> {
  final _titleController = TextEditingController();
  final _promptController = TextEditingController();
  int _familyIndex = 0;
  String _effort = 'Medium';
  bool _submitting = false;

  String get _selectedModelId =>
      _antigravityModels[_familyIndex].idBuilder(_effort);

  @override
  void initState() {
    super.initState();
    final active = widget.controller.accountUsage?.activeModel ?? '';
    for (var i = 0; i < _antigravityModels.length; i++) {
      final fam = _antigravityModels[i];
      for (final eff in fam.efforts) {
        if (fam.idBuilder(eff).toLowerCase() == active.toLowerCase()) {
          _familyIndex = i;
          _effort = eff;
          return;
        }
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final prompt = _promptController.text.trim();
    if (prompt.isEmpty) return;
    setState(() => _submitting = true);
    final created = await widget.controller.createTask(
      title: _titleController.text.trim(),
      prompt: prompt,
      model: _selectedModelId,
      tags: const ['remote'],
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (created != null) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Task started ($_selectedModelId): ${created.title}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final family = _antigravityModels[_familyIndex];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'New Remote Task',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                widget.controller.activeHost.name,
                style: AppTheme.monoStyle.copyWith(
                  color: p.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: 'Title (optional)',
              hintText: 'e.g. Fix WebSocket reconnect bug',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _promptController,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Instruction',
              hintText: 'Describe the project task, bug fix, or verification run…',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'MODEL',
            style: TextStyle(
              color: p.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<int>(
                  initialValue: _familyIndex,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    for (var i = 0; i < _antigravityModels.length; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text(
                          _antigravityModels[i].label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                  onChanged: (idx) {
                    if (idx == null) return;
                    setState(() {
                      _familyIndex = idx;
                      final nextEfforts = _antigravityModels[idx].efforts;
                      if (!nextEfforts.contains(_effort)) {
                        _effort = nextEfforts.contains('Medium')
                            ? 'Medium'
                            : nextEfforts.first;
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  key: ValueKey('effort-$_familyIndex'),
                  initialValue: _effort,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    for (final eff in family.efforts)
                      DropdownMenuItem(
                        value: eff,
                        child: Text(
                          eff,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _effort = val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _selectedModelId,
            style: AppTheme.monoStyle.copyWith(
              color: p.textMuted,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(_submitting ? 'Dispatching…' : 'Launch on Host'),
            ),
          ),
        ],
      ),
    );
  }
}

