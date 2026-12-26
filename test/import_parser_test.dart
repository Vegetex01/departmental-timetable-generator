import 'package:flutter_test/flutter_test.dart';
import 'package:dept_timetable_admin/models/models.dart';
import 'package:dept_timetable_admin/services/import_parser.dart';

void main() {
  test('parses CSV with quoted commas', () {
    final t = ImportParser.parseCsv('name,days\n"Dr. A","Mon, Wed"\n');
    expect(t[1], ['Dr. A', 'Mon, Wed']);
  });

  test('parses days and times in common formats', () {
    final e = <String>[];
    expect(ImportParser.parseDays('Mon-Fri', e), [1, 2, 3, 4, 5]);
    expect(ImportParser.parseDays('Monday, wed and Fri', e), [1, 3, 5]);
    expect(ImportParser.parseDays('Mon to Wed', e), [1, 2, 3]);
    expect(e, isEmpty);
    expect(ImportParser.parseTime('08:00'), 480);
    expect(ImportParser.parseTime('4:30 PM'), 990);
    expect(ImportParser.parseTime('8am'), 480);
    expect(ImportParser.parseTime('0.375'), 540); // Excel time 09:00
    expect(ImportParser.parseTime('25:00'), isNull);
  });

  test('course import matches lecturers and flags bad rows', () {
    const lec = Lecturer(id: 'l1', name: 'Dr. Bello', availability: Availability.workWeek);
    final table = ImportParser.parseCsv(
      'Code,Title,Level,Duration\n'
      'csc 201,Data Structures,200L,3\n'
      'CSC999,Bad Level,900,2\n'
      'CSC301,Systems,300,2\n',
    );
    final withLecturer = ImportParser.parseCsv(
      'code,title,level,lecturer\n'
      'CSC201,Data Structures,200,dr. bello\n'
      'CSC202,Algorithms,200,Dr. Nobody\n',
    );
    final a = ImportParser.courses(table, [], [lec]);
    expect(a.items.length, 2);
    expect(a.errorCount, 1);
    final b = ImportParser.courses(withLecturer, [], [lec]);
    expect(b.items.first.lecturerId, 'l1');
    expect(b.rows[1].warnings, isNotEmpty);
    expect(b.items[1].lecturerId, isNull);
  });

  test('reports missing required columns', () {
    final p = ImportParser.venues(ImportParser.parseCsv('name\nLH 1\n'), []);
    expect(p.missingRequired, isTrue);
    expect(p.items, isEmpty);
  });

  test('lecturer import defaults availability and updates by name', () {
    const existing = Lecturer(id: 'l1', name: 'Dr. A', availability: Availability.workWeek);
    final p = ImportParser.lecturers(
        ImportParser.parseCsv('name,days,start,end\nDr. A,"Mon, Tue",9:00,15:00\nDr. B,,,\n'), [existing]);
    expect(p.items.length, 2);
    expect(p.items.first.id, 'l1');
    expect(p.items.first.availability.days, [1, 2]);
    expect(p.items.first.availability.startMin, 540);
    expect(p.items[1].availability.days.length, 5);
    expect(p.updateCount, 1);
  });

  test('course import reads lectures per week', () {
    final p = ImportParser.courses(
      ImportParser.parseCsv(
        'code,title,level,duration_hours,lectures_per_week\n'
        'CSC201,Data Structures,200,2,2\n'
        'CSC202,Algorithms,200,2,5\n'
        'CSC203,Compilers,200,2,\n',
      ),
      [],
      [],
    );
    expect(p.items.length, 2);
    expect(p.items.first.lecturesPerWeek, 2);
    expect(p.items[1].lecturesPerWeek, 1);
    expect(p.errorCount, 1);
  });
}
