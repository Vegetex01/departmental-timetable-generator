import 'package:flutter_test/flutter_test.dart';
import 'package:dept_timetable_admin/models/models.dart';
import 'package:dept_timetable_admin/services/scheduler.dart';

void main() {
  const full = Availability.workWeek;
  final lecs = [
    const Lecturer(id: 'l1', name: 'Dr A', availability: full),
    const Lecturer(id: 'l2', name: 'Dr B', availability: full),
  ];
  final venues = [const Venue(id: 'v1', name: 'LH 1', capacity: 100, availability: full)];
  Course course(String id, int level, int hours, String? lec) => Course(
      id: id, code: id.toUpperCase(), title: id, level: level, durationHours: hours, lecturerId: lec);

  test('generated timetable has no conflicts', () {
    final courses = [
      course('c1', 100, 2, 'l1'),
      course('c2', 100, 3, 'l2'),
      course('c3', 200, 2, 'l1'),
      course('c4', 300, 1, null),
    ];
    final r = Scheduler(courses, lecs, venues).run();
    expect(r.complete, isTrue);
    expect(r.slots.length, 4);
    final conflicts = ConflictChecker.check(
        slots: r.slots, courses: courses, lecturers: lecs, venues: venues);
    expect(conflicts, isEmpty);
  });

  test('detects lecturer, venue and same-level clashes', () {
    final courses = [course('c1', 100, 2, 'l1'), course('c2', 100, 2, 'l1')];
    final slots = [
      const ScheduledSlot(id: 's1', courseId: 'c1', venueId: 'v1', day: 1, startMin: 480, durationMin: 120),
      const ScheduledSlot(id: 's2', courseId: 'c2', venueId: 'v1', day: 1, startMin: 540, durationMin: 120),
    ];
    final types = ConflictChecker.check(
            slots: slots, courses: courses, lecturers: lecs, venues: venues)
        .map((c) => c.type)
        .toSet();
    expect(types, {ConflictType.lecturer, ConflictType.venue, ConflictType.sameLevel});
  });

  test('reports a course that cannot fit availability', () {
    final tight = [
      const Lecturer(id: 'l1', name: 'Dr A', availability: Availability(days: [1], startMin: 480, endMin: 540)),
    ];
    final courses = [course('c1', 100, 2, 'l1')];
    final r = Scheduler(courses, tight, venues).run();
    expect(r.slots, isEmpty);
    expect(r.unscheduled.length, 1);
  });

  test('places several lectures of one course on different days', () {
    final courses = [
      Course(id: 'c1', code: 'C1', title: 'x', level: 100, durationHours: 1, lecturesPerWeek: 3, lecturerId: 'l1'),
    ];
    final r = Scheduler(courses, lecs, venues).run();
    expect(r.complete, isTrue);
    expect(r.slots.length, 3);
    expect(r.slots.map((s) => s.day).toSet().length, 3);
    expect(r.slots.map((s) => s.id).toSet().length, 3);
  });

  test('reports partial placement when there are not enough free days', () {
    final tight = [
      const Lecturer(id: 'l1', name: 'Dr A', availability: Availability(days: [1, 2], startMin: 480, endMin: 1080)),
    ];
    final courses = [
      Course(id: 'c1', code: 'C1', title: 'x', level: 100, durationHours: 1, lecturesPerWeek: 3, lecturerId: 'l1'),
    ];
    final r = Scheduler(courses, tight, venues).run();
    expect(r.slots.length, 2);
    expect(r.unscheduled.single, contains('only 2 of 3'));
  });
}
