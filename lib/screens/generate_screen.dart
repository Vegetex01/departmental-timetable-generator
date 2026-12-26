import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class GenerateScreen extends StatelessWidget {
  const GenerateScreen({super.key});

  Future<void> _run(BuildContext context, AdminStore store) async {
    if (store.slots.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.panel,
          title: const Text('Replace current timetable?'),
          content: const Text('Generating again replaces the current timetable, including any manual adjustments.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Replace')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final r = await store.generateTimetable();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(r.complete
          ? 'Timetable generated: all ${r.slots.length} courses placed.'
          : '${r.slots.length} courses placed, ${r.unscheduled.length} could not be placed.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    final nav = context.read<NavController>();
    final noLecturer = s.courses.where((c) => c.lecturerId == null).length;
    final ready = s.courses.isNotEmpty && s.venues.isNotEmpty;
    final t = s.generatedAt;

    return PageScaffold(
      title: 'Generate Timetable',
      subtitle: 'Build the combined timetable for all four levels',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          panel(
            padding: const EdgeInsets.all(18),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Inputs', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 8),
                  Text('${s.courses.length} courses · ${s.lecturers.length} lecturers · ${s.venues.length} venues',
                      style: const TextStyle(color: AppColors.muted)),
                  if (noLecturer > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('$noLecturer course(s) have no lecturer assigned, so lecturer clashes cannot be checked for them.',
                          style: const TextStyle(color: AppColors.muted)),
                    ),
                  const SizedBox(height: 6),
                  const Text(
                    'Each course gets its weekly lectures (on different days) between 08:00 and 18:00, Mon–Fri, fitting the lecturer and venue availability, '
                    'and not overlapping another lecturer, venue or same-level course.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 16),
                  if (!ready)
                    const Text('Add at least one course and one venue first.', style: TextStyle(color: AppColors.danger))
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ColorButton(
                        label: s.slots.isEmpty ? 'Generate Timetable' : 'Generate Again',
                        icon: Icons.play_arrow_rounded,
                        color: AppColors.orange,
                        onPressed: () => _run(context, s),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (t != null) ...[
            const SizedBox(height: 16),
            panel(
              padding: const EdgeInsets.all(18),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Latest result', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text(
                      '${s.slots.length} lectures placed · ${s.conflicts.length} conflict(s) · generated ${t.day}/${t.month}/${t.year} ${fmtMin(t.hour * 60 + t.minute)}',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    if (s.unscheduled.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Could not be placed', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.danger)),
                      const SizedBox(height: 4),
                      for (final u in s.unscheduled)
                        Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('• $u', style: const TextStyle(fontSize: 13))),
                    ],
                    const SizedBox(height: 16),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      ColorButton(label: 'View Timetable', icon: Icons.calendar_month_outlined, color: AppColors.accent, onPressed: () => nav.go(Section.viewTimetable)),
                      ColorButton(label: 'Conflict Report', icon: Icons.warning_amber_rounded, color: AppColors.blue, onPressed: () => nav.go(Section.conflicts)),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
