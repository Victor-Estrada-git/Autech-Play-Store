import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';

// ── Datos de cada medalla ──────────────────────────────────────────────────────

const _kMedalData = [
  (unitNum: '0',    title: 'Unidad\nCero',            asset: 'assets/images/medals/m_u0.png', color: Color(0xFFB45309)),
  (unitNum: 'I',    title: 'Cadenas y\nLenguajes',   asset: 'assets/images/medals/m_u1.png', color: Color(0xFF4F46E5)),
  (unitNum: 'II',   title: 'Autómatas\nFinitos',      asset: 'assets/images/medals/m_u2.png', color: Color(0xFF0EA5E9)),
  (unitNum: 'III',  title: 'AFN y\nSimplificación',   asset: 'assets/images/medals/m_u3.png', color: Color(0xFF10B981)),
  (unitNum: 'IV',   title: 'Expresiones\nRegulares',  asset: 'assets/images/medals/m_u4.png', color: Color(0xFFF59E0B)),
  (unitNum: 'V',    title: 'Gramáticas\nCFL',         asset: 'assets/images/medals/m_u5.png', color: Color(0xFFEC4899)),
  (unitNum: 'VI',   title: 'Autómatas\ncon Pila',     asset: 'assets/images/medals/m_u6.png', color: Color(0xFFF97316)),
  (unitNum: 'VII',  title: 'Máquinas\nde Turing',     asset: 'assets/images/medals/m_u7.png', color: Color(0xFF8B5CF6)),
  (unitNum: 'VIII', title: 'Computabilidad',           asset: 'assets/images/medals/m_u8.png', color: Color(0xFF64748B)),
];

// Matriz de conversión a escala de grises (NTSC)
const _kGrayscaleMatrix = <double>[
  0.2126, 0.7152, 0.0722, 0.0, 0.0,
  0.2126, 0.7152, 0.0722, 0.0, 0.0,
  0.2126, 0.7152, 0.0722, 0.0, 0.0,
  0.0,    0.0,    0.0,    1.0, 0.0,
];

// ─────────────────────────────────────────────────────────────────────────────

class MedalScreen extends StatefulWidget {
  /// Lista de 8 booleans: true si esa unidad está completada (progress >= 1.0)
  final List<bool> earnedMedals;
  const MedalScreen({super.key, required this.earnedMedals});

  @override
  State<MedalScreen> createState() => _MedalScreenState();
}

class _MedalScreenState extends State<MedalScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerCtrl;

  int get _earnedCount => widget.earnedMedals.where((e) => e).length;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(vsync: this,
        duration: const Duration(seconds: 2))..repeat();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0B2A),
      body: LayoutBuilder(builder: (context, constraints) => Stack(children: [
        // Fondo estrellado — SizedBox con tamaño explícito
        SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: CustomPaint(painter: _StarsBg()),
        ),

        // Contenido principal con altura definida
        Positioned.fill(child: SafeArea(child: Column(children: [
          // ── Header ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white70, size: 16),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Mi Medallero', style: TextStyle(fontSize: 22,
                    fontWeight: FontWeight.w900, color: Colors.white)),
                Text('Completa cada unidad para ganar tus medallas',
                    style: TextStyle(fontSize: 12, color: Colors.white54)),
              ])),
            ]),
          ),

          // ── Barra de progreso de medallas ──────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [const Color(0xFF1E1B4B), const Color(0xFF312E81).withValues(alpha: 0.8)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Row(children: [
                // Medallas ganadas
                // Ícono de medalla simple (evita Stack sin bounds)
                if (_earnedCount > 0) ...[
                  const Icon(Icons.workspace_premium_rounded,
                      color: Color(0xFFFFD700), size: 32),
                  const SizedBox(width: 8),
                ],
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$_earnedCount / 9 medallas',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 6),
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(
                    value: _earnedCount / 9,
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFFFD700)),
                    minHeight: 6,
                  )),
                ])),
                const SizedBox(width: 10),
                Text('${(_earnedCount / 9 * 100).toInt()}%',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFFD700))),
              ]),
            ),
          ),

          // ── Grid de medallas ───────────────────────────────────────────
          Expanded(child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.85,
            ),
            itemCount: 9,
            itemBuilder: (_, i) => _MedalCard(
              medal: _kMedalData[i],
              earned: widget.earnedMedals.length > i ? widget.earnedMedals[i] : false,
              shimmerAnim: _shimmerCtrl,
              index: i,
            ),
          )),
        ]))),  // Positioned.fill close
      ])), // LayoutBuilder close
    );
  }
}

// ─── Tarjeta individual de medalla ────────────────────────────────────────────

class _MedalCard extends StatelessWidget {
  final ({String unitNum, String title, String asset, Color color}) medal;
  final bool earned;
  final Animation<double> shimmerAnim;
  final int index;

