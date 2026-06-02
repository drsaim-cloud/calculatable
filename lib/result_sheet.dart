import 'package:flutter/material.dart';
import 'models.dart';

class ResultSheet extends StatelessWidget {
  final GameResult result;
  final int streak;
  final VoidCallback onRetry;
  final VoidCallback onNext;

  const ResultSheet({
    super.key,
    required this.result,
    required this.streak,
    required this.onRetry,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    Color numColor;
    String badgeText;
    Color badgeBg, badgeTextColor;

    if (result.isExact) {
      numColor = const Color(0xFF0F6E56);
      final bonusTxt = result.bonusPts > 0 ? ' + ${result.bonusPts} seri bonusu' : '';
      badgeText = 'TAM İSABET! +${result.totalPts} puan$bonusTxt';
      badgeBg = const Color(0xFFE1F5EE); badgeTextColor = const Color(0xFF085041);
    } else if (result.isClose) {
      numColor = const Color(0xFF854F0B);
      badgeText = 'Yakın! +${result.basePts} puan  (fark ${result.diff.toInt()})';
      badgeBg = const Color(0xFFFAEEDA); badgeTextColor = const Color(0xFF633806);
    } else {
      numColor = const Color(0xFF444441);
      badgeText = 'Fark çok büyük — 0 puan';
      badgeBg = const Color(0xFFF1EFE8); badgeTextColor = const Color(0xFF444441);
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(color: const Color(0xFFD3D1C7), borderRadius: BorderRadius.circular(2))),

          Text('Hedef: ${result.target}',
              style: const TextStyle(fontSize: 13, color: Color(0xFF888780))),
          const SizedBox(height: 4),
          Text('${result.expression} =',
              style: const TextStyle(fontSize: 15, color: Color(0xFF5F5E5A)),
              textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            result.result % 1 == 0 ? result.result.toInt().toString() : result.result.toStringAsFixed(2),
            style: TextStyle(fontSize: 52, fontWeight: FontWeight.w500, color: numColor, height: 1.1),
          ),

          // Puan
          Text('+${result.totalPts} puan',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w500,
                  color: result.totalPts > 0 ? numColor : const Color(0xFF888780))),
          const SizedBox(height: 8),

          // Seri badge
          if (streak >= 2)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEEEDFE),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('$streak tur seri! 🔥',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF3C3489))),
            ),

          // Sonuç badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(20)),
            child: Text(badgeText,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: badgeTextColor),
                textAlign: TextAlign.center),
          ),
          const SizedBox(height: 24),

          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  side: const BorderSide(color: Color(0xFFD3D1C7)),
                ),
                child: const Text('Tekrar dene', style: TextStyle(fontSize: 15, color: Color(0xFF5F5E5A))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF534AB7),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Yeni tur', style: TextStyle(fontSize: 15)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
