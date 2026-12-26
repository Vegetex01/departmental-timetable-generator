const List<String> kDayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
const List<int> kLevels = [100, 200, 300, 400];

String fmtMin(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

/// Days (1 = Mon ... 5 = Fri) plus one daily time window, in minutes since
/// midnight. Used for both lecturer and venue availability.
class Availability {
  final List<int> days;
  final int startMin;
  final int endMin;

  const Availability({
    required this.days,
    required this.startMin,
    required this.endMin,
  });

  static const Availability workWeek =
      Availability(days: [1, 2, 3, 4, 5], startMin: 8 * 60, endMin: 18 * 60);

  Availability copyWith({List<int>? days, int? startMin, int? endMin}) =>
      Availability(
        days: days ?? this.days,
        startMin: startMin ?? this.startMin,
        endMin: endMin ?? this.endMin,
      );

  String get daysLabel {
    final d = [...days]..sort();
    if (d.length == 5) return 'Mon – Fri';
    return d.map((x) => kDayShort[x - 1]).join(', ');
  }

  String get hoursLabel => '${fmtMin(startMin)} – ${fmtMin(endMin)}';

  Map<String, dynamic> toJson() =>
      {'days': days, 'start': startMin, 'end': endMin};

  factory Availability.fromJson(Map<String, dynamic> j) => Availability(
        days: (j['days'] as List).cast<int>(),
        startMin: j['start'] as int,
        endMin: j['end'] as int,
      );
}

class Course {
  final String id;
  final String code;
  final String title;
  final int level; // 100, 200, 300 or 400
  final int durationHours; // hours per lecture
  final int lecturesPerWeek;
  final String? lecturerId;

  const Course({
    required this.id,
    required this.code,
    required this.title,
    required this.level,
    required this.durationHours,
    this.lecturesPerWeek = 1,
    this.lecturerId,
  });

  Course withoutLecturer() => Course(
        id: id,
        code: code,
        title: title,
        level: level,
        durationHours: durationHours,
        lecturesPerWeek: lecturesPerWeek,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'title': title,
        'level': level,
        'hours': durationHours,
        'perWeek': lecturesPerWeek,
        'lecturerId': lecturerId,
      };

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: j['id'] as String,
        code: j['code'] as String,
        title: j['title'] as String,
        level: j['level'] as int,
        durationHours: j['hours'] as int,
        lecturesPerWeek: (j['perWeek'] as int?) ?? 1,
        lecturerId: j['lecturerId'] as String?,
      );
}

class Lecturer {
  final String id;
  final String name;
  final Availability availability;

  const Lecturer({
    required this.id,
    required this.name,
    required this.availability,
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'availability': availability.toJson()};

  factory Lecturer.fromJson(Map<String, dynamic> j) => Lecturer(
        id: j['id'] as String,
        name: j['name'] as String,
        availability:
            Availability.fromJson(j['availability'] as Map<String, dynamic>),
      );
}

class Venue {
  final String id;
  final String name;
  final int capacity;
  final Availability availability;

  const Venue({
    required this.id,
    required this.name,
    required this.capacity,
    required this.availability,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'capacity': capacity,
        'availability': availability.toJson(),
      };

  factory Venue.fromJson(Map<String, dynamic> j) => Venue(
        id: j['id'] as String,
        name: j['name'] as String,
        capacity: j['capacity'] as int,
        availability:
            Availability.fromJson(j['availability'] as Map<String, dynamic>),
      );
}

class ActivityItem {
  final DateTime time;
  final String message;
  const ActivityItem(this.time, this.message);

  static ActivityItem parse(String raw) {
    final i = raw.indexOf('|');
    return ActivityItem(DateTime.parse(raw.substring(0, i)), raw.substring(i + 1));
  }

  String get timeAgo {
    final d = DateTime.now().difference(time);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} hours ago';
    return '${d.inDays} days ago';
  }
}

/// One weekly lecture placed on the timetable (day 1 = Mon ... 5 = Fri).
class ScheduledSlot {
  final String id;
  final String courseId;
  final String venueId;
  final int day;
  final int startMin;
  final int durationMin;

  const ScheduledSlot({
    required this.id,
    required this.courseId,
    required this.venueId,
    required this.day,
    required this.startMin,
    required this.durationMin,
  });

  int get endMin => startMin + durationMin;

  ScheduledSlot copyWith({int? day, int? startMin, String? venueId}) =>
      ScheduledSlot(
        id: id,
        courseId: courseId,
        venueId: venueId ?? this.venueId,
        day: day ?? this.day,
        startMin: startMin ?? this.startMin,
        durationMin: durationMin,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'courseId': courseId,
        'venueId': venueId,
        'day': day,
        'start': startMin,
        'dur': durationMin,
      };

  factory ScheduledSlot.fromJson(Map<String, dynamic> j) => ScheduledSlot(
        id: j['id'] as String,
        courseId: j['courseId'] as String,
        venueId: j['venueId'] as String,
        day: j['day'] as int,
        startMin: j['start'] as int,
        durationMin: j['dur'] as int,
      );
}
