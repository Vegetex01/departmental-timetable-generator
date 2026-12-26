import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import '../widgets/availability_field.dart';
import '../widgets/common.dart';

class LecturersScreen extends StatelessWidget {
  const LecturersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    return PageScaffold(
      title: 'Manage Lecturers',
      subtitle: 'Availability by day and time',
      action: ColorButton(
        label: 'Add Lecturer',
        icon: Icons.add,
        color: AppColors.accent,
        onPressed: () => showLecturerDialog(context),
      ),
      child: s.lecturers.isEmpty
          ? const EmptyState(icon: Icons.groups_outlined, message: 'No lecturers yet. Add your first lecturer.')
          : AdminTable(
              columns: const ['Name', 'Courses', 'Available days', 'Hours', ''],
              rows: [
                for (final l in s.lecturers)
                  DataRow(cells: [
                    DataCell(Text(l.name)),
                    DataCell(Text(
                      s.courses.where((c) => c.lecturerId == l.id).map((c) => c.code).join(', ').ifEmpty('—'),
                    )),
                    DataCell(Text(l.availability.daysLabel)),
                    DataCell(Text(l.availability.hoursLabel)),
                    actionsCell(
                      onEdit: () => showLecturerDialog(context, existing: l),
                      onDelete: () async {
                        if (await confirmDelete(context, l.name)) s.deleteLecturer(l.id);
                      },
                    ),
                  ]),
              ],
            ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

Future<void> showLecturerDialog(BuildContext context, {Lecturer? existing}) {
  return showDialog(context: context, builder: (_) => _LecturerDialog(existing: existing));
}

class _LecturerDialog extends StatefulWidget {
  final Lecturer? existing;
  const _LecturerDialog({this.existing});

  @override
  State<_LecturerDialog> createState() => _LecturerDialogState();
}

class _LecturerDialogState extends State<_LecturerDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late Availability _avail = widget.existing?.availability ?? Availability.workWeek;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_avail.days.isEmpty) {
      setState(() => _error = 'Pick at least one available day');
      return;
    }
    if (_avail.endMin <= _avail.startMin) {
      setState(() => _error = 'End time must be after start time');
      return;
    }
    context.read<AdminStore>().saveLecturer(Lecturer(
          id: widget.existing?.id ?? const Uuid().v4(),
          name: _name.text.trim(),
          availability: _avail,
        ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.panel,
      title: Text(widget.existing == null ? 'Add Lecturer' : 'Edit Lecturer'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                AvailabilityField(
                  initial: _avail,
                  onChanged: (a) => setState(() {
                    _avail = a;
                    _error = null;
                  }),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: AppColors.danger)),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
