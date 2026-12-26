import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'courses_screen.dart';
import 'lecturers_screen.dart';
import 'venues_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    final nav = context.read<NavController>();

    final stats = [
      _Stat('Total Courses', '${s.courses.length}', Icons.menu_book_rounded, AppColors.blue),
      _Stat('Total Lecturers', '${s.lecturers.length}', Icons.groups_rounded, AppColors.accent),
      _Stat('Lecture Venues', '${s.venues.length}', Icons.account_balance_rounded, AppColors.green),
      _Stat('Timetable Generated', s.slots.isEmpty ? '0' : '1', Icons.calendar_month_rounded, AppColors.orange),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Banner(),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 760;
            final cards = [for (final st in stats) _StatCard(st)];
            if (wide) {
              return Row(children: [
                for (var i = 0; i < cards.length; i++) ...[
                  Expanded(child: cards[i]),
                  if (i < cards.length - 1) const SizedBox(width: 14),
                ],
              ]);
            }
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final c in cards) SizedBox(width: (box.maxWidth - 12) / 2, child: c),
            ]);
          }),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final left = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                panel(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Quick Actions', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 12),
                      Wrap(spacing: 12, runSpacing: 12, children: [
                        ColorButton(label: 'Add Course', icon: Icons.add, color: AppColors.blue, onPressed: () => showCourseDialog(context)),
                        ColorButton(label: 'Add Lecturer', icon: Icons.groups_rounded, color: AppColors.accent, onPressed: () => showLecturerDialog(context)),
                        ColorButton(label: 'Add Venue', icon: Icons.account_balance_rounded, color: AppColors.green, onPressed: () => showVenueDialog(context)),
                        ColorButton(label: 'Generate Timetable', icon: Icons.play_arrow_rounded, color: AppColors.orange, onPressed: () => nav.go(Section.generate)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _PreviewPanel(store: s, onViewFull: () => nav.go(Section.viewTimetable), onSample: s.loadSampleData),
              ],
            );
            final activity = panel(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Recent Activity', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 8),
                    if (s.activity.isEmpty)
                      const Text('Nothing yet.', style: TextStyle(color: AppColors.muted)),
                    for (final a in s.activity.take(5))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.message, style: const TextStyle(fontSize: 13)),
                            Text(a.timeAgo, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
            if (!wide) {
              return Column(children: [left, const SizedBox(height: 16), activity]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 16),
                SizedBox(width: 280, child: activity),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF3B2BB5), Color(0xFF5B3FD6)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
            child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome, Admin!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text('Generate and manage departmental timetables with ease.'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _Stat(this.label, this.value, this.icon, this.color);
}

class _StatCard extends StatelessWidget {
  final _Stat stat;
  const _StatCard(this.stat);

  @override
  Widget build(BuildContext context) {
    return panel(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: stat.color, shape: BoxShape.circle),
            child: Icon(stat.icon, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stat.value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                Text(stat.label, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  final AdminStore store;
  final VoidCallback onViewFull;
  final VoidCallback onSample;

  const _PreviewPanel({required this.store, required this.onViewFull, required this.onSample});

  @override
  Widget build(BuildContext context) {
    final rows = [...store.slots]
      ..sort((a, b) => a.day != b.day ? a.day.compareTo(b.day) : a.startMin.compareTo(b.startMin));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Timetable Preview', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            if (rows.isNotEmpty) TextButton(onPressed: onViewFull, child: const Text('View Full Timetable')),
          ],
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          panel(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('No timetable generated yet. Add courses, lecturers and venues, then generate one.',
                      style: TextStyle(color: AppColors.muted)),
                  if (store.isEmpty)
                    TextButton(onPressed: onSample, child: const Text('Load sample data to try the screens')),
                ],
              ),
            ),
          )
        else
          AdminTable(
            columns: const ['Day', 'Time', 'Course Code', 'Course Title', 'Lecturer', 'Venue'],
            rows: [
              for (final r in rows.take(5))
                DataRow(cells: [
                  DataCell(Text(kDayShort[r.day - 1])),
                  DataCell(Text('${fmtMin(r.startMin)} – ${fmtMin(r.endMin)}')),
                  DataCell(Text(store.courseById(r.courseId)?.code ?? '?')),
                  DataCell(Text(store.courseById(r.courseId)?.title ?? '?')),
                  DataCell(Text(store.lecturerName(store.courseById(r.courseId)?.lecturerId))),
                  DataCell(Text(store.venueById(r.venueId)?.name ?? '?')),
                ]),
            ],
          ),
      ],
    );
  }
}
