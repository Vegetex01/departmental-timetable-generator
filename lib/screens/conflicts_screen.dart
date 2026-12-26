import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'slot_dialog.dart';

class ConflictsScreen extends StatelessWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    final nav = context.read<NavController>();

    if (s.slots.isEmpty) {
      return PageScaffold(
        title: 'Conflict Report',
        subtitle: 'Lecturer, venue and same-level clashes',
        action: ColorButton(label: 'Generate Timetable', icon: Icons.play_arrow_rounded, color: AppColors.orange, onPressed: () => nav.go(Section.generate)),
        child: const EmptyState(icon: Icons.warning_amber_rounded, message: 'No timetable yet. Generate one to check it for conflicts.'),
      );
    }

    final conflicts = s.conflicts;
    return PageScaffold(
      title: 'Conflict Report',
      subtitle: 'Lecturer, venue and same-level clashes, and lectures outside availability',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (conflicts.isEmpty)
            panel(
              padding: const EdgeInsets.all(18),
              child: const Row(children: [
                Icon(Icons.check_circle_outline, color: AppColors.green),
                SizedBox(width: 12),
                Expanded(child: Text('No conflicts found in the current timetable.')),
              ]),
            )
          else
            AdminTable(
              columns: const ['Type', 'Detail', ''],
              rows: [
                for (final c in conflicts)
                  DataRow(cells: [
                    DataCell(Text(c.type.label, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600))),
                    DataCell(ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Text(c.message))),
                    DataCell(TextButton(
                      onPressed: () {
                        final id = c.slotIds.first;
                        final slot = s.slots.firstWhere((x) => x.id == id);
                        showSlotDialog(context, slot);
                      },
                      child: const Text('Adjust'),
                    )),
                  ]),
              ],
            ),
          if (s.unscheduled.isNotEmpty) ...[
            const SizedBox(height: 16),
            panel(
              padding: const EdgeInsets.all(18),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Courses that could not be placed', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    for (final u in s.unscheduled)
                      Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('• $u', style: const TextStyle(fontSize: 13))),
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
