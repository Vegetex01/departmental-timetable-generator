import 'package:flutter/material.dart';
import '../widgets/common.dart';

class PlaceholderScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: title,
      subtitle: subtitle,
      child: EmptyState(icon: icon, message: 'Coming in a later increment.'),
    );
  }
}
