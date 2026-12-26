import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/admin_store.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'app_shell.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final store = context.watch<AdminStore>();
    if (!auth.ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.loggedIn) return const LoginScreen();
    if (store.accessDenied) return const AccessDeniedScreen();
    return Column(
      children: [
        if (store.error != null)
          Material(
            color: const Color(0xFF7A1F1F),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(store.error!, style: const TextStyle(fontSize: 13))),
                  TextButton(onPressed: store.dismissError, child: const Text('Dismiss')),
                ],
              ),
            ),
          ),
        const Expanded(child: AppShell()),
      ],
    );
  }
}

class _AuthCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  const _AuthCard({required this.title, required this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: panel(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 30),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Departmental Timetable Generation System',
                      textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const Text('Department of Computer Science · Dominion University Ibadan',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  const SizedBox(height: 22),
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 18),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<AuthService>().login(_email.text, _pass.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  Future<void> _forgot() async {
    final controller = TextEditingController(text: _email.text);
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.panel,
        title: const Text('Reset password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('We will email a reset link to the administrator address.'),
            const SizedBox(height: 12),
            TextField(controller: controller, decoration: const InputDecoration(labelText: 'Email')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send link')),
        ],
      ),
    );
    final email = controller.text;
    controller.dispose();
    if (send != true || !mounted) return;
    final err = await context.read<AuthService>().sendPasswordReset(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? 'If that address belongs to the administrator, a reset link is on its way.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return _AuthCard(
      title: 'Sign in',
      subtitle: 'Administrator access only.',
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _pass,
          obscureText: !_show,
          decoration: InputDecoration(
            labelText: 'Password',
            suffixIcon: IconButton(
              icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _show = !_show),
            ),
          ),
          onSubmitted: (_) => _signIn(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: AppColors.danger)),
        ],
        const SizedBox(height: 18),
        ColorButton(
          label: _busy ? 'Signing in…' : 'Sign in',
          icon: Icons.login_rounded,
          color: AppColors.accent,
          onPressed: _busy ? () {} : _signIn,
        ),
        const SizedBox(height: 8),
        Center(child: TextButton(onPressed: _forgot, child: const Text('Forgot password?'))),
      ],
    );
  }
}

class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    return _AuthCard(
      title: 'Not authorised',
      subtitle: '${auth.username} is signed in, but this account is not allowed to open the timetable data.',
      children: [
        const Text(
          'Sign in with the administrator account, or ask the administrator to allow this account in the Firestore rules.',
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 18),
        ColorButton(label: 'Sign out', icon: Icons.logout_rounded, color: AppColors.accent, onPressed: auth.logout),
      ],
    );
  }
}
