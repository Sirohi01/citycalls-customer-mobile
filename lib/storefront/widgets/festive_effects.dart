import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../store_theme.dart';

/// Draws a theme's animated decorations (snow, twinkling stars, confetti,
/// tricolour ribbons, sparkles) over whatever sits behind it. Pointer events
/// pass straight through. Freezes on one frame when the system asks for
/// reduced motion, and stops ticking when its tab is offstage (TickerMode).
class FestiveLayer extends StatefulWidget {
  final List<FestiveEffect> effects;
  final Color accent;

  /// Density multiplier — smaller areas (cards) use fewer particles.
  final double density;

  const FestiveLayer({
    super.key,
    required this.effects,
    required this.accent,
    this.density = 1,
  });

  @override
  State<FestiveLayer> createState() => _FestiveLayerState();
}

class _FestiveLayerState extends State<FestiveLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  bool get _drawable => widget.effects.any((e) => e != FestiveEffect.fairyLights);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant FestiveLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!_drawable || still) {
      _clock.stop();
      _clock.value = 0.35;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_drawable) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FestivePainter(
            clock: _clock,
            effects: widget.effects,
            accent: widget.accent,
            density: widget.density,
          ),
        ),
      ),
    );
  }
}

class _Particle {
  final double x, y, size, speed, phase, spin;
  final int colorIndex;
  const _Particle(this.x, this.y, this.size, this.speed, this.phase, this.spin,
      this.colorIndex);
}

List<_Particle> _particles(int seed, int count) {
  final r = math.Random(seed);
  return List.generate(
    count,
    (_) => _Particle(
      r.nextDouble(),
      r.nextDouble(),
      r.nextDouble(),
      0.6 + r.nextDouble() * 0.8,
      r.nextDouble() * math.pi * 2,
      r.nextDouble() * 2 - 1,
      r.nextInt(5),
    ),
  );
}

final _snow = _particles(7, 46);
final _stars = _particles(11, 16);
final _confetti = _particles(23, 40);
final _sparkles = _particles(31, 22);

class _FestivePainter extends CustomPainter {
  final Animation<double> clock;
  final List<FestiveEffect> effects;
  final Color accent;
  final double density;

