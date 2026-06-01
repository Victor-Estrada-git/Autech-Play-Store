// lib/general/splash_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../services/supabase_services.dart';
import '../theme.dart';
import 'auth_screen.dart';
import '../layout/main_layout.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade, _scale;

  @override
  void initState() {
    super.initState();
    _ctrl  = AnimationController(vsync: this,
        duration: const Duration(milliseconds: 1200));
    _fade  = Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeIn));
    _scale = Tween<double>(begin: 0.7, end: 1).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut));
    _ctrl.forward();
    Timer(const Duration(seconds: 2), _navigate);
  }

  Future<void> _navigate() async {
    if (!mounted) return;
    final user = SupabaseService.instance.currentUser;
    if (user == null) { _goTo(const AuthScreen()); return; }
    try {
      await SupabaseService.instance.getUserData(user.id);
      _goTo(const MainLayout());
    } catch (_) {
      _goTo(const AuthScreen());
    }
  }

  void _goTo(Widget page) {
    if (!mounted) return;
    Navigator.pushReplacement(context, PageRouteBuilder(
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (context, a, secondaryAnim, child) => FadeTransition(opacity: a, child: child),
      transitionDuration: const Duration(milliseconds: 500),
    ));
  }

  @override void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0F1923),
    body: Center(
      child: FadeTransition(opacity: _fade, child: ScaleTransition(scale: _scale,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(shape: BoxShape.circle,
              border: Border.all(color: AppColors.primary, width: 3),
              boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.4),
                  blurRadius: 30, spreadRadius: 5)],
            ),
            child: Image.asset('assets/images/logo_log.png', width: 64, height: 64),
          ),
          const SizedBox(height: 32),
          const Text('AUTECH', style: TextStyle(color: Colors.white, fontSize: 36,
              fontWeight: FontWeight.w800, letterSpacing: 6)),
          const SizedBox(height: 8),
          const Text('Teoría de la Computación',
              style: TextStyle(color: AppColors.textHint, fontSize: 14, letterSpacing: 1)),
          const SizedBox(height: 50),
          SizedBox(width: 120, child: LinearProgressIndicator(
            backgroundColor: Colors.white12,
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            borderRadius: BorderRadius.circular(4), minHeight: 3,
          )),
        ]),
      )),
    ),
  );
}