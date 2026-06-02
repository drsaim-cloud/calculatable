import 'package:flutter/material.dart';
import 'models.dart';

class GameBoardPainter extends CustomPainter {
  final List<GameToken> tokens;
  final bool exactFound;
  final double? liveResult;
  final int target;
  final double pulseScale;

  const GameBoardPainter({
    required this.tokens,
    required this.exactFound,
    required this.liveResult,
    required this.target,
    this.pulseScale = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final W  = size.width;
    final cx = W / 2;
    final cy = size.height / 2;
    final CR = W * 0.155 * pulseScale;
    final NR = W * 0.105;

    // ── Bağlantı çizgileri ──
    final linePaint = Paint()
      ..color = const Color(0xFF7F77DD).withOpacity(0.13)
      ..strokeWidth = 1.5;
    for (final t in tokens) {
      canvas.drawLine(t.position, Offset(cx, cy), linePaint);
    }

    // ── Merkez top gölgesi ──
    canvas.drawCircle(Offset(cx, cy + 4), CR,
        Paint()
          ..color = (exactFound ? const Color(0xFF085041) : const Color(0xFF3C3489)).withOpacity(0.28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));

    // ── Merkez top ──
    final centerRect = Rect.fromCircle(center: Offset(cx, cy), radius: CR);
    canvas.drawCircle(Offset(cx, cy), CR,
        Paint()..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4), radius: 0.9,
          colors: exactFound
              ? [const Color(0xFF5DCAA5), const Color(0xFF085041)]
              : [const Color(0xFFAFA9EC), const Color(0xFF3C3489)],
        ).createShader(centerRect));

    // Parlama
    canvas.drawCircle(Offset(cx, cy), CR,
        Paint()..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45), radius: 0.55,
          colors: [Color(0x6AFFFFFF), Colors.transparent],
        ).createShader(centerRect));

    // ── Merkez metinler ──
    final fs = CR * 0.21;

    // "HEDEF" etiketi
    _text(canvas, 'HEDEF', Offset(cx, cy - CR * 0.42),
        fontSize: fs, color: Colors.white.withOpacity(0.58), weight: FontWeight.w500, spacing: 1.0);

    // Hedef sayı
    _text(canvas, '$target', Offset(cx, cy - CR * 0.08),
        fontSize: CR * 0.42, color: Colors.white, weight: FontWeight.w500);

    // Ayraç
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, cy + CR * 0.14), width: CR * 0.64, height: 0.8),
      Paint()..color = Colors.white.withOpacity(0.22),
    );

    // Anlık sonuç
    if (liveResult != null && !liveResult!.isNaN) {
      final diff = (target - liveResult!).abs();
      final resStr = liveResult! % 1 == 0 ? liveResult!.toInt().toString() : liveResult!.toStringAsFixed(1);
      _text(canvas, '= $resStr', Offset(cx, cy + CR * 0.42),
          fontSize: CR * 0.30,
          color: exactFound ? const Color(0xFFE1F5EE) : Colors.white.withOpacity(0.92),
          weight: FontWeight.w500);
      _text(canvas, diff == 0 ? 'Tam!' : 'Fark ${diff.toInt()}',
          Offset(cx, cy + CR * 0.70),
          fontSize: CR * 0.20,
          color: diff == 0
              ? const Color(0xFFA5E8C8)
              : diff <= 10
                  ? const Color(0xFFFAC775)
                  : Colors.white.withOpacity(0.42),
          weight: FontWeight.w400);
    }

    // ── Sayı topları ──
    for (final t in tokens) {
      _drawNumBall(canvas, t, NR);
    }
  }

  void _drawNumBall(Canvas canvas, GameToken t, double r) {
    final pos = t.position;
    final List<Color> colors = t.used
        ? [const Color(0xFFD3D1C7), const Color(0xFF888780)]
        : t.isDouble
            ? [const Color(0xFF85B7EB), const Color(0xFF0C447C)]
            : [const Color(0xFF5DCAA5), const Color(0xFF085041)];

    final rect = Rect.fromCircle(center: pos, radius: r);

    // Gölge
    canvas.drawCircle(pos + const Offset(0, 3), r,
        Paint()
          ..color = colors.last.withOpacity(0.26)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));

    // Top
    canvas.drawCircle(pos, r,
        Paint()..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4), radius: 0.9, colors: colors,
        ).createShader(rect));

    // Parlama
    canvas.drawCircle(pos, r,
        Paint()..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45), radius: 0.55,
          colors: [Color(0x75FFFFFF), Colors.transparent],
        ).createShader(rect));

    // Metin
    _text(canvas, t.displayText, pos + const Offset(0, 1),
        fontSize: t.isDouble ? r * 0.38 : r * 0.50,
        color: t.used ? Colors.white.withOpacity(0.42) : Colors.white,
        weight: FontWeight.w500);
  }

  void _text(Canvas canvas, String text, Offset pos, {
    required double fontSize,
    required Color color,
    required FontWeight weight,
    double spacing = 0,
  }) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(
        color: color, fontSize: fontSize, fontWeight: weight,
        letterSpacing: spacing, height: 1.0,
      )),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(GameBoardPainter old) => true;
}
