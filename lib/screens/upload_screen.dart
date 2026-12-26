import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/admin_store.dart';
import '../services/import_parser.dart';
import '../services/web_files.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

enum ImportKind {
  courses('Courses'),
  lecturers('Lecturers'),
  venues('Venues');

  const ImportKind(this.label);
  final String label;

  String get templateName => '${name}_template.csv';

  String get template {
    switch (this) {
      case ImportKind.courses:
        return 'code,title,level,duration_hours,lectures_per_week,lecturer\n'
            'CSC101,Introduction to Computer Science,100,2,1,Dr. Adekunle\n';
      case ImportKind.lecturers:
        return 'name,days,start,end\n'
            'Dr. Adekunle,"Mon, Wed",08:00,16:00\n';
      case ImportKind.venues:
        return 'name,capacity,days,start,end\n'
            'LH 1,300,Mon-Fri,08:00,18:00\n';
    }
  }

  String get hint {
    switch (this) {
      case ImportKind.courses:
        return 'Import lecturers first so the lecturer column can be matched by name. Level is 100–400; duration is 1–4 hours per lecture; lectures per week is 1–3 (optional, default 1).';
      case ImportKind.lecturers:
        return 'Days can be written as "Mon, Wed" or "Mon-Fri". Times as 08:00 or 8am. Blank means Mon–Fri, 08:00–18:00.';
      case ImportKind.venues:
        return 'Capacity is a number. Days and times work the same way as for lecturers.';
    }
  }
}

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  ImportKind _kind = ImportKind.courses;
  String? _fileName;
  String? _error;
  ImportPreview<Object>? _preview;

  Future<void> _pick() async {
    final f = await pickSpreadsheet();
    if (f == null || !mounted) return;
    final store = context.read<AdminStore>();
    setState(() {
      _fileName = f.name;
      _error = null;
      _preview = null;
    });
    try {
      final lower = f.name.toLowerCase();
      final List<List<String>> table;
      if (lower.endsWith('.xlsx')) {
        table = ImportParser.readXlsx(f.bytes);
      } else if (lower.endsWith('.csv') || lower.endsWith('.txt')) {
        table = ImportParser.parseCsv(utf8.decode(f.bytes, allowMalformed: true));
      } else {
        setState(() => _error = 'Unsupported file type. Save the sheet as .xlsx or .csv and try again.');
        return;
      }
      final ImportPreview<Object> preview;
      switch (_kind) {
        case ImportKind.courses:
          preview = ImportParser.courses(table, store.courses, store.lecturers);
        case ImportKind.lecturers:
          preview = ImportParser.lecturers(table, store.lecturers);
        case ImportKind.venues:
          preview = ImportParser.venues(table, store.venues);
      }
      setState(() => _preview = preview);
    } catch (e) {
      setState(() => _error = 'Could not read that file: $e');
    }
  }

  Future<void> _commit() async {
    final p = _preview;
    if (p == null) return;
    final store = context.read<AdminStore>();
    final n = p.items.length;
    switch (_kind) {
      case ImportKind.courses:
        await store.importCourses(p.items.cast<Course>());
      case ImportKind.lecturers:
        await store.importLecturers(p.items.cast<Lecturer>());
      case ImportKind.venues:
        await store.importVenues(p.items.cast<Venue>());
    }
    if (!mounted) return;
    setState(() {
      _preview = null;
      _fileName = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Imported $n ${_kind.label.toLowerCase()}.')));
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    return PageScaffold(
      title: 'Upload Data',
      subtitle: 'Import courses, lecturers or venues from a spreadsheet',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in ImportKind.values)
              ChoiceChip(
                label: Text(k.label),
                selected: _kind == k,
                onSelected: (_) => setState(() {
                  _kind = k;
                  _preview = null;
                  _fileName = null;
                  _error = null;
                }),
              ),
          ]),
          const SizedBox(height: 14),
          panel(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Import ${_kind.label.toLowerCase()}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 6),
                  const Text('Use an .xlsx or .csv file. The first row must be the column names. Only the first sheet of an .xlsx file is read.',
                      style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Text(_kind.hint, style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 14),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    ColorButton(label: 'Choose file', icon: Icons.cloud_upload_outlined, color: AppColors.accent, onPressed: _pick),
                    OutlinedButton.icon(
                      onPressed: () => downloadTextFile(_kind.templateName, _kind.template),
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Download template'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ]),
                  if (_fileName != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text('File: $_fileName', style: const TextStyle(color: AppColors.muted)),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
                    ),
                ],
              ),
            ),
          ),
          if (p != null) ...[
            const SizedBox(height: 16),
            const Text('Columns found', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            AdminTable(
              columns: const ['Column', 'Status'],
              rows: [
                for (final c in p.columns)
                  DataRow(cells: [
                    DataCell(Text(c.label)),
                    DataCell(Text(
                      c.found ? 'Found' : (c.required ? 'Missing (required)' : 'Not in file'),
                      style: TextStyle(
                        color: c.found ? const Color(0xFF5FD39B) : (c.required ? AppColors.danger : AppColors.muted),
                        fontWeight: FontWeight.w600,
                      ),
                    )),
                  ]),
              ],
            ),
            if (p.missingRequired)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Add the missing required column(s) to the first row of your file and choose it again.',
                    style: TextStyle(color: AppColors.danger)),
              )
            else ...[
              const SizedBox(height: 16),
              Text(
                '${p.items.length} row(s) ready · ${p.errorCount} with errors · ${p.updateCount} will update existing records',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              AdminTable(
                columns: ['Row', ...p.headers, 'Status'],
                rows: [
                  for (final r in p.rows.take(50))
                    DataRow(cells: [
                      DataCell(Text('${r.number}')),
                      for (final c in r.cells) DataCell(Text(c)),
                      DataCell(ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: Text(
                          r.errors.isNotEmpty
                              ? r.errors.join('; ')
                              : r.warnings.isNotEmpty
                                  ? r.warnings.join('; ')
                                  : (r.isUpdate ? 'Will update' : 'OK'),
                          style: TextStyle(
                            color: r.errors.isNotEmpty
                                ? AppColors.danger
                                : r.warnings.isNotEmpty
                                    ? const Color(0xFFF0B45C)
                                    : const Color(0xFF5FD39B),
                          ),
                        ),
                      )),
                    ]),
                ],
              ),
              if (p.rows.length > 50)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Showing the first 50 of ${p.rows.length} rows. All valid rows are imported.',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ),
              const SizedBox(height: 16),
              if (p.items.isEmpty)
                const Text('No valid rows to import.', style: TextStyle(color: AppColors.danger))
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: ColorButton(
                    label: 'Import ${p.items.length} ${_kind.label.toLowerCase()}',
                    icon: Icons.check_rounded,
                    color: AppColors.green,
                    onPressed: _commit,
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
