import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../services/exporter.dart';
import '../services/web_files.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/timetable_grid.dart';
import 'slot_dialog.dart';

class ViewTimetableScreen extends StatefulWidget {
  const ViewTimetableScreen({super.key});

  @override
  State<ViewTimetableScreen> createState() => _ViewTimetableScreenState();
}

class _ViewTimetableScreenState extends State<ViewTimetableScreen> {
  int? _level; // null = all levels

  TimetableExporter _exporter(AdminStore s) => TimetableExporter(
        slots: s.slots,
        courses: s.courses,
        lecturers: s.lecturers,
        venues: s.venues,
        clashing: {for (final c in s.conflicts) ...c.slotIds},
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    final nav = context.read<NavController>();

    if (s.slots.isEmpty) {
      return PageScaffold(
        title: 'View Timetable',
        subtitle: 'Review and adjust the generated timetable',
        action: ColorButton(label: 'Generate Timetable', icon: Icons.play_arrow_rounded, color: AppColors.orange, onPressed: () => nav.go(Section.generate)),
        child: const EmptyState(icon: Icons.calendar_month_outlined, message: 'No timetable yet. Generate one first.'),
      );
    }

    final courses = {for (final c in s.courses) c.id: c};
    final visible = s.slots.where((x) => _level == null || courses[x.courseId]?.level == _level).toList();
    final conflicts = s.conflicts;
    final clashing = {for (final c in conflicts) ...c.slotIds};

    return PageScaffold(
      title: 'View Timetable',
      subtitle: 'Tap a lecture to move it to another day, time or venue',
      action: Wrap(spacing: 10, runSpacing: 10, children: [
        OutlinedButton.icon(
          onPressed: () => downloadTextFile('timetable.csv', _exporter(s).csv()),
          icon: const Icon(Icons.table_chart_outlined, size: 18),
          label: const Text('Export CSV'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        ColorButton(
          label: 'Print / Save as PDF',
          icon: Icons.print_outlined,
          color: AppColors.blue,
          onPressed: () => openPrintPreview(_exporter(s).html(DateTime.now())),
        ),
        ColorButton(
          label: conflicts.isEmpty ? 'No conflicts' : 'View ${conflicts.length} conflict(s)',
          icon: Icons.warning_amber_rounded,
          color: conflicts.isEmpty ? AppColors.green : AppColors.orange,
          onPressed: () => nav.go(Section.conflicts),
        ),
      ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('All levels'), selected: _level == null, onSelected: (_) => setState(() => _level = null)),
            for (final l in kLevels)
              ChoiceChip(label: Text('$l level'), selected: _level == l, onSelected: (_) => setState(() => _level = l)),
          ]),
          const SizedBox(height: 14),
          TimetableGrid(
            slots: visible,
            courses: courses,
            venues: {for (final v in s.venues) v.id: v},
            lecturers: {for (final l in s.lecturers) l.id: l},
            clashing: clashing,
            onTap: (slot) => showSlotDialog(context, slot),
          ),
        ],
      ),
    );
  }
}
