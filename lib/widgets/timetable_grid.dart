import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Weekly grid (Mon-Fri, 08:00-18:00) with each lecture drawn as a block.
/// Lectures that overlap on the same day are shown side by side.
class TimetableGrid extends StatelessWidget {
  final List<ScheduledSlot> slots;
  final Map<String, Course> courses;
  final Map<String, Venue> venues;
  final Map<String, Lecturer> lecturers;
  final Set<String> clashing;
  final void Function(ScheduledSlot slot) onTap;

  const TimetableGrid({
    super.key,
    required this.slots,
    required this.courses,
    required this.venues,
    required this.lecturers,
    required this.clashing,
    required this.onTap,
  });

  static const double hourH = 60;
  static const double timeW = 56;
  static const int startHour = 8;
  static const int endHour = 18;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final dayW = math.max(150.0, (box.maxWidth - timeW - 2) / 5);
      final total = timeW + dayW * 5 + 20;
      return panel(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: total,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  Row(children: [
                    const SizedBox(width: timeW),
                    for (final d in kDayShort)
                      SizedBox(
                        width: dayW,
                        height: 32,
                        child: Center(child: Text(d, style: const TextStyle(fontWeight: FontWeight.w600))),
                      ),
                  ]),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: timeW,
                        child: Column(children: [
                          for (var h = startHour; h < endHour; h++)
                            SizedBox(
                              height: hourH,
                              child: Align(
                                alignment: Alignment.topLeft,
                                child: Text('${h.toString().padLeft(2, '0')}:00',
                                    style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                              ),
                            ),
                        ]),
                      ),
                      for (var day = 1; day <= 5; day++) _dayColumn(day, dayW),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _dayColumn(int day, double dayW) {
    final list = slots.where((s) => s.day == day).toList()
      ..sort((a, b) => a.startMin.compareTo(b.startMin));
    final laneEnds = <int>[];
    final lane = <String, int>{};
    for (final s in list) {
      var l = laneEnds.indexWhere((e) => e <= s.startMin);
      if (l == -1) {
        laneEnds.add(s.endMin);
        l = laneEnds.length - 1;
      } else {
        laneEnds[l] = s.endMin;
      }
      lane[s.id] = l;
    }
    final lanes = laneEnds.isEmpty ? 1 : laneEnds.length;
    final w = (dayW - 4) / lanes;

    return Container(
      width: dayW,
      height: (endHour - startHour) * hourH,
      decoration: const BoxDecoration(border: Border(left: BorderSide(color: AppColors.line))),
      child: Stack(
        children: [
          for (var i = 0; i < endHour - startHour; i++)
            Positioned(top: i * hourH, left: 0, right: 0, child: const Divider(height: 1)),
          for (final s in list)
            Positioned(
              top: (s.startMin - startHour * 60) / 60 * hourH,
              left: 2 + lane[s.id]! * w,
              width: w - 2,
              height: s.durationMin / 60 * hourH - 2,
              child: _Block(
                slot: s,
                course: courses[s.courseId],
                venue: venues[s.venueId],
                lecturer: lecturers[courses[s.courseId]?.lecturerId],
                clash: clashing.contains(s.id),
                onTap: () => onTap(s),
              ),
            ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  final ScheduledSlot slot;
  final Course? course;
  final Venue? venue;
  final Lecturer? lecturer;
  final bool clash;
  final VoidCallback onTap;

  const _Block({
    required this.slot,
    required this.course,
    required this.venue,
    required this.lecturer,
    required this.clash,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final level = course?.level ?? 100;
    return Material(
      color: levelBg(level),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: clash ? AppColors.danger : levelBorder(level), width: clash ? 2 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course?.code ?? '?', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                Text(venue?.name ?? '?', style: const TextStyle(fontSize: 11)),
                if (lecturer != null) Text(lecturer!.name, style: const TextStyle(fontSize: 11)),
                if (clash)
                  const Text('Clash', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.danger)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
