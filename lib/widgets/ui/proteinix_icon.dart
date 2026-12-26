import 'package:flutter/material.dart';

/// The app's own line icons, drawn on a 24×24 grid with one stroke weight and
/// round ends so they sit together as a set.
enum ProteinixGlyph { plate, barcode, mic, describe, search }

class ProteinixIcon extends StatelessWidget {
  const ProteinixIcon(this.glyph,
      {super.key, required this.color, this.size = 26});

  final ProteinixGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GlyphPainter(glyph, color)),
      );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);

  final ProteinixGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    switch (glyph) {
      case ProteinixGlyph.plate:
        // A plate seen from above, with a flash spark: snap it.
        canvas.drawCircle(const Offset(11.5, 12.5), 8, line);
        canvas.drawCircle(const Offset(11.5, 12.5), 4.2, line);
        canvas.drawCircle(const Offset(20, 4.2), 1.5, fill);
      case ProteinixGlyph.barcode:
        // Scanner corners around five bars of different weights.
        const c = 4.0;
        for (final s in const [
          [3.0, 3.0, 1.0, 1.0],
          [21.0, 3.0, -1.0, 1.0],
          [3.0, 21.0, 1.0, -1.0],
          [21.0, 21.0, -1.0, -1.0],
        ]) {
          canvas.drawPath(
            Path()
              ..moveTo(s[0], s[1] + s[3] * c)
              ..lineTo(s[0], s[1])
              ..lineTo(s[0] + s[2] * c, s[1]),
            line,
          );
        }
        for (final b in const [
          [7.5, 1.4],
          [10.0, 0.9],
          [12.5, 2.0],
          [15.2, 0.9],
          [17.0, 1.4],
        ]) {
          canvas.drawLine(
            Offset(b[0], 8),
            Offset(b[0], 16),
            line..strokeWidth = b[1] + 0.4,
          );
        }
      case ProteinixGlyph.mic:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTRB(8.6, 2.8, 15.4, 13.6),
              const Radius.circular(3.4)),
          line,
        );
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 11), radius: 6.6),
          0,
          3.14159,
          false,
          line,
        );
        canvas.drawLine(const Offset(12, 17.6), const Offset(12, 21), line);
        canvas.drawLine(const Offset(8.8, 21), const Offset(15.2, 21), line);
      case ProteinixGlyph.search:
        canvas.drawCircle(const Offset(10.5, 10.5), 6.4, line);
        canvas.drawLine(
            const Offset(15.4, 15.4), const Offset(20.4, 20.4), line);
      case ProteinixGlyph.describe:
        // Two lines of text and a pen writing the third.
        canvas.drawLine(const Offset(4, 6), const Offset(17, 6), line);
        canvas.drawLine(const Offset(4, 11), const Offset(11, 11), line);
        canvas.drawLine(const Offset(4, 16), const Offset(8, 16), line);
        canvas.drawPath(
          Path()
            ..moveTo(20.4, 11.6)
            ..lineTo(12.8, 19.2)
            ..lineTo(11.6, 20.6)
            ..lineTo(11.8, 17.8)
            ..lineTo(18.4, 11.2)
            ..close(),
          line,
        );
        canvas.drawLine(const Offset(17.2, 12.6), const Offset(19, 14.4), line);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
