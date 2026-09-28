import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'screens/login/login_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/superadmin/superadmin_dashboard_screen.dart';
import 'core/services/notification_service.dart';
import 'core/theme/school_theme.dart';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/supabase_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configuración global de edge-to-edge y barras del sistema
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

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
        ),
        cardTheme: CardTheme(
          elevation: 0.5,
          shape: RoundedRectangleBorder(
            borderRadius: SchoolTheme.cardRadius,
            side: BorderSide(color: Colors.grey.shade200),
          ),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        textTheme: ThemeData.light().textTheme.apply(
              fontFamily: 'Roboto',
            ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        primaryColor: primaryColor,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: SchoolTheme.bgDark,
        cardColor: SchoolTheme.surfaceDark,
        canvasColor: SchoolTheme.surfaceDark,
        colorScheme: ColorScheme.dark(
          primary: primaryColor,
          secondary: secondaryColor,
          surface: SchoolTheme.surfaceDark,
          error: SchoolTheme.danger,
        ),
        cardTheme: CardTheme(
          color: SchoolTheme.surfaceDark,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: SchoolTheme.cardRadius,
            side: const BorderSide(color: SchoolTheme.borderSubtle, width: 1),
          ),
          margin: const EdgeInsets.symmetric(vertical: 6),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: SchoolTheme.surfaceDark,
          foregroundColor: SchoolTheme.textPrimary,
          elevation: 0,
          centerTitle: false,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
        ),
        drawerTheme: const DrawerThemeData(
          backgroundColor: SchoolTheme.surfaceDark,
          surfaceTintColor: Colors.transparent,
          elevation: 16,
        ),
        dialogTheme: DialogTheme(
          backgroundColor: SchoolTheme.surfaceDark,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: SchoolTheme.cardRadius,
            side: const BorderSide(color: SchoolTheme.borderSubtle, width: 1),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
        dividerTheme: const DividerThemeData(
          color: SchoolTheme.borderSubtle,
          thickness: 1,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: SchoolTheme.surfaceElevated,
          labelStyle: const TextStyle(color: SchoolTheme.textSecondary),
          hintStyle: const TextStyle(color: SchoolTheme.textMuted),
          border: OutlineInputBorder(
            borderRadius: SchoolTheme.inputRadius,
            borderSide: const BorderSide(color: SchoolTheme.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: SchoolTheme.inputRadius,
            borderSide: const BorderSide(color: SchoolTheme.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: SchoolTheme.inputRadius,
            borderSide: BorderSide(color: primaryColor, width: 1.5),
          ),
        ),
        textTheme: ThemeData.dark().textTheme.apply(
              fontFamily: 'Roboto',
              bodyColor: SchoolTheme.textPrimary,
              displayColor: SchoolTheme.textPrimary,
            ),
      ),
      home: authProvider.status == AuthStatus.authenticated
          ? const DashboardScreen()
          : const LoginScreen(),
    );
  }
}
