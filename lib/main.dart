import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/app_shell.dart';
import 'services/admin_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AdminStore.open();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AdminStore>.value(value: store),
        ChangeNotifierProvider<NavController>(create: (_) => NavController()),
      ],
      child: MaterialApp(
        title: 'Departmental Timetable Generation System',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AppShell(),
      ),
    ),
  );
}
