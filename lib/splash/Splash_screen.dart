import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_Token.dart';
import '../translation/App Strings.dart';
import '../translation/lunguage detect dialect.dart';

const _background = Color(0xFFFAFAFE);
const _ink = Color(0xFF24213D);
const _muted = Color(0xFF6B687E);

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _ambient;
  late final AnimationController _exit;
  late final Timer _navigationTimer;
  bool _animationsStarted = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _navigationTimer = Timer(
      const Duration(milliseconds: 1800),
      () => unawaited(_navigate()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_animationsStarted && reduceMotion == _reduceMotion) return;
    _animationsStarted = true;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _entrance.value = 1;
      _ambient.stop();
    } else {
      _entrance.forward();
      _ambient.repeat();
    }
  }

  Future<void> _navigate() async {
    if (!mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final first = prefs.getBool('firstTime') ?? true;
      final country = prefs.getString('country');
      final state = prefs.getString('state');
      final city = prefs.getString('city');
      if (!mounted) return;

      await LanguageDetectionService.checkAndShowDialog(context);
      if (!mounted) return;
      if (!_reduceMotion) await _exit.forward().orCancel;
      if (!mounted) return;

      if (!first && country != null && state != null && city != null) {
        Navigator.pushReplacementNamed(
          context,
          '/home',
          arguments: {'country': country, 'state': state, 'city': city},
        );
      } else {
        Navigator.pushReplacementNamed(context, '/location');
      }
    } catch (_) {
      if (mounted) Navigator.pushReplacementNamed(context, '/location');
    }
  }

  @override
  void dispose() {
    _navigationTimer.cancel();
    _entrance.dispose();
    _ambient.dispose();
    _exit.dispose();
    super.dispose();
  }

  double _reveal(double start, double end) => Interval(
    start,
    end,
    curve: Curves.easeOutCubic,
  ).transform(_entrance.value);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: Brightness.light,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: _background,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _background,
        body: Stack(
          children: [
            const Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _BackdropPainter()),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final emblemSize = (constraints.maxHeight * 0.29).clamp(
                    144.0,
                    240.0,
                  );
                  return AnimatedBuilder(
                    animation: Listenable.merge([_entrance, _ambient, _exit]),
                    builder: (context, _) {
                      final mark = _reveal(0, 0.65);
                      final wordmark = _reveal(0.18, 0.72);
                      final copy = _reveal(0.38, 0.90);
                      final footer = _reveal(0.62, 1);
                      final float = _reduceMotion
                          ? 0.0
                          : math.sin(_ambient.value * math.pi * 2) * 3;
                      return Opacity(
                        opacity: 1 - Curves.easeIn.transform(_exit.value),
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: math.max(
                                  0,
                                  constraints.maxWidth - 56,
                                ),
                                minHeight: math.max(
                                  0,
                                  constraints.maxHeight - 52,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Opacity(
                                    opacity: wordmark,
                                    child: const _BrandEyebrow(),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 28,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Opacity(
                                          opacity: mark,
                                          child: Transform.translate(
                                            offset: Offset(
                                              0,
                                              (1 - mark) * 20 + float,
                                            ),
                                            child: Transform.scale(
                                              scale: 0.9 + mark * 0.1,
                                              child: ExcludeSemantics(
                                                child: SizedBox.square(
                                                  dimension: emblemSize,
                                                  child: RepaintBoundary(
                                                    child: CustomPaint(
                                                      painter:
                                                          _RentalKeyPainter(),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        _EntranceReveal(
                                          progress: wordmark,
                                          child: Text(
                                            AppStrings.s('hizi'),
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              color: _ink,
                                              fontSize: 48,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 5,
                                              height: 1.1,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 22),
                                        _EntranceReveal(
                                          progress: copy,
                                          child: const _SplashCopy(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Opacity(
                                    opacity: footer,
                                    child: _LoadingIndicator(
                                      phase: _ambient.value,
                                      reduceMotion: _reduceMotion,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntranceReveal extends StatelessWidget {
  const _EntranceReveal({required this.progress, required this.child});

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: progress,
    child: Transform.translate(
      offset: Offset(0, (1 - progress) * 12),
      child: child,
    ),
  );
}

class _SplashCopy extends StatelessWidget {
  const _SplashCopy();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 290),
    child: Column(
      children: [
        Text(
          AppStrings.s('splash_unlock_next_move'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontSize: 26,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.6,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          AppStrings.s('properties_and_vehicles_near_you'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontSize: 14, height: 1.6),
        ),
      ],
    ),
  );
}

class _BrandEyebrow extends StatelessWidget {
  const _BrandEyebrow();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: const BoxDecoration(color: kTeal, shape: BoxShape.circle),
      ),
      const SizedBox(width: 9),
      Flexible(
        child: Text(
          AppStrings.s('splash_rentals_reimagined'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: _muted,
          ),
        ),
      ),
    ],
  );
}

class _LoadingIndicator extends StatelessWidget {
  const _LoadingIndicator({required this.phase, required this.reduceMotion});

  final double phase;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppStrings.s('loading'),
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (index) {
              final wave = reduceMotion
                  ? 0.5
                  : (math.sin(phase * math.pi * 2 - index * 0.8) + 1) / 2;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Transform.translate(
                  offset: Offset(0, reduceMotion ? 0 : -3 * wave),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: (index == 2 ? kTealDark : kPrimary).withValues(
                        alpha: 0.35 + wave * 0.65,
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 13),
          Text(
            AppStrings.s('loading'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    ),
  );
}

/// Soft corner lighting and fine orbital lines keep the key the focal point.
class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.max(size.width, size.height * 0.65);
    for (final glow in [
      (
        center: Offset(size.width * 0.98, size.height * 0.04),
        color: kPrimary,
        alpha: 0.10,
      ),
      (
        center: Offset(-size.width * 0.12, size.height * 0.82),
        color: kTeal,
        alpha: 0.09,
      ),
    ]) {
      canvas.drawCircle(
        glow.center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glow.color.withValues(alpha: glow.alpha),
              glow.color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: glow.center, radius: radius)),
      );
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = kPrimary.withValues(alpha: 0.035);
    for (final ringRadius in [size.width * 0.72, size.width * 0.92]) {
      canvas.drawCircle(
        Offset(size.width * 1.05, size.height * 0.10),
        ringRadius,
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}

/// A vector key with a home in its bow: crisp at every screen density.
class _RentalKeyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 240);
    const center = Offset(120, 120);
    const halo = Rect.fromLTWH(16, 16, 208, 208);
    canvas.drawCircle(
      center,
      104,
      Paint()
        ..shader = RadialGradient(
          colors: [
            kPrimary.withValues(alpha: 0.11),
            kPrimary.withValues(alpha: 0.025),
            kPrimary.withValues(alpha: 0),
          ],
          stops: const [0, 0.7, 1],
        ).createShader(halo),
    );
    canvas.drawCircle(
      center,
      100,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = kPrimary.withValues(alpha: 0.10),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 113),
      -math.pi * 0.64,
      math.pi * 0.40,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.5
        ..shader = LinearGradient(
          colors: [kPrimary.withValues(alpha: 0.02), kTeal],
        ).createShader(halo),
    );
    canvas.drawCircle(
      const Offset(28, 153),
      4,
      Paint()..color = kPrimary.withValues(alpha: 0.20),
    );

    // Rotate the silhouette; keep the home inside the bow upright.
    const bow = Offset(95, 83);
    canvas.save();
    canvas.translate(bow.dx, bow.dy);
    canvas.rotate(-math.pi / 4);
    canvas.translate(-bow.dx, -bow.dy);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: bow, radius: 43))
      ..addOval(Rect.fromCircle(center: bow, radius: 26));
    final stem = Path()
      ..moveTo(85, 121)
      ..lineTo(105, 121)
      ..lineTo(105, 153)
      ..lineTo(121, 153)
      ..quadraticBezierTo(125, 153, 125, 157)
      ..lineTo(125, 165)
      ..quadraticBezierTo(125, 169, 121, 169)
      ..lineTo(105, 169)
      ..lineTo(105, 182)
      ..lineTo(117, 182)
      ..quadraticBezierTo(121, 182, 121, 186)
      ..lineTo(121, 194)
      ..quadraticBezierTo(121, 198, 117, 198)
      ..lineTo(93, 198)
      ..quadraticBezierTo(85, 198, 85, 190)
      ..close();
    final key = Path.combine(PathOperation.union, ring, stem);
    canvas.drawShadow(key, kPrimary.withValues(alpha: 0.28), 12, true);
    canvas.drawPath(
      key,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9C94FF), kPrimary, Color(0xFF5147CF)],
          stops: [0, 0.48, 1],
        ).createShader(const Rect.fromLTWH(52, 40, 80, 158)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: bow, radius: 38),
      math.pi * 1.05,
      math.pi * 0.75,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.42),
    );
    canvas.drawLine(
      const Offset(91, 130),
      const Offset(91, 181),
      Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.22),
    );
    canvas.restore();

    final home = Path()
      ..moveTo(80, 84)
      ..lineTo(95, 71)
      ..lineTo(110, 84)
      ..moveTo(84, 82)
      ..lineTo(84, 96)
      ..lineTo(92, 96)
      ..lineTo(92, 88)
      ..lineTo(98, 88)
      ..lineTo(98, 96)
      ..lineTo(106, 96)
      ..lineTo(106, 82);
    canvas.drawPath(
      home,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.7
        ..color = kPrimary,
    );
    // A single teal glint adds a restrained second brand color.
    final glint = Path()
      ..moveTo(193, 61)
      ..quadraticBezierTo(195, 73, 205, 75)
      ..quadraticBezierTo(195, 77, 193, 89)
      ..quadraticBezierTo(191, 77, 181, 75)
      ..quadraticBezierTo(191, 73, 193, 61)
      ..close();
    canvas.drawPath(glint, Paint()..color = kTealDark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RentalKeyPainter oldDelegate) => false;
}