  _FestivePainter({
    required this.clock,
    required this.effects,
    required this.accent,
    required this.density,
  }) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = clock.value;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final e in effects) {
      switch (e) {
        case FestiveEffect.snow:
          _paintSnow(canvas, size, t);
        case FestiveEffect.stars:
          _paintStars(canvas, size, t, Colors.white, _stars);
        case FestiveEffect.confetti:
          _paintConfetti(canvas, size, t);
        case FestiveEffect.tricolor:
          _paintTricolor(canvas, size, t);
        case FestiveEffect.sparkles:
          _paintStars(canvas, size, t, accent, _sparkles, warm: true);
        case FestiveEffect.fairyLights:
          break; // drawn by FestiveLights as its own strip
      }
    }
    canvas.restore();
  }

  int _count(int n) => (n * density).round().clamp(4, n);

  void _paintSnow(Canvas canvas, Size size, double t) {
    final paint = Paint();
    for (final p in _snow.take(_count(_snow.length))) {
      final y = ((p.y + t * p.speed * 1.4) % 1.0) * (size.height + 8) - 4;
      final x = p.x * size.width + math.sin(t * math.pi * 4 + p.phase) * 8;
      final r = 0.9 + p.size * 1.9;
      paint.color = Colors.white.withValues(alpha: 0.35 + p.size * 0.5);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _paintStars(Canvas canvas, Size size, double t, Color color,
      List<_Particle> source,
      {bool warm = false}) {
    final paint = Paint();
    for (final p in source.take(_count(source.length))) {
      final twinkle =
          (math.sin(t * math.pi * 2 * (2 + p.speed * 2) + p.phase) + 1) / 2;
      final alpha = warm ? twinkle : 0.25 + twinkle * 0.75;
      if (alpha < 0.05) continue;
      final c = Offset(p.x * size.width, p.y * size.height);
      final r = (warm ? 2.0 : 1.6) + p.size * (warm ? 3.4 : 2.6);
      paint.color = color.withValues(alpha: alpha * (warm ? 0.9 : 0.85));
      final path = Path()
        ..moveTo(c.dx, c.dy - r * 1.6)
        ..quadraticBezierTo(c.dx, c.dy, c.dx + r * 1.6, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r * 1.6)
        ..quadraticBezierTo(c.dx, c.dy, c.dx - r * 1.6, c.dy)
        ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r * 1.6)
        ..close();
      canvas.drawPath(path, paint);
      if (!warm && p.size > 0.7) {
        paint.color = color.withValues(alpha: alpha * 0.18);
        canvas.drawCircle(c, r * 2.4, paint);
      }
    }
  }

  void _paintConfetti(Canvas canvas, Size size, double t) {
    final colors = [
      accent,
      const Color(0xFFFF6FB5),
      const Color(0xFF5BE0FF),
      Colors.white,
      const Color(0xFFB98CFF),
    ];
    final paint = Paint();
    for (final p in _confetti.take(_count(_confetti.length))) {
      final y = ((p.y + t * p.speed) % 1.0) * (size.height + 12) - 6;
      final x = p.x * size.width + math.sin(t * math.pi * 6 + p.phase) * 10;
      paint.color = colors[p.colorIndex].withValues(alpha: 0.85);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + t * math.pi * 8 * p.spin);
      final w = 3 + p.size * 4;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.45),
            const Radius.circular(1)),
        paint,
      );
      canvas.restore();
    }
  }

  void _paintTricolor(Canvas canvas, Size size, double t) {
    const bands = [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)];
    final w = size.width;
    final base = size.height / 2 + 7;
    for (var i = 0; i < 3; i++) {
      final path = Path();
      final y0 = base - (2 - i) * 7.0;
      path.moveTo(0, y0);
      for (double x = 0; x <= w; x += 6) {
        final y = y0 +
            math.sin((x / w) * math.pi * 2 + t * math.pi * 2 + i * 0.5) * 5;
        path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = bands[i].withValues(alpha: 0.55),
      );
    }
    // Faint, slowly turning Ashoka Chakra.
    final radius = math.min(30.0, size.height * 0.42);
    final center = Offset(w / 2, size.height / 2);
    final chakra = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFF0B2F6B);
    canvas.drawCircle(center, radius + 3, Paint()..color = Colors.white);
    canvas.drawCircle(center, radius, chakra);
    canvas.drawCircle(center, 4, chakra);
    for (var s = 0; s < 24; s++) {
      final a = s * math.pi / 12 + t * math.pi * 2;
      canvas.drawLine(
        center + Offset(math.cos(a), math.sin(a)) * 4,
        center + Offset(math.cos(a), math.sin(a)) * radius,
        chakra,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FestivePainter old) =>
      old.effects != effects || old.accent != accent || old.density != density;
}

/// A string of glowing bulbs that sags between pins — Christmas / Diwali
/// lights used as a divider between header blocks.
class FestiveLights extends StatefulWidget {
  final double height;
  final List<Color>? colors;
  const FestiveLights({super.key, this.height = 26, this.colors});

  @override
  State<FestiveLights> createState() => _FestiveLightsState();
}

class _FestiveLightsState extends State<FestiveLights>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _clock.stop();
      _clock.value = 0.5;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _LightsPainter(
                _clock,
                widget.colors ??
                    const [
                      Color(0xFFFF4D4D),
                      Color(0xFFFFD34D),
                      Color(0xFF4DFF88),
                      Color(0xFF4DC3FF),
                    ],
              ),
            ),
          ),
        ),
      );
}

