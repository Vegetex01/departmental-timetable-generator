import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'firebase_config.dart';
import 'screens/auth_screens.dart';
import 'services/admin_store.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!firebaseConfigured) {
    runApp(const _ConfigMissingApp());
    return;
  }

  await Firebase.initializeApp(options: firebaseOptions);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>(create: (_) => AuthService()),
        ChangeNotifierProvider<AdminStore>(create: (_) => AdminStore()),
        ChangeNotifierProvider<NavController>(create: (_) => NavController()),
      ],
      child: MaterialApp(
        title: 'Departmental Timetable Generation System',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AuthGate(),
      ),
    ),
  );
}

class _ConfigMissingApp extends StatelessWidget {
  const _ConfigMissingApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Firebase is not set up yet', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  SizedBox(height: 12),
                  Text(
                    'Open lib/firebase_config.dart and paste the values from your Firebase project, '
                    'then restart the app. The steps are in FIREBASE_SETUP.md.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
