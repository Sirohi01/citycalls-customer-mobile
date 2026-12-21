import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../store_theme.dart';

/// Draws a theme's animated decorations (snow, twinkling stars, confetti,
/// tricolour ribbons, sparkles, flower petals, kites, a crescent moon,
/// fireworks, diyas, balloons, hearts, lanterns, gulal and a marigold toran)
/// over whatever sits behind it. Pointer events pass straight through.
///
/// Every motion is a whole number of cycles per 14 s loop, so nothing jumps
/// when the clock wraps around. Freezes on one frame when the system asks for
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

  bool get _drawable =>
      widget.effects.any((e) => e != FestiveEffect.fairyLights);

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
  const _Particle(
    this.x,
    this.y,
    this.size,
    this.speed,
    this.phase,
    this.spin,
    this.colorIndex,
  );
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
final _petals = _particles(41, 26);
final _kites = _particles(53, 6);
final _bursts = _particles(67, 5);
final _balloons = _particles(79, 9);
final _hearts = _particles(83, 14);
final _lanterns = _particles(89, 5);
final _gulal = _particles(97, 8);

double _frac(double v) => v - v.floorToDouble();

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
        case FestiveEffect.petals:
          _paintPetals(canvas, size, t);
        case FestiveEffect.kites:
          _paintKites(canvas, size, t);
        case FestiveEffect.crescent:
          _paintCrescent(canvas, size, t);
        case FestiveEffect.fireworks:
          _paintFireworks(canvas, size, t);
        case FestiveEffect.diyas:
          _paintDiyas(canvas, size, t);
        case FestiveEffect.balloons:
          _paintBalloons(canvas, size, t);
        case FestiveEffect.hearts:
          _paintHearts(canvas, size, t);
        case FestiveEffect.lanterns:
          _paintLanterns(canvas, size, t);
        case FestiveEffect.gulal:
          _paintGulal(canvas, size, t);
        case FestiveEffect.garland:
          _paintGarland(canvas, size, t);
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

  void _paintStars(
    Canvas canvas,
    Size size,
    double t,
    Color color,
    List<_Particle> source, {
    bool warm = false,
  }) {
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
          const Radius.circular(1),
        ),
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
        final y =
            y0 +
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

  // Marigold and rose petals drifting down, turning as they fall.
  void _paintPetals(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFFF8F00),
      Color(0xFFFFC107),
      Color(0xFFF4511E),
      Color(0xFFEC407A),
      Color(0xFFFFE082),
    ];
    final paint = Paint();
    for (final p in _petals.take(_count(_petals.length))) {
      final laps = 1 + p.colorIndex % 2;
      final y = _frac(p.y + t * laps) * (size.height + 16) - 8;
      final x = p.x * size.width + math.sin(t * math.pi * 4 + p.phase) * 14;
      final w = 3.5 + p.size * 4.5;
      paint.color = colors[p.colorIndex].withValues(alpha: 0.88);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + t * math.pi * 4 * p.spin.sign);
      final petal = Path()
        ..moveTo(0, -w)
        ..quadraticBezierTo(w * 0.75, -w * 0.15, 0, w * 0.65)
        ..quadraticBezierTo(-w * 0.75, -w * 0.15, 0, -w)
        ..close();
      canvas.drawPath(petal, paint);
      canvas.restore();
    }
  }

  // Patangs gliding across the sky, bobbing on their strings.
  void _paintKites(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFE8452C),
      Color(0xFFFFC83D),
      Color(0xFF7C4DFF),
      Color(0xFF00BFA5),
      Color(0xFFFF4081),
    ];
    final string = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.28);
    final tail = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.6);
    final spar = Paint()
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.5);
    for (final p in _kites.take(_count(_kites.length))) {
      final cx = (_frac(p.x + t) * 1.3 - 0.15) * size.width;
      final cy =
          (0.1 + p.y * 0.5) * size.height +
          math.sin(t * math.pi * 6 + p.phase) * 6;
      final k = 8 + p.size * 7;
      canvas.drawPath(
        Path()
          ..moveTo(cx, cy + k * 1.1)
          ..quadraticBezierTo(
            cx - size.width * 0.05,
            cy + size.height * 0.4,
            cx - size.width * 0.22,
            size.height + 4,
          ),
        string,
      );
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(math.sin(t * math.pi * 8 + p.phase) * 0.22);
      canvas.drawPath(
        Path()
          ..moveTo(0, -k)
          ..lineTo(k * 0.78, 0)
          ..lineTo(0, k * 1.1)
          ..lineTo(-k * 0.78, 0)
          ..close(),
        Paint()..color = colors[p.colorIndex].withValues(alpha: 0.92),
      );
      canvas.drawLine(Offset(0, -k), Offset(0, k * 1.1), spar);
      canvas.drawLine(Offset(-k * 0.78, 0), Offset(k * 0.78, 0), spar);
      final ribbon = Path()..moveTo(0, k * 1.1);
      for (var i = 1; i <= 6; i++) {
        ribbon.lineTo(
          math.sin(t * math.pi * 12 + i * 1.1 + p.phase) * 3,
          k * 1.1 + i * 3.2,
        );
      }
      canvas.drawPath(ribbon, tail);
      canvas.restore();
    }
  }

  // A glowing crescent moon with one small star — Eid.
  void _paintCrescent(Canvas canvas, Size size, double t) {
    // Top row, just left of the header's bell and profile buttons.
    final r = math.min(11.0, size.height * 0.16);
    final c = Offset(
      math.max(size.width * 0.55, size.width - 126),
      math.min(size.height * 0.3, 21),
    );
    final pulse = (math.sin(t * math.pi * 4) + 1) / 2;
    canvas.drawCircle(
      c,
      r * 1.9,
      Paint()
        ..color = const Color(0xFFFFE9A8).withValues(alpha: 0.12 + pulse * 0.1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()..addOval(
        Rect.fromCircle(
          center: c + Offset(r * 0.48, -r * 0.22),
          radius: r * 0.86,
        ),
      ),
    );
    canvas.drawPath(
      moon,
      Paint()..color = const Color(0xFFFFE9A8).withValues(alpha: 0.95),
    );
    final s = c + Offset(r * 0.9, -r * 0.05);
    final star = Paint()
      ..color = const Color(0xFFFFE9A8).withValues(alpha: 0.6 + pulse * 0.4);
    final d = 2.2 + pulse;
    canvas.drawPath(
      Path()
        ..moveTo(s.dx, s.dy - d * 1.7)
        ..quadraticBezierTo(s.dx, s.dy, s.dx + d * 1.7, s.dy)
        ..quadraticBezierTo(s.dx, s.dy, s.dx, s.dy + d * 1.7)
        ..quadraticBezierTo(s.dx, s.dy, s.dx - d * 1.7, s.dy)
        ..quadraticBezierTo(s.dx, s.dy, s.dx, s.dy - d * 1.7)
        ..close(),
      star,
    );
  }

  // Bursts of light blooming and drifting down — New Year, Diwali.
  void _paintFireworks(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFFFD54F),
      Color(0xFFFF5252),
      Color(0xFF69F0AE),
      Color(0xFF40C4FF),
      Color(0xFFE040FB),
    ];
    final paint = Paint();
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (final p in _bursts.take(_count(_bursts.length))) {
      final run = t * 3 + p.phase / (math.pi * 2);
      final u = _frac(run);
      if (u > 0.82) continue;
      final shot = run.floor() % 3;
      final c = Offset(
        (0.1 + _frac(p.x + shot * 0.37) * 0.8) * size.width,
        (0.12 + _frac(p.y + shot * 0.29) * 0.4) * size.height,
      );
      final grow = 1 - math.pow(1 - u / 0.82, 3).toDouble();
      final radius = (10 + p.size * 16) * grow;
      final fade = (1 - u / 0.82).clamp(0.0, 1.0);
      final color = colors[(p.colorIndex + shot) % colors.length];
      const rays = 14;
      for (var i = 0; i < rays; i++) {
        final a = i * math.pi * 2 / rays + p.phase;
        final at =
            c +
            Offset(math.cos(a), math.sin(a)) * radius +
            Offset(0, u * u * 10);
        glow.color = color.withValues(alpha: fade * 0.45);
        canvas.drawCircle(at, 2.6, glow);
        paint.color = color.withValues(alpha: fade);
        canvas.drawCircle(at, 1.3, paint);
      }
      if (u < 0.18) {
        paint.color = Colors.white.withValues(alpha: 1 - u / 0.18);
        canvas.drawCircle(c, 2.4, paint);
      }
    }
  }

  // A row of clay diyas with flickering flames along the bottom edge.
  void _paintDiyas(Canvas canvas, Size size, double t) {
    final count = math.max(4, (size.width / 46).floor());
    final gap = size.width / count;
    final base = size.height - 4;
    final clay = Paint()..color = const Color(0xFFC0561E);
    final rim = Paint()..color = const Color(0xFFF4B942);
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final flame = Paint();
    for (var i = 0; i < count; i++) {
      final x = gap * (i + 0.5);
      final flicker =
          0.82 +
          0.12 * math.sin(t * math.pi * 40 + i * 1.7) +
          0.06 * math.sin(t * math.pi * 66 + i * 2.3);
      glow.color = const Color(0xFFFFB300).withValues(alpha: 0.4 * flicker);
      canvas.drawCircle(Offset(x, base - 13), 9 * flicker, glow);
      canvas.drawPath(
        Path()
          ..moveTo(x - 11, base - 7)
          ..quadraticBezierTo(x, base + 5, x + 11, base - 7)
          ..close(),
        clay,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, base - 7), width: 22, height: 3.2),
        rim,
      );
      final h = 11 * flicker;
      flame.color = const Color(0xFFFFA000);
      canvas.drawPath(
        Path()
          ..moveTo(x, base - 8 - h)
          ..quadraticBezierTo(x + 4.2, base - 10, x, base - 8)
          ..quadraticBezierTo(x - 4.2, base - 10, x, base - 8 - h)
          ..close(),
        flame,
      );
      flame.color = const Color(0xFFFFF59D);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, base - 11),
          width: 2.6,
          height: h * 0.45,
        ),
        flame,
      );
    }
  }

  // Balloons floating up from the bottom — sales, anniversaries.
  void _paintBalloons(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFFF5252),
      Color(0xFFFFD740),
      Color(0xFF40C4FF),
      Color(0xFF69F0AE),
      Color(0xFFE040FB),
    ];
    final string = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.45);
    final shine = Paint()..color = Colors.white.withValues(alpha: 0.4);
    for (final p in _balloons.take(_count(_balloons.length))) {
      final r = 6.5 + p.size * 5;
      final y = (1 - _frac(p.y + t)) * (size.height + r * 6) - r * 2;
      final x = p.x * size.width + math.sin(t * math.pi * 4 + p.phase) * 8;
      final body = Rect.fromCenter(
        center: Offset(x, y),
        width: r * 2,
        height: r * 2.4,
      );
      canvas.drawOval(
        body,
        Paint()..color = colors[p.colorIndex].withValues(alpha: 0.88),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x - r * 0.4, y - r * 0.5),
          width: r * 0.5,
          height: r * 0.75,
        ),
        shine,
      );
      final knot = body.bottomCenter;
      canvas.drawPath(
        Path()
          ..moveTo(knot.dx - 2, knot.dy + 3)
          ..lineTo(knot.dx + 2, knot.dy + 3)
          ..lineTo(knot.dx, knot.dy)
          ..close(),
        Paint()..color = colors[p.colorIndex],
      );
      final line = Path()..moveTo(knot.dx, knot.dy + 3);
      for (var i = 1; i <= 5; i++) {
        line.lineTo(
          knot.dx + math.sin(t * math.pi * 8 + i + p.phase) * 2.5,
          knot.dy + 3 + i * 4,
        );
      }
      canvas.drawPath(line, string);
    }
  }

  // Little hearts rising and fading — Rakhi, Valentine's.
  void _paintHearts(Canvas canvas, Size size, double t) {
    // Light tints so they read on pink, red and dark headers alike.
    const colors = [
      Color(0xFFFFFFFF),
      Color(0xFFFFCDD2),
      Color(0xFFFFE082),
      Color(0xFFFF8A80),
      Color(0xFFFFFFFF),
    ];
    final paint = Paint();
    for (final p in _hearts.take(_count(_hearts.length))) {
      final rise = _frac(p.y + t * (1 + p.colorIndex % 2));
      final y = (1 - rise) * (size.height + 20) - 10;
      final x = p.x * size.width + math.sin(t * math.pi * 6 + p.phase) * 10;
      final r = 4.5 + p.size * 4.5;
      paint.color = colors[p.colorIndex].withValues(
        alpha: (0.25 + 0.65 * (1 - rise)).clamp(0.0, 1.0),
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.sin(t * math.pi * 4 + p.phase) * 0.3);
      canvas.drawPath(
        Path()
          ..moveTo(0, r * 0.9)
          ..cubicTo(-r * 1.6, -r * 0.2, -r * 0.6, -r * 1.4, 0, -r * 0.5)
          ..cubicTo(r * 0.6, -r * 1.4, r * 1.6, -r * 0.2, 0, r * 0.9)
          ..close(),
        paint,
      );
      canvas.restore();
    }
  }

  // Glowing lanterns swinging gently from the top edge — Eid, Diwali.
  void _paintLanterns(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFFFB300),
      Color(0xFFE53935),
      Color(0xFFFF7043),
      Color(0xFFFDD835),
      Color(0xFFD81B60),
    ];
    final cord = Paint()
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.5);
    final cap = Paint()..color = const Color(0xFFF4C553);
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    final items = _lanterns.take(_count(_lanterns.length)).toList();
    for (var i = 0; i < items.length; i++) {
      final p = items[i];
      final pivot = Offset(
        size.width * (0.08 + 0.84 * i / math.max(1, items.length - 1)),
        0,
      );
      final len = 8 + p.y * 22;
      final w = 9 + p.size * 5;
      final h = w * 1.35;
      final color = colors[p.colorIndex];
      canvas.save();
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(math.sin(t * math.pi * 4 + p.phase) * 0.12);
      canvas.drawLine(Offset.zero, Offset(0, len), cord);
      final body = Rect.fromCenter(
        center: Offset(0, len + h / 2 + 2),
        width: w,
        height: h,
      );
      glow.color = color.withValues(alpha: 0.45);
      canvas.drawOval(body.inflate(4), glow);
      canvas.drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(w * 0.45)),
        Paint()..color = color.withValues(alpha: 0.95),
      );
      final ribs = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = Colors.black.withValues(alpha: 0.18);
      canvas.drawLine(body.topCenter, body.bottomCenter, ribs);
      canvas.drawOval(
        Rect.fromCenter(center: body.center, width: w * 0.5, height: h * 0.98),
        ribs,
      );
      canvas.drawRect(
        Rect.fromCenter(center: body.topCenter, width: w * 0.55, height: 2.6),
        cap,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: body.bottomCenter,
          width: w * 0.55,
          height: 2.6,
        ),
        cap,
      );
      canvas.drawLine(
        body.bottomCenter,
        body.bottomCenter + const Offset(0, 6),
        cap..strokeWidth = 1.2,
      );
      canvas.restore();
    }
  }

  // Clouds of Holi colour bursting softly and fading.
  void _paintGulal(Canvas canvas, Size size, double t) {
    const colors = [
      Color(0xFFFF4081),
      Color(0xFFFFEB3B),
      Color(0xFF00E676),
      Color(0xFF40C4FF),
      Color(0xFFE040FB),
    ];
    final cloud = Paint();
    final speck = Paint();
    for (final p in _gulal.take(_count(_gulal.length))) {
      final run = t * 2 + p.phase / (math.pi * 2);
      final u = _frac(run);
      final shot = run.floor() % 2;
      final c = Offset(
        _frac(p.x + shot * 0.43) * size.width,
        (0.1 + _frac(p.y + shot * 0.31) * 0.75) * size.height,
      );
      final grow = 1 - math.pow(1 - u, 2).toDouble();
      final r = (12 + p.size * 20) * (0.35 + 0.65 * grow);
      final alpha = math.sin(u * math.pi) * 0.42;
      final color = colors[(p.colorIndex + shot) % colors.length];
      cloud
        ..color = color.withValues(alpha: alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.45);
      canvas.drawCircle(c, r, cloud);
      speck.color = color.withValues(alpha: (alpha * 1.6).clamp(0.0, 1.0));
      for (var i = 0; i < 7; i++) {
        final a = i * math.pi * 2 / 7 + p.phase;
        canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * r * (0.9 + 0.3 * grow),
          1.3,
          speck,
        );
      }
    }
  }

  // A marigold toran — strings of genda beads with mango leaves at the pins.
  void _paintGarland(Canvas canvas, Size size, double t) {
    final sags = math.max(3, (size.width / 120).round());
    final seg = size.width / sags;
    final top = 3.0;
    final depth = math.min(size.height - 12, 14.0);
    final bob = math.sin(t * math.pi * 4) * 1.2;
    final path = Path()..moveTo(0, top);
    for (var i = 0; i < sags; i++) {
      final x0 = i * seg;
      path.quadraticBezierTo(
        x0 + seg / 2,
        top + (depth + bob) * 2,
        x0 + seg,
        top,
      );
    }
    const beads = [Color(0xFFFF8F00), Color(0xFFFFC107), Color(0xFFF57C00)];
    final bead = Paint();
    final shade = Paint()..color = Colors.black.withValues(alpha: 0.12);
    for (final m in path.computeMetrics()) {
      final n = (m.length / 6.5).floor();
      for (var i = 0; i <= n; i++) {
        final pos = m.getTangentForOffset(m.length * i / n)?.position;
        if (pos == null) continue;
        canvas.drawCircle(pos + const Offset(0.8, 1), 3.6, shade);
        bead.color = beads[i % beads.length];
        canvas.drawCircle(pos, 3.6, bead);
      }
    }
    final leaf = Paint()..color = const Color(0xFF2E7D32);
    final vein = Paint()
      ..strokeWidth = 0.6
      ..color = const Color(0xFF81C784);
    for (var i = 0; i <= sags; i++) {
      final x = i * seg;
      for (final dx in const [-4.0, 4.0]) {
        canvas.save();
        canvas.translate(x + dx, top + 2);
        canvas.rotate(dx < 0 ? 0.25 : -0.25);
        canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(4.5, 7, 0, 15)
            ..quadraticBezierTo(-4.5, 7, 0, 0)
            ..close(),
          leaf,
        );
        canvas.drawLine(const Offset(0, 1), const Offset(0, 14), vein);
        canvas.restore();
      }
      canvas.drawCircle(
        Offset(x, top + 1),
        3,
        Paint()..color = const Color(0xFFD32F2F),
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
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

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
    final glow = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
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
  ScallopFramePainter({
    required this.color,
    required this.fill,
    required this.gem,
  });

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
        ..color = color.withValues(alpha: 0.6),
    );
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
