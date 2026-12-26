import 'package:flutter_test/flutter_test.dart';
import 'package:dept_timetable_admin/models/models.dart';
import 'package:dept_timetable_admin/services/exporter.dart';

void main() {
  const lec = Lecturer(id: 'l1', name: 'Dr. A, B', availability: Availability.workWeek);
  const ven = Venue(id: 'v1', name: 'LH 1', capacity: 50, availability: Availability.workWeek);
  const c1 = Course(id: 'c1', code: 'CSC101', title: 'Intro "CS"', level: 100, durationHours: 2, lecturerId: 'l1');
  const s1 = ScheduledSlot(id: 's1', courseId: 'c1', venueId: 'v1', day: 2, startMin: 540, durationMin: 120);

  TimetableExporter make(Set<String> clash) => TimetableExporter(
      slots: [s1], courses: [c1], lecturers: [lec], venues: [ven], clashing: clash);

  test('csv escapes commas and quotes and flags clashes', () {
    final lines = make({'s1'}).csv().split('\n');
    expect(lines[0].contains('Course Code'), isTrue);
    expect(lines[1], contains('Tuesday,09:00,11:00,CSC101,"Intro ""CS""",100,2,"Dr. A, B",LH 1,Clash'));
  });

  test('html has a section per level with lectures and the clash marker', () {
    final h = make({'s1'}).html(DateTime(2026, 12, 16));
    expect(h, contains('100 Level'));
    expect(h, contains('CSC101'));
    expect(h, contains('(cont.)'));
    expect(h, contains('Clash'));
    expect(h.contains('200 Level'), isFalse);
  });
}
