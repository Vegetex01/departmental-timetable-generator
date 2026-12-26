import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/admin_store.dart';
import '../theme/app_theme.dart';
import 'conflicts_screen.dart';
import 'courses_screen.dart';
import 'generate_screen.dart';
import 'view_timetable_screen.dart';
import 'dashboard_screen.dart';
import 'lecturers_screen.dart';
import 'placeholder_screen.dart';
import 'upload_screen.dart';
import 'venues_screen.dart';

const Map<Section, IconData> _icons = {
  Section.dashboard: Icons.home_rounded,
  Section.courses: Icons.school_outlined,
  Section.lecturers: Icons.groups_outlined,
  Section.venues: Icons.account_balance_outlined,
  Section.upload: Icons.cloud_upload_outlined,
  Section.generate: Icons.settings_suggest_outlined,
  Section.viewTimetable: Icons.calendar_month_outlined,
  Section.conflicts: Icons.warning_amber_rounded,
  Section.settings: Icons.settings_outlined,
};

Widget _contentFor(Section s) {
  switch (s) {
    case Section.dashboard:
      return const DashboardScreen();
    case Section.courses:
      return const CoursesScreen();
    case Section.lecturers:
      return const LecturersScreen();
    case Section.venues:
      return const VenuesScreen();
    case Section.upload:
      return const UploadScreen();
    case Section.generate:
      return const GenerateScreen();
    case Section.viewTimetable:
      return const ViewTimetableScreen();
    case Section.conflicts:
      return const ConflictsScreen();
    case Section.settings:
      return const PlaceholderScreen(title: 'Settings', subtitle: 'Application preferences', icon: Icons.settings_outlined);
  }
}

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final current = context.watch<NavController>().current;
    final wide = MediaQuery.of(context).size.width >= 900;
    final content = _contentFor(current);

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            const SizedBox(width: 240, child: _Sidebar(inDrawer: false)),
            Expanded(
              child: Column(
                children: [
                  const _TopBar(),
                  Expanded(child: content),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(current.label)),
      drawer: const Drawer(
        backgroundColor: AppColors.sidebar,
        child: _Sidebar(inDrawer: true),
      ),
      body: content,
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: const Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Departmental Timetable Generation System',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text('Department of Computer Science', style: TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
          CircleAvatar(backgroundColor: AppColors.accent, child: Icon(Icons.person, color: Colors.white)),
          SizedBox(width: 10),
          Text('Admin'),
        ],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  final bool inDrawer;
  const _Sidebar({required this.inDrawer});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavController>();
    return Container(
      color: AppColors.sidebar,
      padding: const EdgeInsets.fromLTRB(12, 24, 12, 16),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(height: 10),
          const Text('Dominion University Ibadan',
              textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              children: [
                for (final s in Section.values)
                  _NavItem(
                    label: s.label,
                    icon: _icons[s]!,
                    selected: nav.current == s,
                    onTap: () {
                      nav.go(s);
                      if (inDrawer) Navigator.pop(context);
                    },
                  ),
              ],
            ),
          ),
          const Divider(),
          _NavItem(
            label: 'Logout',
            icon: Icons.logout_rounded,
            selected: false,
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Login is not part of this increment yet.')),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? AppColors.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      style: TextStyle(fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
