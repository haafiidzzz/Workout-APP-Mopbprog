import 'package:flutter/material.dart';

/// Framing marks used on the movement demo and the camera startup screen.
class WorkoutViewfinder extends StatelessWidget {
  const WorkoutViewfinder({
    super.key,
    required this.child,
    required this.color,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ViewfinderPainter(color), child: child);
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 14.0;
    if (size.shortestSide < inset * 4) return;

    final grid = Paint()
      ..color = color.withValues(alpha: .10)
      ..strokeWidth = 1;
    final marks = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final bounds = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    for (final fraction in [.25, .5, .75]) {
      final x = bounds.left + bounds.width * fraction;
      final y = bounds.top + bounds.height * fraction;
      canvas.drawLine(Offset(x, bounds.top), Offset(x, bounds.bottom), grid);
      canvas.drawLine(Offset(bounds.left, y), Offset(bounds.right, y), grid);
    }
    for (final (corner, dx, dy) in [
      (bounds.topLeft, 1.0, 1.0),
      (bounds.topRight, -1.0, 1.0),
      (bounds.bottomLeft, 1.0, -1.0),
      (bounds.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(corner, corner + Offset(12 * dx, 0), marks);
      canvas.drawLine(corner, corner + Offset(0, 12 * dy), marks);
    }
  }

  @override
  bool shouldRepaint(_ViewfinderPainter oldDelegate) =>
      oldDelegate.color != color;
}
