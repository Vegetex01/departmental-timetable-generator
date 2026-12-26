import '../models/models.dart';

/// Lectures may start on the hour between these times (minutes since midnight).
const int kDayStartMin = 8 * 60;
const int kDayEndMin = 18 * 60;

/// Backtracking stops after this many steps and falls back to a greedy pass.
const int kNodeLimit = 4000;

bool _overlaps(int aS, int aE, int bS, int bE) => aS < bE && bS < aE;

class GenerationResult {
  final List<ScheduledSlot> slots;
  final List<String> unscheduled;
  const GenerationResult(this.slots, this.unscheduled);
  bool get complete => unscheduled.isEmpty;
}

class _Cand {
  final int day;
  final int start;
  final String venueId;
  const _Cand(this.day, this.start, this.venueId);
}

class _Iv {
  final int s;
  final int e;
  const _Iv(this.s, this.e);
}

/// One weekly lecture of a course (a course with 2 lectures per week becomes
/// two units).
class _Unit {
  final Course course;
  final int index;
  const _Unit(this.course, this.index);
}

/// Constraint-based timetable generator.
///
/// A course with N lectures per week is placed as N lectures, each on a
/// different day. A placement is allowed only when:
///  - the lecturer (if assigned) is available for the whole lecture and is
///    not teaching another course at that time,
///  - the venue is available for the whole lecture and is not booked,
///  - no other course of the same level overlaps it,
///  - the same course has no other lecture on that day.
/// Lectures with the fewest options are placed first, using backtracking. If
/// no complete solution is found, a greedy pass places what it can and
/// reports the rest as unscheduled.
class Scheduler {
  Scheduler(this.courses, this.lecturers, this.venues);

  final List<Course> courses;
  final List<Lecturer> lecturers;
  final List<Venue> venues;
  final Map<String, List<_Iv>> _busy = {};
  final Map<String, List<int>> _courseDays = {};

  Lecturer? _lecturerOf(Course c) {
    for (final l in lecturers) {
      if (l.id == c.lecturerId) return l;
    }
    return null;
  }

  static bool _fits(Availability a, int day, int s, int e) =>
      a.days.contains(day) && s >= a.startMin && e <= a.endMin;

  List<_Cand> _candidates(Course c) {
    final lec = _lecturerOf(c);
    final out = <_Cand>[];
    final dur = c.durationHours * 60;
    for (var day = 1; day <= 5; day++) {
      for (var s = kDayStartMin; s + dur <= kDayEndMin; s += 60) {
        final e = s + dur;
        if (lec != null && !_fits(lec.availability, day, s, e)) continue;
        for (final v in venues) {
          if (_fits(v.availability, day, s, e)) out.add(_Cand(day, s, v.id));
        }
      }
    }
    return out;
  }

  List<String> _keys(Course c, _Cand k) => [
        if (c.lecturerId != null) 'L${c.lecturerId}|${k.day}',
        'V${k.venueId}|${k.day}',
        'S${c.level}|${k.day}',
      ];

  bool _canPlace(Course c, _Cand k) {
    if ((_courseDays[c.id] ?? <int>[]).contains(k.day)) return false;
    final s = k.start;
    final e = s + c.durationHours * 60;
    for (final key in _keys(c, k)) {
      for (final i in _busy[key] ?? <_Iv>[]) {
        if (_overlaps(s, e, i.s, i.e)) return false;
      }
    }
    return true;
  }

  void _place(Course c, _Cand k) {
    final iv = _Iv(k.start, k.start + c.durationHours * 60);
    for (final key in _keys(c, k)) {
      _busy.putIfAbsent(key, () => []).add(iv);
    }
    _courseDays.putIfAbsent(c.id, () => []).add(k.day);
  }

  void _unplace(Course c, _Cand k) {
    for (final key in _keys(c, k)) {
      _busy[key]!.removeLast();
    }
    _courseDays[c.id]!.removeLast();
  }

  /// Placeable candidates, best first: spread each level's lectures across
  /// the week, and prefer earlier starts. [afterDay] keeps the lectures of one
  /// course in ascending day order, so equivalent orderings are not retried.
  List<_Cand> _options(Course c, List<_Cand> all, {int afterDay = 0}) {
    double score(_Cand k) {
      final load = (_busy['S${c.level}|${k.day}'] ?? <_Iv>[])
          .fold<int>(0, (a, i) => a + (i.e - i.s));
      return load + (k.start - kDayStartMin) / 60.0;
    }

    final ok = all.where((k) => k.day > afterDay && _canPlace(c, k)).toList();
    ok.sort((a, b) {
      final x = score(a).compareTo(score(b));
      if (x != 0) return x;
      final d = a.day.compareTo(b.day);
      return d != 0 ? d : a.start.compareTo(b.start);
    });
    return ok;
  }

  ScheduledSlot _slot(Course c, int index, _Cand k) => ScheduledSlot(
        id: index == 0 ? 's_${c.id}' : 's_${c.id}_${index + 1}',
        courseId: c.id,
        venueId: k.venueId,
        day: k.day,
        startMin: k.start,
        durationMin: c.durationHours * 60,
      );

