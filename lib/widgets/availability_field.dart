import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Pick available weekdays plus one daily start/end time.
class AvailabilityField extends StatefulWidget {
  final Availability initial;
  final ValueChanged<Availability> onChanged;

  const AvailabilityField({super.key, required this.initial, required this.onChanged});

  @override
  State<AvailabilityField> createState() => _AvailabilityFieldState();
}

class _AvailabilityFieldState extends State<AvailabilityField> {
  late Availability v = widget.initial;

  void _set(Availability next) {
    setState(() => v = next);
    widget.onChanged(next);
  }

  Future<void> _pick(bool start) async {
    final cur = start ? v.startMin : v.endMin;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    _set(start ? v.copyWith(startMin: m) : v.copyWith(endMin: m));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Available days', style: TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: List.generate(5, (i) {
            final d = i + 1;
            return FilterChip(
              label: Text(kDayShort[i]),
              selected: v.days.contains(d),
              onSelected: (on) {
                final days = [...v.days];
                on ? days.add(d) : days.remove(d);
                _set(v.copyWith(days: days));
              },
            );
          }),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pick(true),
                child: Text('From ${fmtMin(v.startMin)}'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _pick(false),
                child: Text('To ${fmtMin(v.endMin)}'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
