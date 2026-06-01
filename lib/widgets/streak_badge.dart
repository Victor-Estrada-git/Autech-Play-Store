// lib/widgets/streak_badge.dart
//
// Widget de racha de días reutilizable para:
//   · DashboardScreen
//   · StatsScreen
//   · LearningPathScreen
//
// Incluye animación de fuego al alcanzar hitos (10, 20, 30… días).

import 'dart:math' as math;
import 'package:flutter/material.dart';

// ─── Badge compacto (para top bar / stats row) ───────────────────────────────

class StreakBadge extends StatelessWidget {
  final int days;
  final bool compact;
  final Color? color;

  const StreakBadge({
    super.key,
    required this.days,
    this.compact = false,
    this.color,
  });

  Color get _streakColor {
    if (color != null) return color!;
    if (days >= 30) return const Color(0xFFEF4444); // rojo — llama grande
    if (days >= 20) return const Color(0xFFF97316); // naranja — fuego
    if (days >= 10) return const Color(0xFFFBBF24); // ámbar — caliente
    return const Color(0xFF60A5FA);                 // azul — inicio
  }

  String get _emoji {
    if (days >= 30) return '🔥';
    if (days >= 20) return '🔥';
    if (days >= 10) return '⚡';
    return '⭐';
  }

  @override
  Widget build(BuildContext context) {
    final c = _streakColor;

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(_emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 4),
          Text('$days', style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w900, color: c)),
          Text(' días', style: TextStyle(
              fontSize: 10, color: c.withValues(alpha: 0.8))),
        ]),
      );
    }

    // Versión completa para dashboard/stats
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.withValues(alpha: 0.15), c.withValues(alpha: 0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        Text(_emoji, style: const TextStyle(fontSize: 28)),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$days días', style: TextStyle(
              fontSize: 22, fontWeight: FontWeight.w900, color: c)),
          Text('Racha de actividad',
              style: TextStyle(fontSize: 11, color: c.withValues(alpha: 0.75))),
        ]),
      ]),
    );
  }
}

// ─── Overlay de animación de hito ────────────────────────────────────────────
// Uso: StreakMilestoneOverlay.show(context, days: 10);

class StreakMilestoneOverlay extends StatefulWidget {
  final int days;
  final VoidCallback? onDismiss;

  const StreakMilestoneOverlay({
    super.key,
    required this.days,
    this.onDismiss,
  });

  static Future<void> show(BuildContext context, {required int days}) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim, _) => StreakMilestoneOverlay(days: days),
      transitionBuilder: (ctx, anim, _, child) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
        child: FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  State<StreakMilestoneOverlay> createState() => _StreakMilestoneOverlayState();
}

class _StreakMilestoneOverlayState extends State<StreakMilestoneOverlay>
    with TickerProviderStateMixin {
  late AnimationController _fireCtrl;
  late AnimationController _particleCtrl;
  late Animation<double> _fireScale;
  late Animation<double> _particleProg;
  final _random = math.Random();

  @override
  void initState() {
    super.initState();

    _fireCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _particleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _fireScale = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _fireCtrl, curve: Curves.easeInOut),
    );
    _particleProg = Tween<double>(begin: 0, end: 1).animate(_particleCtrl);

    // Auto-dismiss después de 4 segundos
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _fireCtrl.dispose();
    _particleCtrl.dispose();
    super.dispose();
  }

  Color get _color {
    if (widget.days >= 30) return const Color(0xFFEF4444);
    if (widget.days >= 20) return const Color(0xFFF97316);
    return const Color(0xFFFBBF24);
  }

  String get _emoji => widget.days >= 20 ? '🔥' : '⚡';
  String get _title => '¡${widget.days} días de racha!';
  String get _subtitle {
    if (widget.days >= 30) return '¡Increíble! Llevas un mes sin parar 🏆';
    if (widget.days >= 20) return '¡Tres semanas seguidas! Eres imparable 💪';
    return '¡${widget.days} días consecutivos! Sigue así ⭐';
  }

  @override
  Widget build(BuildContext context) {
    final c = _color;
    return Center(
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Material(
          color: Colors.transparent,
          child: Stack(alignment: Alignment.center, children: [
            // Partículas
            AnimatedBuilder(
              animation: _particleProg,
              builder: (ctx, _) => CustomPaint(
                size: const Size(280, 280),
                painter: _ParticlePainter(
                    progress: _particleProg.value, color: c, random: _random),
              ),
            ),

            // Tarjeta principal
            Container(
              width: 280,
              padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(color: c.withValues(alpha: 0.35),
                      blurRadius: 40, spreadRadius: 2),
                ],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // Emoji animado
                ScaleTransition(
                  scale: _fireScale,
                  child: Text(_emoji, style: const TextStyle(fontSize: 64)),
                ),
                const SizedBox(height: 12),

                // Días
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [c, c.withValues(alpha: 0.7)],
                  ).createShader(bounds),
                  child: Text(
                    _title,
                    style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 8),

                Text(_subtitle,
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xFF64748B)),
                    textAlign: TextAlign.center),

                const SizedBox(height: 20),

                // Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.withValues(alpha: 0.3)),
                  ),
                  child: Text('Toca para continuar',
                      style: TextStyle(fontSize: 12, color: c,
                          fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ─── Painter de partículas ────────────────────────────────────────────────────

class _ParticlePainter extends CustomPainter {
  final double progress;
  final Color color;
  final math.Random random;

  static const _count = 18;
  static final _seeds =
      List.generate(_count, (i) => (i * 137.5) % 360); // golden angle

  _ParticlePainter(
      {required this.progress, required this.color, required this.random});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    for (int i = 0; i < _count; i++) {
      final phase  = (progress + i / _count) % 1.0;
      final angle  = _seeds[i] * math.pi / 180;
      final radius = 80 + phase * 60;
      final alpha  = (1 - phase).clamp(0.0, 1.0);
      final size2  = (2 + (1 - phase) * 5).clamp(1.0, 7.0);

      final x = cx + radius * math.cos(angle);
      final y = cy + radius * math.sin(angle);

      canvas.drawCircle(
        Offset(x, y),
        size2,
        Paint()..color = color.withValues(alpha: alpha * 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.progress != progress;
}