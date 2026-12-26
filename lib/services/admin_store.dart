import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'scheduler.dart';

/// Holds courses, lecturers, venues and an activity log. Persisted locally
/// with Hive (each record stored as a JSON string), which works on Android,
/// Windows and web. The department database can replace this later without
/// touching the UI.
class AdminStore extends ChangeNotifier {
  AdminStore._(this._courseBox, this._lecturerBox, this._venueBox, this._activityBox, this._timetableBox);

  final Box<String> _courseBox;
  final Box<String> _lecturerBox;
  final Box<String> _venueBox;
  final Box<String> _activityBox;
  final Box<String> _timetableBox;

  List<Course> courses = [];
  List<Lecturer> lecturers = [];
  List<Venue> venues = [];
  List<ActivityItem> activity = [];
  List<ScheduledSlot> slots = [];
  List<String> unscheduled = [];
  DateTime? generatedAt;

  static Future<AdminStore> open() async {
    // Web only for now: Hive stores data in the browser (IndexedDB) and needs
    // no init. For Android/Windows later, add hive_flutter and Hive.initFlutter().
    final s = AdminStore._(
      await Hive.openBox<String>('courses'),
      await Hive.openBox<String>('lecturers'),
      await Hive.openBox<String>('venues'),
      await Hive.openBox<String>('activity'),
      await Hive.openBox<String>('timetable'),
    );
    s._reload();
    return s;
  }

  bool get isEmpty => courses.isEmpty && lecturers.isEmpty && venues.isEmpty;

  String lecturerName(String? id) {
    for (final l in lecturers) {
      if (l.id == id) return l.name;
    }
    return 'Unassigned';
  }

  void _reload() {
    Map<String, dynamic> m(String s) => jsonDecode(s) as Map<String, dynamic>;
    courses = _courseBox.values.map((s) => Course.fromJson(m(s))).toList()
      ..sort((a, b) => a.code.compareTo(b.code));
    lecturers = _lecturerBox.values.map((s) => Lecturer.fromJson(m(s))).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    venues = _venueBox.values.map((s) => Venue.fromJson(m(s))).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    activity = _activityBox.values.map(ActivityItem.parse).toList().reversed.take(8).toList();
    _loadTimetable();
  }

  Future<void> _log(String message) =>
      _activityBox.add('${DateTime.now().toIso8601String()}|$message');

  Future<void> _done() async {
    _reload();
    // Drop lectures whose course or venue no longer exists.
    final kept = slots
        .where((s) => courses.any((c) => c.id == s.courseId) && venues.any((v) => v.id == s.venueId))
        .toList();
    if (kept.length != slots.length) {
      slots = kept;
      await _saveTimetable();
    }
    notifyListeners();
  }

  void _loadTimetable() {
    final raw = _timetableBox.get('current');
    if (raw == null) {
      slots = [];
      unscheduled = [];
      generatedAt = null;
      return;
    }
    final m = jsonDecode(raw) as Map<String, dynamic>;
    slots = (m['slots'] as List).map((e) => ScheduledSlot.fromJson(e as Map<String, dynamic>)).toList();
    unscheduled = (m['unscheduled'] as List).cast<String>();
    generatedAt = m['generatedAt'] == null ? null : DateTime.parse(m['generatedAt'] as String);
  }

  Future<void> _saveTimetable() => _timetableBox.put(
        'current',
        jsonEncode({
          'slots': slots.map((e) => e.toJson()).toList(),
          'unscheduled': unscheduled,
          'generatedAt': generatedAt?.toIso8601String(),
        }),
      );

