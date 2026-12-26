import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import '../widgets/availability_field.dart';
import '../widgets/common.dart';

class VenuesScreen extends StatelessWidget {
  const VenuesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AdminStore>();
    return PageScaffold(
      title: 'Manage Venues',
      subtitle: 'Lecture venues and when they are free',
      action: ColorButton(
        label: 'Add Venue',
        icon: Icons.add,
        color: AppColors.green,
        onPressed: () => showVenueDialog(context),
      ),
      child: s.venues.isEmpty
          ? const EmptyState(icon: Icons.account_balance_outlined, message: 'No venues yet. Add your first venue.')
          : AdminTable(
              columns: const ['Venue', 'Capacity', 'Available days', 'Hours', ''],
              rows: [
                for (final v in s.venues)
                  DataRow(cells: [
                    DataCell(Text(v.name)),
                    DataCell(Text('${v.capacity}')),
                    DataCell(Text(v.availability.daysLabel)),
                    DataCell(Text(v.availability.hoursLabel)),
                    actionsCell(
                      onEdit: () => showVenueDialog(context, existing: v),
                      onDelete: () async {
                        if (await confirmDelete(context, v.name)) s.deleteVenue(v.id);
                      },
                    ),
                  ]),
              ],
            ),
    );
  }
}

Future<void> showVenueDialog(BuildContext context, {Venue? existing}) {
  return showDialog(context: context, builder: (_) => _VenueDialog(existing: existing));
}

class _VenueDialog extends StatefulWidget {
  final Venue? existing;
  const _VenueDialog({this.existing});

  @override
  State<_VenueDialog> createState() => _VenueDialogState();
}

class _VenueDialogState extends State<_VenueDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _cap = TextEditingController(text: widget.existing?.capacity.toString() ?? '');
  late Availability _avail = widget.existing?.availability ?? Availability.workWeek;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _cap.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_avail.days.isEmpty) {
      setState(() => _error = 'Pick at least one available day');
      return;
    }
    if (_avail.endMin <= _avail.startMin) {
      setState(() => _error = 'End time must be after start time');
      return;
    }
    context.read<AdminStore>().saveVenue(Venue(
          id: widget.existing?.id ?? const Uuid().v4(),
          name: _name.text.trim(),
          capacity: int.parse(_cap.text.trim()),
          availability: _avail,
        ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.panel,
      title: Text(widget.existing == null ? 'Add Venue' : 'Edit Venue'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Venue name (e.g. LH 1)'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cap,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Capacity'),
                  validator: (v) => int.tryParse((v ?? '').trim()) == null ? 'Enter a number' : null,
                ),
                const SizedBox(height: 16),
                AvailabilityField(
                  initial: _avail,
                  onChanged: (a) => setState(() {
                    _avail = a;
                    _error = null;
                  }),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: AppColors.danger)),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
