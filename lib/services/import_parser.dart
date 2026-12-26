import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:uuid/uuid.dart';
import 'package:xml/xml.dart';
import '../models/models.dart';

class ColumnCheck {
  final String label;
  final bool found;
  final bool required;
  const ColumnCheck(this.label, this.found, this.required);
}

class PreviewRow {
  final int number; // spreadsheet row number (header is row 1)
  final List<String> cells;
  final List<String> errors;
  final List<String> warnings;
  final bool isUpdate;
  const PreviewRow(this.number, this.cells, this.errors, this.warnings, this.isUpdate);
  bool get ok => errors.isEmpty;
}

class ImportPreview<T> {
  final List<String> headers;
  final List<ColumnCheck> columns;
  final List<PreviewRow> rows;
  final List<T> items; // only rows without errors
  const ImportPreview(this.headers, this.columns, this.rows, this.items);

  bool get missingRequired => columns.any((c) => c.required && !c.found);
  int get errorCount => rows.where((r) => !r.ok).length;
  int get updateCount => rows.where((r) => r.ok && r.isUpdate).length;
}

class _Prepared {
  final Map<String, int> col;
  final List<ColumnCheck> checks;
  final List<MapEntry<int, List<String>>> rows;
  const _Prepared(this.col, this.checks, this.rows);
}

/// Reads .csv / .xlsx tables and turns them into validated courses,
/// lecturers and venues. Pure Dart, so it can be unit tested.
class ImportParser {
  static const _uuid = Uuid();

  // ---------- reading files ----------

  static List<List<String>> parseCsv(String text) {
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final firstLine = text.split('\n').first;
    final delim = (firstLine.contains(';') && !firstLine.contains(',')) ? ';' : ',';
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == delim) {
        row.add(field.toString());
        field.clear();
      } else if (ch == '\n') {
        row.add(field.toString());
        field.clear();
        rows.add(row);
        row = <String>[];
      } else if (ch != '\r') {
        field.write(ch);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }

