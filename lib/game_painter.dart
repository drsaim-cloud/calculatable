import 'package:flutter/material.dart';
import 'models.dart';
import 'game_logic.dart';

class TrailPainter extends CustomPainter {
  final List<Offset> points;
  const TrailPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = const Color(0xFF7F77DD).withOpacity(0.55)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(TrailPainter old) => old.points != points;
}

// Renk seti
class _C {
  final Color fill, stroke, text;
  const _C(this.fill, this.stroke, this.text);
}

_C _getColors(GameToken t) {
  if (t.used) return const _C(Color(0xFFD3D1C7), Color(0xFFB4B2A9), Color(0xFF888780));
  if (t.type == TokenType.equals)   return const _C(Color(0xFFEEEDFE), Color(0xFF7F77DD), Color(0xFF3C3489));
  if (t.type == TokenType.operator) return const _C(Color(0xFFFAEEDA), Color(0xFFEF9F27), Color(0xFF633806));
  if (t.isDouble) return const _C(Color(0xFFE6F1FB), Color(0xFF378ADD), Color(0xFF0C447C));
  return           const _C(Color(0xFFE1F5EE), Color(0xFF1D9E75), Color(0xFF085041));
}

class GameBoardPainter extends CustomPainter {
  final List<GameToken> tokens;
  final bool exactFound;

  const GameBoardPainter({required this.tokens, required this.exactFound});

  @override
  void paint(Canvas canvas, Size size) {
    // Bağlantı çizgileri (sayılar → merkez)
    final center = Offset(size.width / 2, size.height / 2);
    final linePaint = Paint()
      ..color = const Color(0xFF5F5E5A).withOpacity(0.1)
      ..strokeWidth = 1.0;
    for (final t in tokens) {
      if (t.type == TokenType.number) {
        canvas.drawLine(t.position, center, linePaint);
      }
    }
    // Token'lar
    for (final t in tokens) _drawToken(canvas, t);
  }

  void _drawToken(Canvas canvas, GameToken t) {
    final col = _getColors(t);
    final pos = t.position;

    // Gölge
    canvas.drawCircle(pos + const Offset(0, 2), kRadius,
        Paint()..color = col.stroke.withOpacity(0.12)
               ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));

    // Fill
    canvas.drawCircle(pos, kRadius, Paint()..color = col.fill);

    // Stroke
    canvas.drawCircle(pos, kRadius,
        Paint()..color = col.stroke
               ..strokeWidth = 2.5
               ..style = PaintingStyle.stroke);

    // Eğer tam isabet ve = ise yeşil halka
    if (exactFound && t.type == TokenType.equals) {
      canvas.drawCircle(pos, kRadius + 4,
          Paint()..color = const Color(0xFF1D9E75).withOpacity(0.4)
                 ..strokeWidth = 3
                 ..style = PaintingStyle.stroke);
    }

    // Metin
    double fs = t.isDouble ? 17 : 22;
    if (t.type == TokenType.operator) fs = 26;
    if (t.type == TokenType.equals)   fs = 24;

    final tp = TextPainter(
      text: TextSpan(
        text: t.displayText,
        style: TextStyle(color: col.text, fontSize: fs, fontWeight: FontWeight.w500, height: 1.0),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(GameBoardPainter old) => true;
}

// Alt bar için del butonu painter (aynı daire stili)
class DelButtonPainter extends CustomPainter {
  final bool used;
  const DelButtonPainter({required this.used});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const fill   = Color(0xFFFAECE7);
    const stroke = Color(0xFFD85A30);
    const text   = Color(0xFF712B13);
    final usedFill   = const Color(0xFFD3D1C7);
    final usedStroke = const Color(0xFFB4B2A9);

    canvas.drawCircle(center, size.width / 2,
        Paint()..color = used ? usedFill : fill);
    canvas.drawCircle(center, size.width / 2,
        Paint()..color = used ? usedStroke : stroke
               ..strokeWidth = 2.5
               ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(DelButtonPainter old) => old.used != used;
}
