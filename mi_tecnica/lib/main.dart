import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/login/login_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/superadmin/superadmin_dashboard_screen.dart';
import 'core/services/notification_service.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/supabase_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
    );
  } catch (e) {
    debugPrint('Error al inicializar Supabase: $e');
  }

  try {
    await NotificationService().init();
  } catch (e) {
    debugPrint('Error al inicializar Notificaciones Locales: $e');
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
      ],
      child: const MiTecnicaApp(),
    ),
  );
}

class MiTecnicaApp extends StatelessWidget {
  const MiTecnicaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final primaryColor = authProvider.getPrimaryColor();
    final secondaryColor = authProvider.getSecondaryColor();
    final themeSetting = authProvider.themeSetting;
    ThemeMode themeMode;
    if (themeSetting == 'light') {
      themeMode = ThemeMode.light;
    } else if (themeSetting == 'dark') {
      themeMode = ThemeMode.dark;
    } else {
      themeMode = ThemeMode.system;
    }

    return MaterialApp(
      title: 'Mi Técnica',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        primaryColor: primaryColor,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          secondary: secondaryColor,
          brightness: Brightness.light,
          background: const Color(0xFFF3F4F6),
        ),
        textTheme: ThemeData.light().textTheme.apply(
              fontFamily: 'Roboto',
            ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        primaryColor: primaryColor,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          secondary: secondaryColor,
          brightness: Brightness.dark,
          background: const Color(0xFF0F172A),
        ),
        textTheme: ThemeData.dark().textTheme.apply(
              fontFamily: 'Roboto',
            ),
      ),
      home: authProvider.status == AuthStatus.authenticated
          ? const DashboardScreen()
          : const LoginScreen(),
    );
  }
}
