import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'components.dart';

/// Fait apparaître un élément avec un léger rebond.
class PopIn extends StatefulWidget {
  const PopIn({super.key, this.delay = Duration.zero, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  static const _length = Duration(milliseconds: 450);
  late final _controller = AnimationController(vsync: this, duration: widget.delay + _length)..forward();
  late final _start = widget.delay.inMilliseconds / (widget.delay + _length).inMilliseconds;
  late final _scale = CurvedAnimation(
    parent: _controller,
    curve: Interval(_start, 1, curve: Curves.easeOutBack),
  );
  late final _opacity = CurvedAnimation(parent: _controller, curve: Interval(_start, _start + (1 - _start) * 0.5));

  @override
  void dispose() {
    _scale.dispose();
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: ScaleTransition(scale: Tween(begin: 0.5, end: 1.0).animate(_scale), child: widget.child),
  );
}

/// Onde qui part du cadran au lancement d'une série.
class LaunchBurst extends StatefulWidget {
  const LaunchBurst({super.key, required this.color, this.delay = Duration.zero});

  final Color color;
  final Duration delay;

  @override
  State<LaunchBurst> createState() => _LaunchBurstState();
}

class _LaunchBurstState extends State<LaunchBurst> with SingleTickerProviderStateMixin {
  static const _length = Duration(milliseconds: 800);
  late final _controller = AnimationController(vsync: this, duration: widget.delay + _length)..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.delay.inMilliseconds / (widget.delay + _length).inMilliseconds;
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final t = ((_controller.value - start) / (1 - start)).clamp(0.0, 1.0);
        if (t == 0 || t == 1) return const SizedBox.expand();
        return Transform.scale(
          scale: 0.95 + 0.4 * Curves.easeOut.transform(t),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: widget.color.withValues(alpha: 0.9 * (1 - t)), width: 6),
            ),
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

/// Se vide en continu, à chaque image, au lieu d'avancer d'un cran par seconde.
/// Si le décompte n'a pas commencé, l'anneau se remplit d'abord jusqu'à son départ.
class CountdownRing extends StatefulWidget {
  const CountdownRing({super.key, required this.endsAt, required this.seconds, required this.color, this.width = 18});

  final DateTime endsAt;
  final int seconds;
  final Color color;
  final double width;

  @override
  State<CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<CountdownRing> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // C'est une mesure de temps : elle ne doit pas s'accélérer si les animations sont réduites.
  late final _controller = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run();
  }

  @override
  void didUpdateWidget(CountdownRing old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt || old.seconds != widget.seconds) _run(glide: true);
  }

  /// L'horloge fait foi au retour dans l'app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _run();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  void _then(double target, Duration duration) =>
      _controller.animateTo(target, duration: duration, curve: Curves.easeOut).then((_) {
        if (mounted) _run();
      });

  /// `glide` : après « +15 s », l'anneau rejoint sa nouvelle place en douceur, puis reprend son rythme.
  void _run({bool glide = false}) {
    const catchUp = Duration(milliseconds: 350);
    final total = Duration(seconds: widget.seconds);
    final left = widget.endsAt.difference(DateTime.now());
    double position(Duration left) => (left.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    if (left <= Duration.zero) {
      _controller.value = 0;
    } else if (left > total + const Duration(milliseconds: 50)) {
      _then(1, left - total);
    } else if (glide && left > catchUp * 2) {
      _then(position(left - catchUp), catchUp);
    } else {
      _controller
        ..value = position(left)
        ..animateTo(0, duration: left);
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, _) =>
          Ring(progress: _controller.value, color: widget.color, width: widget.width, duration: Duration.zero),
    ),
  );
}

/// Redessine seulement son contenu, quatre fois par seconde.
class Ticking extends StatefulWidget {
  const Ticking({super.key, required this.builder});

  final Widget Function(DateTime now) builder;

  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> {
  late final Timer _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(DateTime.now());
}

/// Animation d'ouverture : le coureur du logo se dessine, puis l'app apparaît derrière lui.
class LaunchOverlay extends StatefulWidget {
  const LaunchOverlay({super.key, required this.onEnd});

  final VoidCallback onEnd;

  @override
  State<LaunchOverlay> createState() => _LaunchOverlayState();
}

class _LaunchOverlayState extends State<LaunchOverlay> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))
    ..forward().whenComplete(widget.onEnd);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _phase(double from, double to, Curve curve) =>
      curve.transform(((_controller.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final shown = _phase(0, 0.3, Curves.easeOutBack);
        final leaving = _phase(0.73, 1, Curves.easeIn);
        return ColoredBox(
          color: Colors.black.withValues(alpha: 1 - leaving),
          child: Center(
            child: Opacity(
              opacity: _phase(0, 0.15, Curves.linear) * (1 - leaving),
              child: Transform.scale(
                scale: (0.6 + 0.4 * shown) * (1 + 4 * leaving),
                child: CustomPaint(
                  size: const Size.square(144),
                  painter: _LogoPainter(_phase(0.12, 0.62, Curves.easeInOut)),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Le logo est dessiné sur une grille de 1024.
class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.drawn);

  final double drawn;

  static const _limbs = <(List<Offset>, double, double)>[
    ([Offset(468, 572), Offset(402, 734), Offset(232, 778)], 98, 0.6),
    ([Offset(574, 384), Offset(672, 496), Offset(800, 450)], 88, 0.6),
    ([Offset(560, 376), Offset(468, 566)], 130, 1),
    ([Offset(468, 572), Offset(630, 650), Offset(590, 822)], 98, 1),
    ([Offset(556, 356), Offset(396, 392), Offset(336, 520)], 88, 1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 1024);
    const box = Rect.fromLTWH(0, 0, 1024, 1024);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(242)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF38CDFB), Color(0xFF0A5CFF)],
        ).createShader(box),
    );
    if (drawn == 0) return;
    for (final (points, width, opacity) in _limbs) {
      final path = Path()..addPolygon(points, false);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, math.max(1, metric.length * drawn)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(alpha: opacity),
      );
    }
    canvas.drawCircle(const Offset(650, 226), 78 * drawn, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.drawn != drawn;
}
