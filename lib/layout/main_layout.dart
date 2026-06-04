// lib/layout/main_layout.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../panels/alumno/dashboard_screen.dart';
import '../simulador/simulator_screen.dart';
import '../panels/alumno/learning_path_screen.dart';
import '../panels/alumno/stats_screen.dart';
import '../panels/alumno/settings_screen.dart';
import '../theme.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});
  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _index = 0;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      DashboardScreen(onNavigate: _setIndex),
      const SimulatorScreen(),
      const LearningPathScreen(),
      const StatsScreen(),
      const SettingsScreen(),
    ];
  }

  void _setIndex(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10, offset: const Offset(0, -3))],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavItem(icon: Icons.home_rounded,       label: 'Inicio',    idx: 0, current: _index, onTap: _setIndex),
                _NavItem(icon: Icons.memory_rounded,     label: 'Simular',   idx: 1, current: _index, onTap: _setIndex),
                _NavItem(icon: Icons.school_rounded,     label: 'Aprender',  idx: 2, current: _index, onTap: _setIndex),
                _NavItem(icon: Icons.bar_chart_rounded,  label: 'Progreso',  idx: 3, current: _index, onTap: _setIndex),
                _NavItem(icon: Icons.person_rounded,     label: 'Perfil',    idx: 4, current: _index, onTap: _setIndex),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int idx, current;
  final void Function(int) onTap;
  const _NavItem({required this.icon, required this.label,
      required this.idx, required this.current, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final active = idx == current;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap(idx);
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 24,
              color: active ? AppColors.primary : AppColors.textHint),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  color: active ? AppColors.primary : AppColors.textHint)),
        ]),
      ),
    );
  }
}
