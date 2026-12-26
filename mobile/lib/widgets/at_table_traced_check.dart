import 'package:flutter/material.dart';

/// The rounded confirmation mark shared by commit buttons and success sheets.
class AtTableTracedCheck extends StatelessWidget {
  const AtTableTracedCheck({
    super.key,
    required this.color,
    this.size = 23,
    this.delay = Duration.zero,
    this.traceDuration = const Duration(milliseconds: 406),
  });

  final Color color;
  final double size;
  final Duration delay;
  final Duration traceDuration;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final duration = traceDuration + delay;
    const traceCurve = Cubic(0.27, 0.57, 0.53, 1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reducedMotion ? 1 : 0, end: 1),
      duration: reducedMotion ? Duration.zero : duration,
      curve: delay == Duration.zero
          ? traceCurve
          : Interval(
              delay.inMicroseconds / duration.inMicroseconds,
              1,
              curve: traceCurve,
            ),
      builder: (context, progress, _) => CustomPaint(
        size: Size.square(size),
        painter: _TracedCheckPainter(progress, color),
      ),
    );
  }
}

class _TracedCheckPainter extends CustomPainter {
  const _TracedCheckPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final check = Path()
      ..moveTo(5.5, 12.3)
      ..lineTo(10.1, 16.9)
      ..lineTo(18.7, 7.5);
    final metric = check.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TracedCheckPainter oldDelegate) =>
      progress != oldDelegate.progress || color != oldDelegate.color;
}
