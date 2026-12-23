import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/clientes_screen.dart';
import 'screens/nuevo_prestamo_screen.dart';
import 'screens/historial_screen.dart';
import 'screens/perfil_screen.dart';
import 'services/cartera_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CarteraService().cargarSesion();
  runApp(const LoanFlowApp());
}

class LoanFlowApp extends StatefulWidget {
  const LoanFlowApp({super.key});

  @override
  State<LoanFlowApp> createState() => _LoanFlowAppState();
}

class _LoanFlowAppState extends State<LoanFlowApp> {
  final _cartera = CarteraService();
  final _navigatorKey = GlobalKey<NavigatorState>();
  late bool _habiaSesion;
  late final Widget _inicio;

  @override
  void initState() {
    super.initState();
    _habiaSesion = _cartera.tieneSesionActiva;
    _inicio = _habiaSesion
        ? MainLayout(userRole: _cartera.rolUsuario)
        : const LoginScreen();
    _cartera.addListener(_revisarSesion);
  }

  @override
  void dispose() {
    _cartera.removeListener(_revisarSesion);
    super.dispose();
  }

  // Si la sesión se cierra o vence, vuelve al login desde cualquier pantalla
  void _revisarSesion() {
    final haySesion = _cartera.tieneSesionActiva;
    if (_habiaSesion && !haySesion) {
      _navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
    _habiaSesion = haySesion;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LoanFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: CarteraService.messengerKey,
      home: _inicio,
    );
  }
}

class MainLayout extends StatefulWidget {
  final String userRole;
  const MainLayout({super.key, required this.userRole});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isDesktopOrTablet = MediaQuery.of(context).size.width >= 768;

    final screens = [
      DashboardScreen(userRole: widget.userRole),
      const ClientesScreen(),
      const NuevoPrestamoScreen(),
      const HistorialScreen(),
      PerfilScreen(userRole: widget.userRole),
    ];

    return Scaffold(
      body: Row(
        children: [
          if (isDesktopOrTablet)
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              extended: MediaQuery.of(context).size.width >= 1100,
              backgroundColor: Colors.white,
              selectedIconTheme:
                  const IconThemeData(color: AppColors.primaryEmerald),
              selectedLabelTextStyle: const TextStyle(
                color: AppColors.primaryEmerald,
                fontWeight: FontWeight.bold,
              ),
              destinations: const [
                NavigationRailDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: Text('Inicio')),
                NavigationRailDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people),
                    label: Text('Clientes')),
                NavigationRailDestination(
                    icon: Icon(Icons.add_card_outlined),
                    selectedIcon: Icon(Icons.add_card),
                    label: Text('Nuevo Préstamo')),
                NavigationRailDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: Text('Historial')),
                NavigationRailDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: Text('Perfil')),
              ],
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: screens[_selectedIndex],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktopOrTablet
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              backgroundColor: Colors.white,
              indicatorColor: AppColors.primaryEmerald.withValues(alpha: 0.15),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon:
                        Icon(Icons.dashboard, color: AppColors.primaryEmerald),
                    label: 'Inicio'),
                NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon:
                        Icon(Icons.people, color: AppColors.primaryEmerald),
                    label: 'Clientes'),
                NavigationDestination(
                    icon: Icon(Icons.add_card_outlined),
                    selectedIcon:
                        Icon(Icons.add_card, color: AppColors.primaryEmerald),
                    label: 'Préstamo'),
                NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month,
                        color: AppColors.primaryEmerald),
                    label: 'Historial'),
                NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon:
                        Icon(Icons.person, color: AppColors.primaryEmerald),
                    label: 'Perfil'),
              ],
            ),
    );
  }
}