  /// Reads the first worksheet of an .xlsx file as a table of text cells.
  static List<List<String>> readXlsx(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? find(String name) {
      for (final f in archive.files) {
        if (f.name == name) return f;
      }
      return null;
    }

    String text(ArchiveFile f) => utf8.decode(f.content as List<int>);

    final shared = <String>[];
    final ss = find('xl/sharedStrings.xml');
    if (ss != null) {
      final doc = XmlDocument.parse(text(ss));
      for (final si in doc.findAllElements('si')) {
        shared.add(si.findAllElements('t').map((t) => t.innerText).join());
      }
    }

    final sheetRe = RegExp(r'^xl/worksheets/sheet(\d+)\.xml$');
    final sheets = archive.files.where((f) => f.isFile && sheetRe.hasMatch(f.name)).toList()
      ..sort((a, b) => int.parse(sheetRe.firstMatch(a.name)!.group(1)!)
          .compareTo(int.parse(sheetRe.firstMatch(b.name)!.group(1)!)));
    if (sheets.isEmpty) throw const FormatException('No worksheet found in this file');

    final doc = XmlDocument.parse(text(sheets.first));
    final cells = <int, Map<int, String>>{};
    var maxRow = -1;
    var maxCol = -1;
    for (final c in doc.findAllElements('c')) {
      final ref = c.getAttribute('r');
      final m = ref == null ? null : RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref);
      if (m == null) continue;
      var col = 0;
      for (final u in m.group(1)!.codeUnits) {
        col = col * 26 + (u - 64);
      }
      col -= 1;
      final row = int.parse(m.group(2)!) - 1;
      final t = c.getAttribute('t');
      String v;
      if (t == 'inlineStr') {
        v = c.findAllElements('t').map((e) => e.innerText).join();
      } else {
        final raw = c.getElement('v')?.innerText ?? '';
        if (t == 's') {
          final idx = int.tryParse(raw);
          v = (idx != null && idx >= 0 && idx < shared.length) ? shared[idx] : '';
        } else {
          v = raw;
        }
      }
      cells.putIfAbsent(row, () => {})[col] = v;
      if (row > maxRow) maxRow = row;
      if (col > maxCol) maxCol = col;
    }
    return List.generate(
      maxRow + 1,
      (r) => List.generate(maxCol + 1, (c) => cells[r]?[c] ?? ''),
    );
  }

  // ---------- field parsing ----------

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  static String _nameKey(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  static String _codeKey(String s) => s.toUpperCase().replaceAll(RegExp(r'\s+'), '');

  static String _cell(List<String> r, int? i) =>
      (i == null || i >= r.length) ? '' : r[i].trim();

  /// "08:00", "8:30", "8am", "4:15 PM", "8", or an Excel time (fraction of a day).
  static int? parseTime(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return null;
    final m = RegExp(r'^(\d{1,2})(?::(\d{2}))?(?::\d{2})?\s*(am|pm)?$').firstMatch(s);
    if (m != null) {
      var h = int.parse(m.group(1)!);
      final min = int.parse(m.group(2) ?? '0');
      final ap = m.group(3);
      if (ap == 'pm' && h < 12) h += 12;
      if (ap == 'am' && h == 12) h = 0;
      if (h > 23 || min > 59) return null;
      return h * 60 + min;
    }
    final d = double.tryParse(s);
    if (d != null && d > 0 && d < 1) return (d * 24 * 60).round();
    return null;
  }

  static const _dayNames = {
    'mon': 1, 'monday': 1,
    'tue': 2, 'tues': 2, 'tuesday': 2,
    'wed': 3, 'weds': 3, 'wednesday': 3,
    'thu': 4, 'thur': 4, 'thurs': 4, 'thursday': 4,
    'fri': 5, 'friday': 5,
  };

  static int? _day(String t) {
    final s = t.trim();
    final n = int.tryParse(s);
    if (n != null) return (n >= 1 && n <= 5) ? n : null;
    return _dayNames[s];
  }

  /// "Mon, Wed", "Mon-Fri", "Monday to Friday", "1,3,5". Returns null when
  /// blank or invalid (invalid adds to [errors]).
  static List<int>? parseDays(String raw, List<String> errors) {
    var s = raw.trim().toLowerCase();
    if (s.isEmpty) return null;
    s = s
        .replaceAll(RegExp(r'\s+to\s+'), '-')
        .replaceAll(RegExp(r'\band\b'), ',')
        .replaceAll(RegExp(r'[;/&]'), ',');
    final out = <int>{};
    for (final tok in s.split(',')) {
      final t = tok.trim();
      if (t.isEmpty) continue;
      if (t.contains('-')) {
        final p = t.split('-');
        final a = p.length == 2 ? _day(p[0]) : null;
        final b = p.length == 2 ? _day(p[1]) : null;
        if (a == null || b == null || a > b) {
          errors.add('Unreadable days "$raw" (use Mon-Fri or Mon, Wed)');
          return null;
        }
        for (var d = a; d <= b; d++) {
          out.add(d);
        }
      } else {
        final d = _day(t);
        if (d == null) {
          errors.add('Unreadable days "$raw" (use Mon-Fri or Mon, Wed)');
          return null;
        }
        out.add(d);
      }
    }
    return out.isEmpty ? null : (out.toList()..sort());
  }

  static Availability? _availability(String days, String start, String end, List<String> errors) {
    final before = errors.length;
    final d = parseDays(days, errors);
    var s = Availability.workWeek.startMin;
    var e = Availability.workWeek.endMin;
    if (start.trim().isNotEmpty) {
      final v = parseTime(start);
      if (v == null) {
        errors.add('Unreadable start time "$start"');
      } else {
        s = v;
      }
    }
    if (end.trim().isNotEmpty) {
      final v = parseTime(end);
      if (v == null) {
        errors.add('Unreadable end time "$end"');
      } else {
        e = v;
      }
    }
    if (errors.length > before) return null;
    if (e <= s) {
      errors.add('End time must be after start time');
      return null;
    }
    return Availability(days: d ?? Availability.workWeek.days, startMin: s, endMin: e);
  }

  // ---------- header matching ----------

  static _Prepared _prepare(
    List<List<String>> table,
    Map<String, List<String>> synonyms,
    Set<String> required,
    Map<String, String> labels,
  ) {
    final h = table.indexWhere((r) => r.any((c) => c.trim().isNotEmpty));
    final col = <String, int>{};
    if (h != -1) {
      for (var i = 0; i < table[h].length; i++) {
        final n = _norm(table[h][i]);
        for (final e in synonyms.entries) {
          if (!col.containsKey(e.key) && e.value.contains(n)) col[e.key] = i;
        }
      }
    }
    final checks = [
      for (final e in labels.entries) ColumnCheck(e.value, col.containsKey(e.key), required.contains(e.key)),
    ];
    final rows = <MapEntry<int, List<String>>>[];
    if (h != -1) {
      for (var i = h + 1; i < table.length; i++) {
        if (table[i].any((c) => c.trim().isNotEmpty)) rows.add(MapEntry(i + 1, table[i]));
      }
    }
    return _Prepared(col, checks, rows);
  }

  // ---------- courses ----------

  static ImportPreview<Course> courses(
    List<List<String>> table,
    List<Course> existing,
    List<Lecturer> lecturers,
  ) {
    const headers = ['Code', 'Title', 'Level', 'Hours', 'Per week', 'Lecturer'];
    final p = _prepare(
      table,
      {
        'code': ['code', 'coursecode'],
        'title': ['title', 'coursetitle', 'coursename', 'name'],
        'level': ['level'],
        'hours': ['duration', 'durationhours', 'hours', 'lectureduration', 'durationhrs'],
        'perWeek': ['lecturesperweek', 'perweek', 'lectures', 'sessions', 'sessionsperweek', 'frequency'],
        'lecturer': ['lecturer', 'lecturername', 'instructor'],
      },
      {'code', 'title', 'level'},
      {
        'code': 'code',
        'title': 'title',
        'level': 'level',
        'hours': 'duration_hours (optional, default 2)',
        'perWeek': 'lectures_per_week (optional, default 1)',
        'lecturer': 'lecturer (optional)',
      },
    );
    final rows = <PreviewRow>[];
    final items = <Course>[];
    final missing = p.checks.any((c) => c.required && !c.found);
    if (missing) return ImportPreview(headers, p.checks, rows, items);

    final byCode = {for (final c in existing) _codeKey(c.code): c};
    final lecByName = {for (final l in lecturers) _nameKey(l.name): l};
    final seen = <String, int>{};

    for (final e in p.rows) {
      final r = e.value;
      final errors = <String>[];
      final warnings = <String>[];
      final code = _cell(r, p.col['code']).toUpperCase();
      final title = _cell(r, p.col['title']);
      final levelRaw = _cell(r, p.col['level']);
      final hoursRaw = _cell(r, p.col['hours']);
      final perWeekRaw = _cell(r, p.col['perWeek']);
      final lecRaw = _cell(r, p.col['lecturer']);

      if (code.isEmpty) errors.add('Missing course code');
      if (title.isEmpty) errors.add('Missing title');

      final lm = RegExp(r'\d+').firstMatch(levelRaw);
      final level = lm == null ? null : int.parse(lm.group(0)!);
      if (level == null || !kLevels.contains(level)) {
        errors.add('Level must be 100, 200, 300 or 400');
      }

      var hours = 2;
      if (hoursRaw.isNotEmpty) {
        final hm = RegExp(r'\d+').firstMatch(hoursRaw);
        final h = hm == null ? null : int.parse(hm.group(0)!);
        if (h == null || h < 1 || h > 4) {
          errors.add('Duration must be 1 to 4 hours');
        } else {
          hours = h;
        }
      }

      var perWeek = 1;
      if (perWeekRaw.isNotEmpty) {
        final pm = RegExp(r'\d+').firstMatch(perWeekRaw);
        final n = pm == null ? null : int.parse(pm.group(0)!);
        if (n == null || n < 1 || n > 3) {
          errors.add('Lectures per week must be 1 to 3');
        } else {
          perWeek = n;
        }
      }

      String? lecturerId;
      if (lecRaw.isNotEmpty) {
        final l = lecByName[_nameKey(lecRaw)];
        if (l == null) {
          warnings.add('Lecturer "$lecRaw" not found, will be unassigned');
        } else {
          lecturerId = l.id;
        }
      }

      final key = _codeKey(code);
      if (code.isNotEmpty) {
        if (seen.containsKey(key)) {
          errors.add('Same code as row ${seen[key]}');
        } else {
          seen[key] = e.key;
        }
      }

      final prev = byCode[key];
      if (errors.isEmpty) {
        items.add(Course(
          id: prev?.id ?? _uuid.v4(),
          code: code,
          title: title,
          level: level!,
          durationHours: hours,
          lecturesPerWeek: perWeek,
          lecturerId: lecturerId,
        ));
      }
      rows.add(PreviewRow(e.key, [code, title, levelRaw, '$hours', '$perWeek', lecRaw.isEmpty ? '—' : lecRaw], errors, warnings, prev != null));
    }
    return ImportPreview(headers, p.checks, rows, items);
  }

  // ---------- lecturers ----------

  static const _availSyn = {
    'days': ['days', 'availabledays', 'availability'],
    'start': ['start', 'starttime', 'from', 'availablefrom'],
    'end': ['end', 'endtime', 'to', 'availableto'],
  };

  static ImportPreview<Lecturer> lecturers(List<List<String>> table, List<Lecturer> existing) {
    const headers = ['Name', 'Days', 'From', 'To'];
    final p = _prepare(
      table,
      {
        'name': ['name', 'lecturer', 'lecturername', 'fullname'],
        ..._availSyn,
      },
      {'name'},
      {
        'name': 'name',
        'days': 'days (optional, default Mon-Fri)',
        'start': 'start (optional, default 08:00)',
        'end': 'end (optional, default 18:00)',
      },
    );
    final rows = <PreviewRow>[];
    final items = <Lecturer>[];
    if (p.checks.any((c) => c.required && !c.found)) return ImportPreview(headers, p.checks, rows, items);

    final byName = {for (final l in existing) _nameKey(l.name): l};
    final seen = <String, int>{};
    for (final e in p.rows) {
      final r = e.value;
      final errors = <String>[];
      final name = _cell(r, p.col['name']);
      if (name.isEmpty) errors.add('Missing name');
      final a = _availability(_cell(r, p.col['days']), _cell(r, p.col['start']), _cell(r, p.col['end']), errors);
      final key = _nameKey(name);
      if (name.isNotEmpty) {
        if (seen.containsKey(key)) {
          errors.add('Same name as row ${seen[key]}');
        } else {
          seen[key] = e.key;
        }
      }
      final prev = byName[key];
      if (errors.isEmpty && a != null) {
        items.add(Lecturer(id: prev?.id ?? _uuid.v4(), name: name, availability: a));
      }
      rows.add(PreviewRow(
        e.key,
        [name, a?.daysLabel ?? '—', a == null ? '—' : fmtMin(a.startMin), a == null ? '—' : fmtMin(a.endMin)],
        errors,
        const [],
        prev != null,
      ));
    }
    return ImportPreview(headers, p.checks, rows, items);
  }

  // ---------- venues ----------

  static ImportPreview<Venue> venues(List<List<String>> table, List<Venue> existing) {
    const headers = ['Name', 'Capacity', 'Days', 'From', 'To'];
    final p = _prepare(
      table,
      {
        'name': ['name', 'venue', 'venuename'],
        'capacity': ['capacity', 'seats'],
        ..._availSyn,
      },
      {'name', 'capacity'},
      {
        'name': 'name',
        'capacity': 'capacity',
        'days': 'days (optional, default Mon-Fri)',
        'start': 'start (optional, default 08:00)',
        'end': 'end (optional, default 18:00)',
      },
    );
    final rows = <PreviewRow>[];
    final items = <Venue>[];
    if (p.checks.any((c) => c.required && !c.found)) return ImportPreview(headers, p.checks, rows, items);

    final byName = {for (final v in existing) _nameKey(v.name): v};
    final seen = <String, int>{};
    for (final e in p.rows) {
      final r = e.value;
      final errors = <String>[];
      final name = _cell(r, p.col['name']);
      final capRaw = _cell(r, p.col['capacity']);
      if (name.isEmpty) errors.add('Missing name');
      final cap = int.tryParse(capRaw) ?? (double.tryParse(capRaw)?.round());
      if (cap == null || cap < 1) errors.add('Capacity must be a number of 1 or more');
      final a = _availability(_cell(r, p.col['days']), _cell(r, p.col['start']), _cell(r, p.col['end']), errors);
      final key = _nameKey(name);
      if (name.isNotEmpty) {
        if (seen.containsKey(key)) {
          errors.add('Same name as row ${seen[key]}');
        } else {
          seen[key] = e.key;
        }
      }
      final prev = byName[key];
      if (errors.isEmpty && a != null) {
        items.add(Venue(id: prev?.id ?? _uuid.v4(), name: name, capacity: cap!, availability: a));
      }
      rows.add(PreviewRow(
        e.key,
        [name, capRaw, a?.daysLabel ?? '—', a == null ? '—' : fmtMin(a.startMin), a == null ? '—' : fmtMin(a.endMin)],
        errors,
        const [],
        prev != null,
      ));
    }
    return ImportPreview(headers, p.checks, rows, items);
  }
}