class _LightsPainter extends CustomPainter {
  final Animation<double> clock;
  final List<Color> colors;
  _LightsPainter(this.clock, this.colors) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    const sags = 3;
    final seg = size.width / sags;
    final top = 3.0;
    final depth = size.height - 10;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF2B2B2B).withValues(alpha: 0.55);
    final path = Path()..moveTo(0, top);
    for (var i = 0; i < sags; i++) {
      final x0 = i * seg;
      path.quadraticBezierTo(x0 + seg / 2, top + depth * 2, x0 + seg, top);
    }
    canvas.drawPath(path, wire);

    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    const bulbs = 22;
    final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final bulb = Paint();
    for (var i = 0; i < bulbs; i++) {
      final pos = m.getTangentForOffset(m.length * (i + 0.5) / bulbs)?.position;
      if (pos == null) continue;
      final color = colors[i % colors.length];
      final on = ((clock.value * 3 + i * 0.37) % 1.0) > 0.25;
      final p = pos + const Offset(0, 4);
      glow.color = color.withValues(alpha: on ? 0.75 : 0.2);
      canvas.drawCircle(p, 5, glow);
      bulb.color = on ? color : color.withValues(alpha: 0.55);
      canvas.drawOval(Rect.fromCenter(center: p, width: 5, height: 7), bulb);
    }
  }

  @override
  bool shouldRepaint(covariant _LightsPainter old) => old.colors != colors;
}

/// Ornate frame for seasonal panels: a thin border with a scalloped crest
/// and small pearls, painted in the theme's panel-border colour.
class ScallopFramePainter extends CustomPainter {
  final Color color;
  final Color fill;
  final Color gem;
  ScallopFramePainter(
      {required this.color, required this.fill, required this.gem});

  @override
  void paint(Canvas canvas, Size size) {
    const crest = 18.0;
    final w = size.width;
    final path = Path()
      ..moveTo(0, crest + 10)
      ..quadraticBezierTo(0, crest, 12, crest)
      ..lineTo(w * 0.28, crest)
      ..cubicTo(w * 0.36, crest, w * 0.40, 0, w * 0.5, 0)
      ..cubicTo(w * 0.60, 0, w * 0.64, crest, w * 0.72, crest)
      ..lineTo(w - 12, crest)
      ..quadraticBezierTo(w, crest, w, crest + 10)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final edge = Path()
      ..moveTo(0, crest + 26)
      ..lineTo(0, crest + 10)
      ..quadraticBezierTo(0, crest, 12, crest)
      ..lineTo(w * 0.28, crest)
      ..cubicTo(w * 0.36, crest, w * 0.40, 0, w * 0.5, 0)
      ..cubicTo(w * 0.60, 0, w * 0.64, crest, w * 0.72, crest)
      ..lineTo(w - 12, crest)
      ..quadraticBezierTo(w, crest, w, crest + 10)
      ..lineTo(w, crest + 26);
    canvas.drawPath(edge, line);
    // Inner hairline echoing the crest.
    final inner = Path()
      ..moveTo(18, crest + 6)
      ..lineTo(w * 0.29, crest + 6)
      ..cubicTo(w * 0.37, crest + 6, w * 0.41, 6, w * 0.5, 6)
      ..cubicTo(w * 0.59, 6, w * 0.63, crest + 6, w * 0.71, crest + 6)
      ..lineTo(w - 18, crest + 6);
    canvas.drawPath(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = color.withValues(alpha: 0.6));
    final pearl = Paint()..color = color;
    final pearlFill = Paint()..color = gem;
    for (final x in [10.0, w - 10]) {
      canvas.drawCircle(Offset(x, crest + 2), 6, pearl);
      canvas.drawCircle(Offset(x, crest + 2), 3.6, pearlFill);
    }
  }

  @override
  bool shouldRepaint(covariant ScallopFramePainter old) =>
      old.color != color || old.fill != fill || old.gem != gem;
}
