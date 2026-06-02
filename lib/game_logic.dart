import 'dart:math';
import 'package:flutter/material.dart';
import 'models.dart';

const double kRadius  = 40.0;
const double kMinDist = kRadius * 2.6;
const List<String> kOps = ['+', '-', '×', '÷'];

class GameLogic {
  static final Random _rng = Random();

  static int generateTarget() => 100 + _rng.nextInt(900);

  // ── Token üretimi: sayılar çemberde, işaretler altta, = üstte ──
  static List<GameToken> generateTokens(Size size, {
    required double topReserved,
    required double bottomReserved,
  }) {
    final singles = <int>[];
    while (singles.length < 5) {
      final n = 1 + _rng.nextInt(9);
      if (!singles.contains(n)) singles.add(n);
    }
    final dbl = [25, 50, 75][_rng.nextInt(3)];
    final numValues = [...singles, dbl]..shuffle(_rng);

    final double areaTop    = topReserved + kRadius + 12;
    final double areaBottom = size.height - bottomReserved - kRadius - 12;
    final double areaLeft   = kRadius + 12;
    final double areaRight  = size.width  - kRadius - 12;
    final double areaW = areaRight - areaLeft;
    final double areaH = areaBottom - areaTop;

    final placed = <Offset>[];
    final tokens = <GameToken>[];

    for (final n in numValues) {
      Offset? pos;
      for (int i = 0; i < 800 && pos == null; i++) {
        final c = Offset(
          areaLeft + _rng.nextDouble() * areaW,
          areaTop  + _rng.nextDouble() * areaH,
        );
        if (_noOverlap(c, placed)) pos = c;
      }
      if (pos == null) {
        outer:
        for (double y = areaTop; y <= areaBottom; y += kMinDist * 0.9) {
          for (double x = areaLeft; x <= areaRight; x += kMinDist * 0.9) {
            final c = Offset(x, y);
            if (_noOverlap(c, placed)) { pos = c; break outer; }
          }
        }
      }
      pos ??= Offset(areaLeft + areaW / 2, areaTop + areaH / 2);
      placed.add(pos);
      tokens.add(GameToken(
        type: TokenType.number,
        value: n,
        isDouble: n >= 10,
        position: pos,
      ));
    }

    // İşaretler altta — 4 adet eşit aralıklı
    final opSpacing = size.width / (kOps.length + 1);
    final opY = size.height - bottomReserved + kRadius + 6;
    for (int i = 0; i < kOps.length; i++) {
      tokens.add(GameToken(
        type: TokenType.operator,
        value: kOps[i],
        position: Offset(opSpacing * (i + 1), opY),
      ));
    }

    // = üstte ortada
    tokens.add(GameToken(
      type: TokenType.equals,
      value: '=',
      position: Offset(size.width / 2, kRadius + 8),
    ));

    return tokens;
  }

  static bool _noOverlap(Offset pos, List<Offset> placed) {
    for (final e in placed) {
      if ((pos - e).distance < kMinDist) return false;
    }
    return true;
  }

  // ── Soldan sağa hesaplama, öncelik yok ──
  static double? calcSequential(List<dynamic> tokenValues) {
    if (tokenValues.isEmpty) return null;
    final nums = <double>[];
    final ops  = <String>[];
    bool expectNum = true;
    for (final t in tokenValues) {
      final isOp = kOps.contains(t);
      if (expectNum) {
        if (isOp) return null;
        nums.add((t as num).toDouble());
        expectNum = false;
      } else {
        if (!isOp) return null;
        ops.add(t as String);
        expectNum = true;
      }
    }
    if (nums.isEmpty) return null;
    double result = nums[0];
    for (int i = 0; i < ops.length; i++) {
      if (i + 1 >= nums.length) return null;
      final b = nums[i + 1];
      switch (ops[i]) {
        case '+': result += b; break;
        case '-': result -= b; break;
        case '×': result *= b; break;
        case '÷':
          if (b == 0) return null;
          final d = result / b;
          if (d != d.roundToDouble()) return null;
          result = d;
          break;
      }
    }
    return result;
  }

  // ── Brute-force doğrulama: her sayı ve işaret bir kez ──
  static ValidationResult validate(List<int> nums, int tgt) {
    ValidationResult? best;

    for (int len = 2; len <= nums.length.clamp(0, 5); len++) {
      final opCount = len - 1;
      if (opCount > kOps.length) continue;

      final numSubsets = _getSubsets(nums, len);
      final opSubsets  = _getSubsets(kOps, opCount);
      final opPerms    = <List<String>>[];
      for (final sub in opSubsets) {
        _permutations(sub).forEach((p) => opPerms.add(p.cast<String>()));
      }

      for (final numSub in numSubsets) {
        for (final numPerm in _permutations(numSub)) {
          for (final opPerm in opPerms) {
            final vals = <dynamic>[];
            for (int i = 0; i < numPerm.length; i++) {
              vals.add(numPerm[i]);
              if (i < opPerm.length) vals.add(opPerm[i]);
            }
            final res = calcSequential(vals);
            if (res == null) continue;
            final diff = (res - tgt).abs();
            if (diff == 0) {
              return ValidationResult(
                found: true, exact: true,
                nums: numPerm.cast<int>(), ops: opPerm,
                result: res, diff: 0,
              );
            }
            if (best == null || diff < best.diff) {
              best = ValidationResult(
                found: true, exact: false,
                nums: numPerm.cast<int>(), ops: opPerm,
                result: res, diff: diff,
              );
            }
          }
        }
      }
    }
    if (best != null && best.diff <= 10) return best;
    return ValidationResult(found: false);
  }

  static List<List<T>> _getSubsets<T>(List<T> arr, int len) {
    if (len == 0) return [[]];
    if (arr.length < len) return [];
    final withFirst = _getSubsets(arr.sublist(1), len - 1)
        .map((s) => [arr[0], ...s]).toList();
    return [...withFirst, ..._getSubsets(arr.sublist(1), len)];
  }

  static List<List<T>> _permutations<T>(List<T> arr) {
    if (arr.length <= 1) return [List.from(arr)];
    final result = <List<T>>[];
    for (int i = 0; i < arr.length; i++) {
      final rest = [...arr.sublist(0, i), ...arr.sublist(i + 1)];
      for (final p in _permutations(rest)) {
        result.add([arr[i], ...p]);
      }
    }
    return result;
  }

  // ── Seri bonusu ──
  static int streakBonus(int streak) {
    if (streak < 2) return 0;
    return (streak - 1) * 5;
  }

  static List<dynamic> extractTokenValues(List<ExprToken> expr) {
    return expr
        .where((t) => t.type != TokenType.equals)
        .map((t) => t.type == TokenType.number ? t.value as int : t.value as String)
        .toList();
  }

  static String buildExprString(List<ExprToken> expr) =>
      extractTokenValues(expr).join(' ');

  static double? evaluateExpr(List<ExprToken> expr) =>
      calcSequential(extractTokenValues(expr));
}

class ValidationResult {
  final bool found;
  final bool exact;
  final List<int> nums;
  final List<String> ops;
  final double result;
  final double diff;

  ValidationResult({
    required this.found,
    this.exact = false,
    this.nums = const [],
    this.ops = const [],
    this.result = 0,
    this.diff = double.maxFinite,
  });
}

// İfade token modeli (seçim sırası için)
class ExprToken {
  final TokenType type;
  final dynamic value;
  final int? numIdx; // sayılar için orijinal index

  ExprToken({required this.type, required this.value, this.numIdx});
}