  Course? courseById(String id) {
    for (final c in courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  Venue? venueById(String id) {
    for (final v in venues) {
      if (v.id == id) return v;
    }
    return null;
  }

  List<Conflict> get conflicts => ConflictChecker.check(
      slots: slots, courses: courses, lecturers: lecturers, venues: venues);

  Future<GenerationResult> generateTimetable() async {
    final r = Scheduler(courses, lecturers, venues).run();
    slots = r.slots;
    unscheduled = r.unscheduled;
    generatedAt = DateTime.now();
    await _saveTimetable();
    await _log('Timetable generated: ${r.slots.length} lectures placed'
        '${r.unscheduled.isEmpty ? '' : ', ${r.unscheduled.length} not placed'}');
    await _done();
    return r;
  }

  Future<void> updateSlot(ScheduledSlot next) async {
    slots = [for (final s in slots) s.id == next.id ? next : s];
    await _saveTimetable();
    await _log('Timetable adjusted: ${courseById(next.courseId)?.code ?? 'course'}');
    await _done();
  }

  Future<void> clearTimetable() async {
    slots = [];
    unscheduled = [];
    generatedAt = null;
    await _timetableBox.delete('current');
    await _log('Timetable cleared');
    await _done();
  }

  Future<void> saveCourse(Course c) async {
    final isNew = !_courseBox.containsKey(c.id);
    await _courseBox.put(c.id, jsonEncode(c.toJson()));
    await _log('Course ${isNew ? 'added' : 'updated'}: ${c.code}');
    await _done();
  }

  Future<void> deleteCourse(String id) async {
    final code = courses.firstWhere((c) => c.id == id).code;
    await _courseBox.delete(id);
    await _log('Course removed: $code');
    await _done();
  }

  Future<void> saveLecturer(Lecturer l) async {
    final isNew = !_lecturerBox.containsKey(l.id);
    await _lecturerBox.put(l.id, jsonEncode(l.toJson()));
    await _log('Lecturer ${isNew ? 'added' : 'updated'}: ${l.name}');
    await _done();
  }

  Future<void> deleteLecturer(String id) async {
    final name = lecturerName(id);
    await _lecturerBox.delete(id);
    for (final c in courses.where((c) => c.lecturerId == id)) {
      await _courseBox.put(c.id, jsonEncode(c.withoutLecturer().toJson()));
    }
    await _log('Lecturer removed: $name');
    await _done();
  }

  Future<void> saveVenue(Venue v) async {
    final isNew = !_venueBox.containsKey(v.id);
    await _venueBox.put(v.id, jsonEncode(v.toJson()));
    await _log('Venue ${isNew ? 'added' : 'updated'}: ${v.name}');
    await _done();
  }

  Future<void> deleteVenue(String id) async {
    final name = venues.firstWhere((v) => v.id == id).name;
    await _venueBox.delete(id);
    await _log('Venue removed: $name');
    await _done();
  }

  Future<void> importCourses(List<Course> list) async {
    for (final c in list) {
      await _courseBox.put(c.id, jsonEncode(c.toJson()));
    }
    await _log('Imported ${list.length} courses from a spreadsheet');
    await _done();
  }

  Future<void> importLecturers(List<Lecturer> list) async {
    for (final l in list) {
      await _lecturerBox.put(l.id, jsonEncode(l.toJson()));
    }
    await _log('Imported ${list.length} lecturers from a spreadsheet');
    await _done();
  }

  Future<void> importVenues(List<Venue> list) async {
    for (final v in list) {
      await _venueBox.put(v.id, jsonEncode(v.toJson()));
    }
    await _log('Imported ${list.length} venues from a spreadsheet');
    await _done();
  }

  /// Loads a small set of made-up records so the screens can be tried out.
  Future<void> loadSampleData() async {
    const uuid = Uuid();
    final lecs = <String, Lecturer>{
      'Dr. Adekunle': Lecturer(id: uuid.v4(), name: 'Dr. Adekunle', availability: const Availability(days: [1, 3], startMin: 480, endMin: 960)),
      'Dr. Bello': Lecturer(id: uuid.v4(), name: 'Dr. Bello', availability: const Availability(days: [1, 2, 4], startMin: 540, endMin: 900)),
      'Dr. Okafor': Lecturer(id: uuid.v4(), name: 'Dr. Okafor', availability: const Availability(days: [2, 5], startMin: 480, endMin: 840)),
    };
    for (final l in lecs.values) {
      await _lecturerBox.put(l.id, jsonEncode(l.toJson()));
    }
    final rows = [
      ['CSC101', 'Introduction to CS', 100, 2, 'Dr. Adekunle'],
      ['CSC201', 'Data Structures', 200, 2, 'Dr. Bello', 2],
      ['CSC307', 'Web App Development', 300, 3, 'Dr. Okafor'],
    ];
    for (final r in rows) {
      final c = Course(
        id: uuid.v4(),
        code: r[0] as String,
        title: r[1] as String,
        level: r[2] as int,
        durationHours: r[3] as int,
        lecturesPerWeek: r.length > 5 ? r[5] as int : 1,
        lecturerId: lecs[r[4]]!.id,
      );
      await _courseBox.put(c.id, jsonEncode(c.toJson()));
    }
    for (final n in [['LH 1', 300], ['LH 2', 200], ['LAB 1', 60]]) {
      final v = Venue(id: uuid.v4(), name: n[0] as String, capacity: n[1] as int, availability: Availability.workWeek);
      await _venueBox.put(v.id, jsonEncode(v.toJson()));
    }
    await _log('Sample data loaded');
    await _done();
  }
}

class NavController extends ChangeNotifier {
  Section current = Section.dashboard;
  void go(Section s) {
    current = s;
    notifyListeners();
  }
}

enum Section {
  dashboard('Dashboard'),
  courses('Manage Courses'),
  lecturers('Manage Lecturers'),
  venues('Manage Venues'),
  upload('Upload Data'),
  generate('Generate Timetable'),
  viewTimetable('View Timetable'),
  conflicts('Conflict Report'),
  settings('Settings');

  const Section(this.label);
  final String label;
}