  GenerationResult run() {
    _busy.clear();
    _courseDays.clear();
    final cands = {for (final c in courses) c.id: _candidates(c)};
    final ordered = <_Unit>[
      for (final c in courses)
        for (var i = 0; i < c.lecturesPerWeek; i++) _Unit(c, i),
    ]..sort((a, b) {
        final x = (cands[a.course.id]!.length / a.course.lecturesPerWeek)
            .compareTo(cands[b.course.id]!.length / b.course.lecturesPerWeek);
        if (x != 0) return x;
        final d = b.course.durationHours.compareTo(a.course.durationHours);
        if (d != 0) return d;
        final code = a.course.code.compareTo(b.course.code);
        if (code != 0) return code;
        final id = a.course.id.compareTo(b.course.id);
        return id != 0 ? id : a.index.compareTo(b.index);
      });

    // Phase 1: backtracking search for a complete, clash-free timetable.
    if (ordered.isNotEmpty && courses.every((c) => cands[c.id]!.isNotEmpty)) {
      final chosen = List<_Cand?>.filled(ordered.length, null);
      var nodes = 0;
      var aborted = false;

      bool dfs(int i) {
        if (i == ordered.length) return true;
        if (++nodes > kNodeLimit) {
          aborted = true;
          return false;
        }
        final u = ordered[i];
        final prevDay = (u.index > 0 && i > 0) ? chosen[i - 1]!.day : 0;
        for (final k in _options(u.course, cands[u.course.id]!, afterDay: prevDay)) {
          _place(u.course, k);
          chosen[i] = k;
          if (dfs(i + 1)) return true;
          _unplace(u.course, k);
          if (aborted) return false;
        }
        return false;
      }

      if (dfs(0)) {
        return GenerationResult(
          [for (var i = 0; i < ordered.length; i++) _slot(ordered[i].course, ordered[i].index, chosen[i]!)],
          const [],
        );
      }
    }

    // Phase 2: greedy placement; report what cannot be placed.
    _busy.clear();
    _courseDays.clear();
    final slots = <ScheduledSlot>[];
    final placed = <String, int>{};
    final lastDay = <String, int>{};
    final reasons = <String, String>{};
    for (final u in ordered) {
      final c = u.course;
      final all = cands[c.id]!;
      if (all.isEmpty) {
        reasons.putIfAbsent(
          c.id,
          () => venues.isEmpty
              ? 'no venues have been added'
              : 'no lecturer/venue availability window fits a ${c.durationHours}-hour lecture',
        );
        continue;
      }
      final opts = _options(c, all, afterDay: lastDay[c.id] ?? 0);
      if (opts.isEmpty) {
        reasons.putIfAbsent(
          c.id,
          () => 'no clash-free slot left (lecturer, venue or same-level courses are booked, or no other free day)',
        );
        continue;
      }
      _place(c, opts.first);
      lastDay[c.id] = opts.first.day;
      placed[c.id] = (placed[c.id] ?? 0) + 1;
      slots.add(_slot(c, u.index, opts.first));
    }

    final unscheduled = <String>[];
    for (final c in [...courses]..sort((a, b) => a.code.compareTo(b.code))) {
      final p = placed[c.id] ?? 0;
      if (p >= c.lecturesPerWeek) continue;
      final why = reasons[c.id] ?? 'could not be placed';
      unscheduled.add(p == 0
          ? '${c.code}: $why'
          : '${c.code}: only $p of ${c.lecturesPerWeek} lectures placed ($why)');
    }
    return GenerationResult(slots, unscheduled);
  }
}

enum ConflictType {
  lecturer('Lecturer clash'),
  venue('Venue clash'),
  sameLevel('Same-level clash'),
  availability('Outside availability');

  const ConflictType(this.label);
  final String label;
}

class Conflict {
  final ConflictType type;
  final String message;
  final List<String> slotIds;
  const Conflict(this.type, this.message, this.slotIds);
}

class ConflictChecker {
  static bool _within(Availability a, ScheduledSlot s) =>
      a.days.contains(s.day) && s.startMin >= a.startMin && s.endMin <= a.endMin;

  static List<Conflict> check({
    required List<ScheduledSlot> slots,
    required List<Course> courses,
    required List<Lecturer> lecturers,
    required List<Venue> venues,
  }) {
    final cm = {for (final c in courses) c.id: c};
    final lm = {for (final l in lecturers) l.id: l};
    final vm = {for (final v in venues) v.id: v};
    String when(ScheduledSlot s) =>
        '${kDayShort[s.day - 1]} ${fmtMin(s.startMin)}–${fmtMin(s.endMin)}';
    final out = <Conflict>[];

    for (var i = 0; i < slots.length; i++) {
      final a = slots[i];
      final ca = cm[a.courseId];
      final va = vm[a.venueId];
      if (ca == null || va == null) continue;
      final la = lm[ca.lecturerId];

      if (la != null && !_within(la.availability, a)) {
        out.add(Conflict(ConflictType.availability,
            '${la.name} is not available for ${ca.code} (${when(a)})', [a.id]));
      }
      if (!_within(va.availability, a)) {
        out.add(Conflict(ConflictType.availability,
            '${va.name} is not available for ${ca.code} (${when(a)})', [a.id]));
      }

      for (var j = i + 1; j < slots.length; j++) {
        final b = slots[j];
        final cb = cm[b.courseId];
        if (cb == null || a.day != b.day) continue;
        if (!_overlaps(a.startMin, a.endMin, b.startMin, b.endMin)) continue;
        final ids = [a.id, b.id];
        if (ca.lecturerId != null && ca.lecturerId == cb.lecturerId) {
          out.add(Conflict(ConflictType.lecturer,
              '${la?.name ?? 'Lecturer'} teaches ${ca.code} and ${cb.code} at the same time (${when(a)})', ids));
        }
        if (a.venueId == b.venueId) {
          out.add(Conflict(ConflictType.venue,
              '${va.name} is booked for ${ca.code} and ${cb.code} (${when(a)})', ids));
        }
        if (ca.level == cb.level) {
          out.add(Conflict(ConflictType.sameLevel,
              '${ca.level} level: ${ca.code} and ${cb.code} overlap (${when(a)})', ids));
        }
      }
    }
    return out;
  }
}