  const _MedalCard({
    required this.medal, required this.earned,
    required this.shimmerAnim, required this.index,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      decoration: BoxDecoration(
        color: earned
            ? medal.color.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: earned
              ? medal.color.withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.08),
          width: earned ? 1.5 : 1,
        ),
        boxShadow: earned ? [
          BoxShadow(color: medal.color.withValues(alpha: 0.3),
              blurRadius: 16, offset: const Offset(0, 4)),
        ] : [],
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        // Imagen de la medalla
        SizedBox(
          width: 110, height: 110,
          child: earned
              ? _EarnedMedalImage(asset: medal.asset, shimmerAnim: shimmerAnim)
              : _GrayscaleMedalImage(asset: medal.asset),
        ),

        const SizedBox(height: 8),

        // Número de unidad
        Text('UNIDAD ${medal.unitNum}',
            style: TextStyle(
              fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.0,
              color: earned ? medal.color : Colors.white30,
            )),
        const SizedBox(height: 2),

        // Título
        Text(medal.title, textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, height: 1.3,
              color: earned ? Colors.white : Colors.white38,
            )),

        const SizedBox(height: 8),

        // Badge de estado
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: earned
                ? const Color(0xFFFFD700).withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              earned ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded,
              size: 12,
              color: earned ? const Color(0xFFFFD700) : Colors.white24,
            ),
            const SizedBox(width: 4),
            Text(
              earned ? '¡Ganada!' : 'Bloqueada',
              style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700,
                color: earned ? const Color(0xFFFFD700) : Colors.white24,
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ─── Imagen en escala de grises ───────────────────────────────────────────────

class _GrayscaleMedalImage extends StatelessWidget {
  final String asset;
  const _GrayscaleMedalImage({required this.asset});

  @override
  Widget build(BuildContext context) => ColorFiltered(
    colorFilter: const ColorFilter.matrix(_kGrayscaleMatrix),
    child: Opacity(
      opacity: 0.45,
      child: Image.asset(asset, fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.workspace_premium_rounded,
              size: 60, color: Colors.white24)),
    ),
  );
}

// ─── Imagen a color con shimmer ───────────────────────────────────────────────

class _EarnedMedalImage extends StatelessWidget {
  final String asset;
  final Animation<double> shimmerAnim;
  const _EarnedMedalImage({required this.asset, required this.shimmerAnim});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: shimmerAnim,
    builder: (_, child) => Stack(alignment: Alignment.center, children: [
      // Halo de brillo pulsante
      Opacity(
        opacity: (math.sin(shimmerAnim.value * math.pi * 2) * 0.3 + 0.4).clamp(0.0, 1.0),
        child: Container(
          width: 100, height: 100,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              Color(0x44FFD700), Colors.transparent,
            ]),
          ),
        ),
      ),
      child!,
    ]),
    child: Image.asset(asset, fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Icon(Icons.workspace_premium_rounded,
            size: 60, color: Color(0xFFFFD700))),
  );
}

// ─── Overlay de medalla ganada ────────────────────────────────────────────────

class MedalEarnedOverlay extends StatefulWidget {
  final int unitIndex;
  final VoidCallback onDismiss;
  const MedalEarnedOverlay({super.key, required this.unitIndex, required this.onDismiss});

  @override
  State<MedalEarnedOverlay> createState() => _MedalEarnedOverlayState();
}

