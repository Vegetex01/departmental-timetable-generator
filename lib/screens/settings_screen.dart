import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/admin_store.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (_next.text != _confirm.text) {
      setState(() => _error = 'The new passwords do not match.');
      return;
    }
    final err = await context.read<AuthService>().changePassword(_current.text, _next.text);
    if (!mounted) return;
    setState(() => _error = err);
    if (err == null) {
      _current.clear();
      _next.clear();
      _confirm.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed.')));
    }
  }

  Future<bool> _ask(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.panel,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final store = context.read<AdminStore>();
    final nav = context.read<NavController>();

    return PageScaffold(
      title: 'Settings',
      subtitle: 'Account and data',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          panel(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Account', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('Signed in as ${auth.username}', style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 16),
                    TextField(controller: _current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _next,
                      obscureText: true,
                      decoration: InputDecoration(labelText: 'New password (at least ${AuthService.minPasswordLength} characters)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm new password')),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!, style: const TextStyle(color: AppColors.danger)),
                    ],
                    const SizedBox(height: 16),
                    Wrap(spacing: 12, runSpacing: 12, children: [
                      ColorButton(label: 'Change password', icon: Icons.lock_outline, color: AppColors.accent, onPressed: _change),
                      OutlinedButton.icon(
                        onPressed: () {
                          nav.go(Section.dashboard);
                          auth.logout();
                        },
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Log out'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          panel(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Data', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  const Text('Data is stored in your Firebase project (Cloud Firestore).', style: TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 16),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    OutlinedButton(
                      onPressed: () async {
                        if (await _ask('Clear timetable?', 'This removes the generated timetable. Courses, lecturers and venues are kept.', 'Clear timetable')) {
                          await store.clearTimetable();
                        }
                      },
                      child: const Text('Clear timetable'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        if (await _ask('Erase all data?', 'This deletes every course, lecturer, venue and the timetable. Your account is kept. This cannot be undone.', 'Erase all data')) {
                          await store.wipeAll();
                        }
                      },
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      child: const Text('Erase all data'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
