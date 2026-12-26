import '../models/models.dart';
import 'scheduler.dart';

const List<String> _dayFull = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];

String _csv(String v) =>
    (v.contains(',') || v.contains('"') || v.contains('\n')) ? '"${v.replaceAll('"', '""')}"' : v;

String _h(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Builds the CSV and printable-HTML versions of a timetable. Pure Dart.
class TimetableExporter {
  TimetableExporter({
    required List<ScheduledSlot> slots,
    required List<Course> courses,
    required List<Lecturer> lecturers,
    required List<Venue> venues,
    required this.clashing,
  })  : _courses = {for (final c in courses) c.id: c},
        _lecturers = {for (final l in lecturers) l.id: l},
        _venues = {for (final v in venues) v.id: v},
        slots = _sorted(slots, {for (final c in courses) c.id: c});

  final List<ScheduledSlot> slots;
  final Set<String> clashing;
  final Map<String, Course> _courses;
  final Map<String, Lecturer> _lecturers;
  final Map<String, Venue> _venues;

  static List<ScheduledSlot> _sorted(List<ScheduledSlot> s, Map<String, Course> cm) {
    final list = s.where((x) => cm.containsKey(x.courseId)).toList();
    list.sort((a, b) {
      if (a.day != b.day) return a.day.compareTo(b.day);
      if (a.startMin != b.startMin) return a.startMin.compareTo(b.startMin);
      return cm[a.courseId]!.code.compareTo(cm[b.courseId]!.code);
    });
    return list;
  }

  String _lecturer(Course c) => _lecturers[c.lecturerId]?.name ?? '';
  String _venue(ScheduledSlot s) => _venues[s.venueId]?.name ?? '';

  String csv() {
    final b = StringBuffer('\uFEFF');
    b.writeln('Day,Start,End,Course Code,Course Title,Level,Duration (hrs),Lecturer,Venue,Note');
    for (final s in slots) {
      final c = _courses[s.courseId]!;
      b.writeln([
        _dayFull[s.day - 1],
        fmtMin(s.startMin),
        fmtMin(s.endMin),
        c.code,
        c.title,
        '${c.level}',
        '${s.durationMin ~/ 60}',
        _lecturer(c),
        _venue(s),
        clashing.contains(s.id) ? 'Clash' : '',
      ].map(_csv).join(','));
    }
    return b.toString();
  }

  String html(DateTime when) {
    final b = StringBuffer()
      ..write('<!doctype html><html><head><meta charset="utf-8"><title>Departmental Timetable</title><style>'
          '@page{size:A4 landscape;margin:12mm}'
          'body{font-family:Arial,Helvetica,sans-serif;color:#111;margin:16px}'
          'h1{font-size:20px;margin:0}h2{font-size:16px;margin:18px 0 8px}'
          '.sub{color:#444;font-size:12px;margin-top:2px}'
          'table{border-collapse:collapse;width:100%;font-size:11px}'
          'th,td{border:1px solid #888;padding:4px 6px;vertical-align:top;text-align:left}'
          'th{background:#e6e6e6}td.busy{background:#eef1ff}td.clash{background:#ffe3e3}'
          '.time{width:56px;white-space:nowrap}.note{color:#b00020;font-weight:bold}'
          'section{page-break-after:always}section:last-of-type{page-break-after:auto}'
          '.noprint{background:#fff7d6;border:1px solid #e0c96a;padding:8px;margin-bottom:12px;font-size:12px}'
          '@media print{.noprint{display:none}}'
          '</style></head><body>')
      ..write('<div class="noprint">The print dialog opens automatically. Choose &quot;Save as PDF&quot; as the destination to keep a PDF copy.</div>')
      ..write('<h1>Departmental Timetable</h1>')
      ..write('<div class="sub">Department of Computer Science · Dominion University Ibadan</div>')
      ..write('<div class="sub">Generated ${when.day}/${when.month}/${when.year}</div>');

    for (final level in kLevels) {
      final ls = slots.where((s) => _courses[s.courseId]!.level == level).toList();
      if (ls.isEmpty) continue;
      b.write('<section><h2>$level Level</h2><table><tr><th class="time">Time</th>');
      for (final d in _dayFull) {
        b.write('<th>$d</th>');
      }
      b.write('</tr>');
      for (var h = kDayStartMin ~/ 60; h < kDayEndMin ~/ 60; h++) {
        b.write('<tr><th class="time">${fmtMin(h * 60)}</th>');
        for (var d = 1; d <= 5; d++) {
          final cover = ls.where((s) => s.day == d && s.startMin <= h * 60 && s.endMin > h * 60).toList();
          if (cover.isEmpty) {
            b.write('<td></td>');
            continue;
          }
          final isClash = cover.any((s) => clashing.contains(s.id));
          b.write('<td class="${isClash ? 'clash' : 'busy'}">');
          for (final s in cover) {
            final c = _courses[s.courseId]!;
            if (s.startMin ~/ 60 == h) {
              b.write('<b>${_h(c.code)}</b> ${_h(_venue(s))}');
              if (_lecturer(c).isNotEmpty) b.write('<br>${_h(_lecturer(c))}');
              if (clashing.contains(s.id)) b.write('<br><span class="note">Clash</span>');
            } else {
              b.write('${_h(c.code)} (cont.)');
            }
            b.write('<br>');
          }
          b.write('</td>');
        }
        b.write('</tr>');
      }
      b.write('</table></section>');
    }

    b.write('<section><h2>All lectures</h2><table><tr>'
        '<th>Day</th><th>Time</th><th>Code</th><th>Title</th><th>Level</th><th>Lecturer</th><th>Venue</th></tr>');
    for (final s in slots) {
      final c = _courses[s.courseId]!;
      b.write('<tr><td>${_dayFull[s.day - 1]}</td><td>${fmtMin(s.startMin)} – ${fmtMin(s.endMin)}</td>'
          '<td>${_h(c.code)}</td><td>${_h(c.title)}</td><td>${c.level}</td>'
          '<td>${_h(_lecturer(c))}</td><td>${_h(_venue(s))}</td></tr>');
    }
    b.write('</table></section>');
    b.write('<script>window.onload=function(){setTimeout(function(){window.print();},400);};</script>');
    b.write('</body></html>');
    return b.toString();
  }
}
