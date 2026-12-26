import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../services/scheduler.dart';
import '../theme/app_theme.dart';

Future<void> showSlotDialog(BuildContext context, ScheduledSlot slot) {
  return showDialog(context: context, builder: (_) => _SlotDialog(slot: slot));
}

class _SlotDialog extends StatefulWidget {
  final ScheduledSlot slot;
  const _SlotDialog({required this.slot});

  @override
  State<_SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends State<_SlotDialog> {
  late int _day = widget.slot.day;
  late int _hour = widget.slot.startMin ~/ 60;
  late String _venueId = widget.slot.venueId;
  List<String> _warnings = [];
  bool _confirmed = false;

  void _changed(VoidCallback f) => setState(() {
        f();
        _warnings = [];
        _confirmed = false;
      });

  ScheduledSlot get _next => widget.slot.copyWith(day: _day, startMin: _hour * 60, venueId: _venueId);

  void _save() {
    final store = context.read<AdminStore>();
    if (!_confirmed) {
      final trial = [for (final s in store.slots) s.id == widget.slot.id ? _next : s];
      final found = ConflictChecker.check(
        slots: trial,
        courses: store.courses,
        lecturers: store.lecturers,
        venues: store.venues,
      ).where((c) => c.slotIds.contains(widget.slot.id)).map((c) => c.message).toList();
      if (found.isNotEmpty) {
        setState(() {
          _warnings = found;
          _confirmed = true;
        });
        return;
      }
    }
    store.updateSlot(_next);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<AdminStore>();
    final course = store.courseById(widget.slot.courseId);
    final hours = [
      for (var h = kDayStartMin ~/ 60; h * 60 + widget.slot.durationMin <= kDayEndMin; h++) h,
    ];
    return AlertDialog(
      backgroundColor: AppColors.panel,
      title: Text('Adjust ${course?.code ?? 'lecture'}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${course?.title ?? ''} · ${widget.slot.durationMin ~/ 60} hr',
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                value: _day,
                decoration: const InputDecoration(labelText: 'Day'),
                items: [for (var d = 1; d <= 5; d++) DropdownMenuItem(value: d, child: Text(kDayShort[d - 1]))],
                onChanged: (v) => _changed(() => _day = v ?? _day),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: hours.contains(_hour) ? _hour : hours.first,
                decoration: const InputDecoration(labelText: 'Start time'),
                items: [for (final h in hours) DropdownMenuItem(value: h, child: Text(fmtMin(h * 60)))],
                onChanged: (v) => _changed(() => _hour = v ?? _hour),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: store.venues.any((v) => v.id == _venueId) ? _venueId : null,
                decoration: const InputDecoration(labelText: 'Venue'),
                items: [for (final v in store.venues) DropdownMenuItem(value: v.id, child: Text(v.name))],
                onChanged: (v) => _changed(() => _venueId = v ?? _venueId),
              ),
              for (final w in _warnings)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.danger),
                      const SizedBox(width: 8),
                      Expanded(child: Text(w, style: const TextStyle(color: AppColors.danger, fontSize: 13))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: Text(_warnings.isNotEmpty ? 'Save anyway' : 'Save')),
      ],
    );
  }
}