class _MedalEarnedOverlayState extends State<MedalEarnedOverlay>
    with TickerProviderStateMixin {
  late AnimationController _scaleCtrl, _particleCtrl;
  late Animation<double> _scale, _opacity, _particle;
  // Lazy: creado solo cuando se reproduce el sonido de medalla
  AudioPlayer? _player;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _scale   = CurvedAnimation(parent: _scaleCtrl, curve: Curves.elasticOut);
    _opacity = Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(parent: _scaleCtrl, curve: const Interval(0, 0.3)));

    _particleCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat();
    _particle = _particleCtrl;

    _scaleCtrl.forward();
    _playMedalSound();

    // Auto-dismiss tras 4 segundos
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    _particleCtrl.dispose();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _playMedalSound() async {
    // Pequeño delay: asegura que la animación empiece antes del sonido
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    try {
      _player ??= AudioPlayer();
      await _player!.play(AssetSource('sounds/medals/medal.mp3'));
    } catch (e) {
      debugPrint('[MedalOverlay] sound error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final medal = _kMedalData[widget.unitIndex.clamp(0, 8)];

    return GestureDetector(
      onTap: widget.onDismiss,
      child: Material(
        color: Colors.black.withValues(alpha: 0.82),
        child: Stack(children: [
          // Partículas decorativas
          AnimatedBuilder(
            animation: _particle,
            builder: (_, _) => CustomPaint(
              painter: _ParticlePainter(t: _particle.value, color: medal.color),
              child: const SizedBox.expand(),
            ),
          ),

          // Contenido centrado
          Center(child: FadeTransition(
            opacity: _opacity,
            child: ScaleTransition(
              scale: _scale,
              child: Container(
                margin: const EdgeInsets.all(32),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0B2A),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: medal.color.withValues(alpha: 0.5), width: 2),
                  boxShadow: [
                    BoxShadow(color: medal.color.withValues(alpha: 0.4),
                        blurRadius: 40, spreadRadius: 4),
                    BoxShadow(color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                        blurRadius: 60, spreadRadius: 8),
                  ],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // Destellos encima
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AnimatedBuilder(
                      animation: _particle,
                      builder: (_, _) => Transform.rotate(
                        angle: _particle.value * math.pi * 2,
                        child: const Text('✦', style: TextStyle(fontSize: 20, color: Color(0xFFFFD700))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('✦', style: TextStyle(fontSize: 12, color: Color(0xFFFFD700))),
                    const SizedBox(width: 8),
                    AnimatedBuilder(
                      animation: _particle,
                      builder: (_, _) => Transform.rotate(
                        angle: -_particle.value * math.pi * 2,
                        child: const Text('✦', style: TextStyle(fontSize: 20, color: Color(0xFFFFD700))),
                      ),
                    ),
                  ]),

                  const SizedBox(height: 16),

                  // Etiqueta
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
                    ),
                    child: const Text('🏆  ¡MEDALLA GANADA!',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900,
                            color: Color(0xFFFFD700), letterSpacing: 1)),
                  ),

                  const SizedBox(height: 20),

                  // Imagen de la medalla (grande y brillante)
                  AnimatedBuilder(
                    animation: _particle,
                    builder: (_, child) => Transform.scale(
                      scale: 1 + math.sin(_particle.value * math.pi * 2) * 0.04,
                      child: child,
                    ),
                    child: SizedBox(
                      width: 160, height: 160,
                      child: Stack(alignment: Alignment.center, children: [
                        // Halo de color
                        Container(
                          width: 160, height: 160,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [
                              medal.color.withValues(alpha: 0.3),
                              Colors.transparent,
                            ]),
                          ),
                        ),
                        Image.asset(medal.asset, fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                                Icons.workspace_premium_rounded,
                                size: 100, color: Color(0xFFFFD700))),
                      ]),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Nombre de la unidad
                  Text('UNIDAD ${medal.unitNum}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                          letterSpacing: 1.2, color: medal.color)),
                  const SizedBox(height: 4),
                  Text(medal.title.replaceAll('\n', ' '),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900,
                          color: Colors.white)),

                  const SizedBox(height: 20),

                  // Mensaje motivacional
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: medal.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      '¡Completaste la unidad al 100%! Esta medalla es tuya para siempre. 🎉',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.white70, height: 1.4),
                    ),
                  ),

                  const SizedBox(height: 16),

                  TextButton(
                    onPressed: widget.onDismiss,
                    child: Text('¡Gracias!', style: TextStyle(
                        color: medal.color, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          )),
        ]),
      ),
    );
  }
}

// ─── Painter de partículas ────────────────────────────────────────────────────

class _ParticlePainter extends CustomPainter {
  final double t;
  final Color color;
  const _ParticlePainter({required this.t, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(42);
    final paint = Paint();
    for (int i = 0; i < 30; i++) {
      final angle  = rng.nextDouble() * math.pi * 2;
      final dist   = (rng.nextDouble() * 0.5 + 0.1) * size.shortestSide / 2;
      final phase  = rng.nextDouble();
      final animT  = (t + phase) % 1.0;
      final alpha  = (math.sin(animT * math.pi) * 0.8).clamp(0.0, 1.0);
      final cx     = size.width / 2 + math.cos(angle + t * math.pi) * dist;
      final cy     = size.height / 2 + math.sin(angle + t * math.pi) * dist;
      final r      = rng.nextDouble() * 3 + 1;

      paint.color = (i % 3 == 0 ? const Color(0xFFFFD700) : color).withValues(alpha: alpha);
      canvas.drawCircle(Offset(cx, cy), r, paint);
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter o) => o.t != t;
}

// ─── Fondo de estrellas ───────────────────────────────────────────────────────

class _StarsBg extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(77);
    final paint = Paint();
    for (int i = 0; i < 80; i++) {
      final x  = rng.nextDouble() * size.width;
      final y  = rng.nextDouble() * size.height;
      final r  = rng.nextDouble() * 1.5 + 0.3;
      final op = rng.nextDouble() * 0.4 + 0.1;
      paint.color = Colors.white.withValues(alpha: op);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }
  @override bool shouldRepaint(_) => false;
}