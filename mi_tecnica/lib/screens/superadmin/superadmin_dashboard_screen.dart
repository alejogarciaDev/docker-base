import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/school_theme.dart';
import '../../providers/auth_provider.dart';

class SuperadminDashboardScreen extends StatefulWidget {
  const SuperadminDashboardScreen({super.key});

  @override
  State<SuperadminDashboardScreen> createState() => _SuperadminDashboardScreenState();
}

class _SuperadminDashboardScreenState extends State<SuperadminDashboardScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isMobile = MediaQuery.of(context).size.width < 500;

    return Scaffold(
      backgroundColor: isDark ? SchoolTheme.bgDark : const Color(0xFFF3F4F6),
      appBar: AppBar(
        title: const Text('Super Admin Central', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: isDark ? SchoolTheme.surfaceDark : SchoolTheme.primaryBlueDark,
        foregroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: isDark ? SchoolTheme.borderSubtle : Colors.black12,
            height: 1,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: SchoolTheme.danger),
            tooltip: 'Cerrar Sesión',
            onPressed: () async {
              await auth.logout();
            },
          ),
        ],
      ),
      bottomNavigationBar: isMobile
          ? NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (int index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
              backgroundColor: isDark ? SchoolTheme.surfaceDark : Colors.white,
              indicatorColor: SchoolTheme.electricBlue.withOpacity(0.25),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded, color: SchoolTheme.electricCyan),
                  label: 'Colegios',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline),
                  selectedIcon: Icon(Icons.people_rounded, color: SchoolTheme.electricCyan),
                  label: 'Admins',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded, color: SchoolTheme.electricCyan),
                  label: 'Ajustes',
                ),
              ],
            )
          : null,
      body: SafeArea(
        top: false,
        bottom: true,
        child: isMobile
            ? _buildBody(isDark)
            : Row(
                children: [
                  NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (int index) {
                      setState(() {
                        _selectedIndex = index;
                      });
                    },
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: isDark ? SchoolTheme.surfaceElevated : Colors.white,
                    selectedIconTheme: const IconThemeData(color: SchoolTheme.electricCyan),
                    unselectedIconTheme: IconThemeData(color: isDark ? SchoolTheme.textSecondary : Colors.grey),
                    selectedLabelTextStyle: const TextStyle(
                      color: SchoolTheme.electricCyan,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    unselectedLabelTextStyle: TextStyle(
                      color: isDark ? SchoolTheme.textSecondary : Colors.grey.shade600,
                      fontSize: 12,
                    ),
                    indicatorColor: SchoolTheme.electricBlue.withOpacity(0.2),
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard_rounded),
                        label: Text('Colegios'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.people_outline),
                        selectedIcon: Icon(Icons.people_rounded),
                        label: Text('Admins'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.settings_outlined),
                        selectedIcon: Icon(Icons.settings_rounded),
                        label: Text('Ajustes'),
                      ),
                    ],
                  ),
                  VerticalDivider(
                    thickness: 1,
                    width: 1,
                    color: isDark ? SchoolTheme.borderSubtle : Colors.grey.shade300,
                  ),
                  Expanded(
                    child: _buildBody(isDark),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    switch (_selectedIndex) {
      case 0:
        return Center(
          child: Text(
            'Gestión de Colegios (Alta/Baja/Modificación)\nPróximamente...',
            textAlign: TextAlign.center,
            style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black87),
          ),
        );
      case 1:
        return Center(
          child: Text(
            'Gestión de Administradores de Colegios\nPróximamente...',
            textAlign: TextAlign.center,
            style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black87),
          ),
        );
      case 2:
        return Center(
          child: Text(
            'Configuración Global y Estadísticas\nPróximamente...',
            textAlign: TextAlign.center,
            style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black87),
          ),
        );
      default:
        return Center(
          child: Text(
            'Seleccione una opción',
            style: TextStyle(color: isDark ? SchoolTheme.textSecondary : Colors.black87),
          ),
        );
    }
  }
}
