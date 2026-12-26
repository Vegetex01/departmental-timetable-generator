import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

Widget panel({required Widget child, EdgeInsets padding = EdgeInsets.zero}) {
  return Container(
    padding: padding,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.line),
    ),
    child: child,
  );
}

class ColorButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const ColorButton({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// Standard page layout: title + subtitle + optional action, then content.
class PageScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;
  final Widget child;

  const PageScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: AppColors.muted)),
                ],
              ),
              if (action != null) action!,
            ],
          ),
          const SizedBox(height: 18),
          Expanded(child: SingleChildScrollView(child: child)),
        ],
      ),
    );
  }
}

class AdminTable extends StatelessWidget {
  final List<String> columns;
  final List<DataRow> rows;

  const AdminTable({super.key, required this.columns, required this.rows});

  @override
  Widget build(BuildContext context) {
    return panel(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(AppColors.panelAlt),
              dataRowColor: WidgetStateProperty.all(Colors.transparent),
              headingTextStyle: const TextStyle(
                  color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 12),
              dataTextStyle: const TextStyle(color: AppColors.text, fontSize: 14),
              columns: [
                for (final c in columns) DataColumn(label: Text(c)),
              ],
              rows: rows,
            ),
          ),
        ),
      ),
    );
  }
}

DataCell actionsCell({required VoidCallback onEdit, required VoidCallback onDelete}) {
  return DataCell(Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Edit',
        onPressed: onEdit,
        icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.muted),
      ),
      IconButton(
        tooltip: 'Delete',
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.danger),
      ),
    ],
  ));
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const EmptyState({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return panel(
      padding: const EdgeInsets.all(40),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Icon(icon, size: 40, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirmDelete(BuildContext context, String what) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.panel,
      title: const Text('Delete?'),
      content: Text('Remove $what? This cannot be undone.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return r == true;
}
