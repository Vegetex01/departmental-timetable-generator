import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class CoursesScreen extends StatelessWidget {
  const CoursesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    return PageScaffold(
      title: 'Manage Courses',
      subtitle: 'Code, title, level and lecture duration',
      action: ColorButton(
        label: 'Add Course',
        icon: Icons.add,
        color: AppColors.blue,
        onPressed: () => showCourseDialog(context),
      ),
      child: s.courses.isEmpty
          ? const EmptyState(icon: Icons.school_outlined, message: 'No courses yet. Add your first course.')
          : AdminTable(
              columns: const ['Code', 'Title', 'Level', 'Lectures', 'Lecturer', ''],
              rows: [
                for (final c in s.courses)
                  DataRow(cells: [
                    DataCell(Text(c.code)),
                    DataCell(Text(c.title)),
                    DataCell(Text('${c.level}')),
                    DataCell(Text('${c.lecturesPerWeek} × ${c.durationHours} hr${c.durationHours > 1 ? 's' : ''} / week')),
                    DataCell(Text(s.lecturerName(c.lecturerId))),
                    actionsCell(
                      onEdit: () => showCourseDialog(context, existing: c),
                      onDelete: () async {
                        if (await confirmDelete(context, c.code)) s.deleteCourse(c.id);
                      },
                    ),
                  ]),
              ],
            ),
    );
  }
}

Future<void> showCourseDialog(BuildContext context, {Course? existing}) {
  return showDialog(context: context, builder: (_) => _CourseDialog(existing: existing));
}

class _CourseDialog extends StatefulWidget {
  final Course? existing;
  const _CourseDialog({this.existing});

  @override
  State<_CourseDialog> createState() => _CourseDialogState();
}

class _CourseDialogState extends State<_CourseDialog> {
  final _form = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.existing?.code ?? '');
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late int _level = widget.existing?.level ?? 100;
  late int _hours = widget.existing?.durationHours ?? 2;
  late int _perWeek = widget.existing?.lecturesPerWeek ?? 1;
  late String? _lecturerId = widget.existing?.lecturerId;

  @override
  void dispose() {
    _code.dispose();
    _title.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    context.read<AdminStore>().saveCourse(Course(
          id: widget.existing?.id ?? const Uuid().v4(),
          code: _code.text.trim().toUpperCase(),
          title: _title.text.trim(),
          level: _level,
          durationHours: _hours,
          lecturesPerWeek: _perWeek,
          lecturerId: _lecturerId,
        ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final lecturers = context.read<AdminStore>().lecturers;
    String? required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;
    return AlertDialog(
      backgroundColor: AppColors.panel,
      title: Text(widget.existing == null ? 'Add Course' : 'Edit Course'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _code,
                  decoration: const InputDecoration(labelText: 'Course code (e.g. CSC301)'),
                  validator: required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Course title'),
                  validator: required,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _level,
                  decoration: const InputDecoration(labelText: 'Level'),
                  items: [for (final l in kLevels) DropdownMenuItem(value: l, child: Text('$l'))],
                  onChanged: (v) => setState(() => _level = v ?? _level),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _hours,
                  decoration: const InputDecoration(labelText: 'Duration of each lecture'),
                  items: [for (final h in [1, 2, 3, 4]) DropdownMenuItem(value: h, child: Text('$h hr${h > 1 ? 's' : ''}'))],
                  onChanged: (v) => setState(() => _hours = v ?? _hours),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _perWeek,
                  decoration: const InputDecoration(labelText: 'Lectures per week (on different days)'),
                  items: [for (final n in [1, 2, 3]) DropdownMenuItem(value: n, child: Text('$n'))],
                  onChanged: (v) => setState(() => _perWeek = v ?? _perWeek),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: lecturers.any((l) => l.id == _lecturerId) ? _lecturerId : null,
                  decoration: const InputDecoration(labelText: 'Lecturer'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
                    for (final l in lecturers) DropdownMenuItem<String?>(value: l.id, child: Text(l.name)),
                  ],
                  onChanged: (v) => setState(() => _lecturerId = v),
                ),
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
