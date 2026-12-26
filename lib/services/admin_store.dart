import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import 'scheduler.dart';

/// Courses, lecturers, venues, the timetable and the activity log, kept in
/// Cloud Firestore. Data is only read while an administrator is signed in, and
/// the Firestore security rules (see firestore.rules) decide who may access it.
///
/// Changes are applied to the screen straight away, then written to the cloud.
class AdminStore extends ChangeNotifier {
  AdminStore() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onUser);
  }

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  StreamSubscription<User?>? _authSub;
  final List<StreamSubscription<dynamic>> _subs = [];

  List<Course> courses = [];
  List<Lecturer> lecturers = [];
  List<Venue> venues = [];
  List<ActivityItem> activity = [];
  List<ScheduledSlot> slots = [];
  List<String> unscheduled = [];
  DateTime? generatedAt;

  /// True when the signed-in account is not allowed to read the data.
  bool accessDenied = false;

  /// Last problem talking to the cloud (shown as a banner), or null.
  String? error;

  @override
  void dispose() {
    _stop();
    _authSub?.cancel();
    super.dispose();
  }

  // ---------- connection ----------

  void _onUser(User? user) {
    _stop();
    courses = [];
    lecturers = [];
    venues = [];
    activity = [];
    slots = [];
    unscheduled = [];
    generatedAt = null;
    accessDenied = false;
    error = null;
    if (user != null) _start();
    notifyListeners();
  }

  void _stop() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  void _onError(Object e) {
    if (e is FirebaseException && e.code == 'permission-denied') {
      accessDenied = true;
    } else {
      error = 'Could not load data: ${_friendly(e)}';
    }
    notifyListeners();
  }

  String _friendly(Object e) {
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') return 'permission denied (is this the administrator account?)';
      if (e.code == 'unavailable') return 'no connection to the server';
      return e.message ?? e.code;
    }
    return e.toString();
  }

  void dismissError() {
    error = null;
    notifyListeners();
  }

  void _start() {
    _subs.addAll([
      _db.collection('courses').snapshots().listen((q) {
        courses = q.docs.map((d) => Course.fromJson(d.data())).toList()
          ..sort((a, b) => a.code.compareTo(b.code));
        notifyListeners();
      }, onError: _onError),
      _db.collection('lecturers').snapshots().listen((q) {
        lecturers = q.docs.map((d) => Lecturer.fromJson(d.data())).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        notifyListeners();
      }, onError: _onError),
      _db.collection('venues').snapshots().listen((q) {
        venues = q.docs.map((d) => Venue.fromJson(d.data())).toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        notifyListeners();
      }, onError: _onError),
      _db.collection('activity').orderBy('time', descending: true).limit(8).snapshots().listen((q) {
        activity = q.docs.map((d) {
          final m = d.data();
          return ActivityItem(DateTime.parse(m['time'] as String), m['message'] as String);
        }).toList();
        notifyListeners();
      }, onError: _onError),
      _db.collection('timetable').doc('current').snapshots().listen((d) {
        final m = d.data();
        if (m == null) {
          slots = [];
          unscheduled = [];
          generatedAt = null;
        } else {
          slots = (m['slots'] as List)
              .map((e) => ScheduledSlot.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
          unscheduled = (m['unscheduled'] as List).cast<String>();
          final g = m['generatedAt'] as String?;
          generatedAt = g == null ? null : DateTime.parse(g);
        }
        notifyListeners();
      }, onError: _onError),
    ]);
  }

  // ---------- lookups ----------

  bool get isEmpty => courses.isEmpty && lecturers.isEmpty && venues.isEmpty;

  String lecturerName(String? id) {
    for (final l in lecturers) {
      if (l.id == id) return l.name;
    }
    return 'Unassigned';
  }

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

  // ---------- writing helpers ----------

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      error = 'Could not save to the cloud: ${_friendly(e)}';
      notifyListeners();
    }
  }

  Future<void> _log(String message) async {
    final now = DateTime.now();
    activity = [ActivityItem(now, message), ...activity].take(8).toList();
    notifyListeners();
    await _db.collection('activity').add({'time': now.toIso8601String(), 'message': message});
  }

  Future<void> _saveTimetable() => _db.collection('timetable').doc('current').set({
        'slots': slots.map((e) => e.toJson()).toList(),
        'unscheduled': unscheduled,
        'generatedAt': generatedAt?.toIso8601String(),
      });

  Future<void> _setMany(String collection, Map<String, Map<String, dynamic>> docs) async {
    final entries = docs.entries.toList();
    for (var i = 0; i < entries.length; i += 400) {
      final batch = _db.batch();
      for (final e in entries.skip(i).take(400)) {
        batch.set(_db.collection(collection).doc(e.key), e.value);
      }
      await batch.commit();
    }
  }

  Future<void> _deleteAll(String collection) async {
    final snap = await _db.collection(collection).get();
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in snap.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  /// Drops lectures whose course or venue no longer exists.
  Future<void> _pruneSlots() async {
    final kept = slots
        .where((s) => courses.any((c) => c.id == s.courseId) && venues.any((v) => v.id == s.venueId))
        .toList();
    if (kept.length != slots.length) {
      slots = kept;
      notifyListeners();
      await _saveTimetable();
    }
  }

  // ---------- courses ----------

  void _mergeCourses(List<Course> list) {
    final ids = list.map((c) => c.id).toSet();
    courses = [...courses.where((c) => !ids.contains(c.id)), ...list]
      ..sort((a, b) => a.code.compareTo(b.code));
    notifyListeners();
  }

  Future<void> saveCourse(Course c) => _run(() async {
        final isNew = !courses.any((x) => x.id == c.id);
        _mergeCourses([c]);
        await _db.collection('courses').doc(c.id).set(c.toJson());
        await _log('Course ${isNew ? 'added' : 'updated'}: ${c.code}');
      });

  Future<void> deleteCourse(String id) => _run(() async {
        final code = courseById(id)?.code ?? 'course';
        courses = courses.where((c) => c.id != id).toList();
        notifyListeners();
        await _db.collection('courses').doc(id).delete();
        await _pruneSlots();
        await _log('Course removed: $code');
      });

  Future<void> importCourses(List<Course> list) => _run(() async {
        _mergeCourses(list);
        await _setMany('courses', {for (final c in list) c.id: c.toJson()});
        await _log('Imported ${list.length} courses from a spreadsheet');
      });

  // ---------- lecturers ----------

  void _mergeLecturers(List<Lecturer> list) {
    final ids = list.map((l) => l.id).toSet();
    lecturers = [...lecturers.where((l) => !ids.contains(l.id)), ...list]
      ..sort((a, b) => a.name.compareTo(b.name));
    notifyListeners();
  }

  Future<void> saveLecturer(Lecturer l) => _run(() async {
        final isNew = !lecturers.any((x) => x.id == l.id);
        _mergeLecturers([l]);
        await _db.collection('lecturers').doc(l.id).set(l.toJson());
        await _log('Lecturer ${isNew ? 'added' : 'updated'}: ${l.name}');
      });

  Future<void> deleteLecturer(String id) => _run(() async {
        final name = lecturerName(id);
        final affected = courses.where((c) => c.lecturerId == id).map((c) => c.withoutLecturer()).toList();
        lecturers = lecturers.where((l) => l.id != id).toList();
        _mergeCourses(affected);
        await _db.collection('lecturers').doc(id).delete();
        if (affected.isNotEmpty) {
          await _setMany('courses', {for (final c in affected) c.id: c.toJson()});
        }
        await _log('Lecturer removed: $name');
      });

  Future<void> importLecturers(List<Lecturer> list) => _run(() async {
        _mergeLecturers(list);
        await _setMany('lecturers', {for (final l in list) l.id: l.toJson()});
        await _log('Imported ${list.length} lecturers from a spreadsheet');
      });

  // ---------- venues ----------

  void _mergeVenues(List<Venue> list) {
    final ids = list.map((v) => v.id).toSet();
    venues = [...venues.where((v) => !ids.contains(v.id)), ...list]
      ..sort((a, b) => a.name.compareTo(b.name));
    notifyListeners();
  }

  Future<void> saveVenue(Venue v) => _run(() async {
        final isNew = !venues.any((x) => x.id == v.id);
        _mergeVenues([v]);
        await _db.collection('venues').doc(v.id).set(v.toJson());
        await _log('Venue ${isNew ? 'added' : 'updated'}: ${v.name}');
      });

  Future<void> deleteVenue(String id) => _run(() async {
        final name = venueById(id)?.name ?? 'venue';
        venues = venues.where((v) => v.id != id).toList();
        notifyListeners();
        await _db.collection('venues').doc(id).delete();
        await _pruneSlots();
        await _log('Venue removed: $name');
      });

  Future<void> importVenues(List<Venue> list) => _run(() async {
        _mergeVenues(list);
        await _setMany('venues', {for (final v in list) v.id: v.toJson()});
        await _log('Imported ${list.length} venues from a spreadsheet');
      });

  // ---------- timetable ----------

  Future<GenerationResult> generateTimetable() async {
    final r = Scheduler(courses, lecturers, venues).run();
    slots = r.slots;
    unscheduled = r.unscheduled;
    generatedAt = DateTime.now();
    notifyListeners();
    await _run(() async {
      await _saveTimetable();
      await _log('Timetable generated: ${r.slots.length} lectures placed'
          '${r.unscheduled.isEmpty ? '' : ', ${r.unscheduled.length} not placed'}');
    });
    return r;
  }

  Future<void> updateSlot(ScheduledSlot next) => _run(() async {
        slots = [for (final s in slots) s.id == next.id ? next : s];
        notifyListeners();
        await _saveTimetable();
        await _log('Timetable adjusted: ${courseById(next.courseId)?.code ?? 'course'}');
      });

  Future<void> clearTimetable() => _run(() async {
        slots = [];
        unscheduled = [];
        generatedAt = null;
        notifyListeners();
        await _db.collection('timetable').doc('current').delete();
        await _log('Timetable cleared');
      });

  /// Deletes every course, lecturer, venue, the timetable and the activity log.
  Future<void> wipeAll() => _run(() async {
        courses = [];
        lecturers = [];
        venues = [];
        slots = [];
        unscheduled = [];
        generatedAt = null;
        activity = [];
        notifyListeners();
        await _deleteAll('courses');
        await _deleteAll('lecturers');
        await _deleteAll('venues');
        await _deleteAll('activity');
        await _db.collection('timetable').doc('current').delete();
      });

  /// Loads a small set of made-up records so the screens can be tried out.
  Future<void> loadSampleData() => _run(() async {
        const uuid = Uuid();
        final lecs = <String, Lecturer>{
          'Dr. Adekunle': Lecturer(id: uuid.v4(), name: 'Dr. Adekunle', availability: const Availability(days: [1, 3], startMin: 480, endMin: 960)),
          'Dr. Bello': Lecturer(id: uuid.v4(), name: 'Dr. Bello', availability: const Availability(days: [1, 2, 4], startMin: 540, endMin: 900)),
          'Dr. Okafor': Lecturer(id: uuid.v4(), name: 'Dr. Okafor', availability: const Availability(days: [2, 5], startMin: 480, endMin: 840)),
        };
        final rows = [
          ['CSC101', 'Introduction to CS', 100, 2, 'Dr. Adekunle'],
          ['CSC201', 'Data Structures', 200, 2, 'Dr. Bello', 2],
          ['CSC307', 'Web App Development', 300, 3, 'Dr. Okafor'],
        ];
        final cs = [
          for (final r in rows)
            Course(
              id: uuid.v4(),
              code: r[0] as String,
              title: r[1] as String,
              level: r[2] as int,
              durationHours: r[3] as int,
              lecturesPerWeek: r.length > 5 ? r[5] as int : 1,
              lecturerId: lecs[r[4]]!.id,
            ),
        ];
        final vs = [
          for (final n in [['LH 1', 300], ['LH 2', 200], ['LAB 1', 60]])
            Venue(id: uuid.v4(), name: n[0] as String, capacity: n[1] as int, availability: Availability.workWeek),
        ];
        _mergeLecturers(lecs.values.toList());
        _mergeCourses(cs);
        _mergeVenues(vs);
        await _setMany('lecturers', {for (final l in lecs.values) l.id: l.toJson()});
        await _setMany('courses', {for (final c in cs) c.id: c.toJson()});
        await _setMany('venues', {for (final v in vs) v.id: v.toJson()});
        await _log('Sample data loaded');
      });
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
