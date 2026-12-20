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

class _NewTaskSheetState extends State<_NewTaskSheet> {
  final _titleController = TextEditingController();
  final _promptController = TextEditingController();
  String _model = 'flash';
  bool _submitting = false;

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
      model: _model,
      tags: const ['remote'],
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (created != null) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Task started: ${created.title}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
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
                  fontWeight: FontWeight.w600,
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
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final tier in const ['flash_lite', 'flash', 'pro'])
                ChoiceChip(
                  label: Text(
                    tier,
                    style: AppTheme.monoStyle.copyWith(fontSize: 11),
                  ),
                  selected: _model == tier,
                  onSelected: (_) => setState(() => _model = tier),
                ),
            ],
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
                  borderRadius: BorderRadius.circular(8),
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

