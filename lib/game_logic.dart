import 'dart:math';
import 'package:flutter/material.dart';
import 'models.dart';

const double kRadius  = 0.105; // canvas genişliğinin oranı (initState'te çözülür)
const double kRadiusPx = 38.0; // sabit fallback
const List<String> kOps = ['+', '-', '×', '÷'];

class GameLogic {
  static final Random _rng = Random();

  static int generateTarget() => 100 + _rng.nextInt(900);

  /// Sayılar: canvas merkezinden r=W*0.355 yarıçaplı çemberde eşit açıyla
  static List<GameToken> generateTokens(Size size) {
    final singles = <int>[];
    while (singles.length < 5) {
      final n = 1 + _rng.nextInt(9);
      if (!singles.contains(n)) singles.add(n);
    }
    final dbl = [25, 50, 75][_rng.nextInt(3)];
    final numValues = [...singles, dbl]..shuffle(_rng);

    final cx = size.width  / 2;
    final cy = size.height / 2;
    final r  = size.width  * 0.355;
    final n  = numValues.length;

    return List.generate(n, (i) {
      final angle = -pi / 2 + (2 * pi * i) / n;
      return GameToken(
        type: TokenType.number,
        value: numValues[i],
        isDouble: numValues[i] >= 10,
        position: Offset(cx + r * cos(angle), cy + r * sin(angle)),
      );
    });
  }

  // ── Hesaplama: soldan sağa, öncelik yok ──
  static double? calcSequential(List<dynamic> vals) {
    if (vals.isEmpty) return null;
    final ns = <double>[], os = <String>[];
    bool expNum = true;
    for (final t in vals) {
      final isOp = kOps.contains(t);
      if (expNum) {
        if (isOp) return null;
        ns.add((t as num).toDouble());
        expNum = false;
      } else {
        if (!isOp) return null;
        os.add(t as String);
        expNum = true;
      }
    }
    if (ns.isEmpty) return null;
    double r = ns[0];
    for (int i = 0; i < os.length; i++) {
      if (i + 1 >= ns.length) return null;
      final b = ns[i + 1];
      switch (os[i]) {
        case '+': r += b; break;
        case '-': r -= b; break;
        case '×': r *= b; break;
        case '÷':
          if (b == 0) return null;
          final d = r / b;
          if (d != d.roundToDouble()) return null;
          r = d;
          break;
      }
    }
    return r;
  }

  // ── Brute-force doğrulama ──
  static ValidationResult validate(List<int> nums, int tgt) {
    ValidationResult? best;
    for (int len = 2; len <= nums.length.clamp(0, 5); len++) {
      final oc = len - 1;
      if (oc > kOps.length) continue;
      final nss = _subs(nums, len);
      final opPerms = <List<String>>[];
      for (final sub in _subs(kOps, oc)) {
        _perms(sub).forEach((p) => opPerms.add(p.cast<String>()));
      }
      for (final ns in nss) {
        for (final np in _perms(ns)) {
          for (final op in opPerms) {
            final vals = <dynamic>[];
            for (int i = 0; i < np.length; i++) {
              vals.add(np[i]);
              if (i < op.length) vals.add(op[i]);
            }
            final res = calcSequential(vals);
            if (res == null) continue;
            final df = (res - tgt).abs();
            if (df == 0) return ValidationResult(found: true, exact: true, nums: np.cast<int>(), ops: op, result: res, diff: 0);
            if (best == null || df < best.diff) best = ValidationResult(found: true, nums: np.cast<int>(), ops: op, result: res, diff: df);
          }
        }
      }
    }
    if (best != null && best.diff <= 10) return best;
    return ValidationResult(found: false);
  }

  static List<List<T>> _subs<T>(List<T> a, int k) {
    if (k == 0) return [[]];
    if (a.length < k) return [];
    return [..._subs(a.sublist(1), k - 1).map((s) => [a[0], ...s]), ..._subs(a.sublist(1), k)];
  }

  static List<List<T>> _perms<T>(List<T> a) {
    if (a.length <= 1) return [List.from(a)];
    final r = <List<T>>[];
    for (int i = 0; i < a.length; i++) {
      final rest = [...a.sublist(0, i), ...a.sublist(i + 1)];
      for (final p in _perms(rest)) r.add([a[i], ...p]);
    }
    return r;
  }

  static int streakBonus(int streak) => streak < 2 ? 0 : (streak - 1) * 5;

  static List<dynamic> extractTokenValues(List<ExprToken> expr) =>
      expr.map((t) => t.type == TokenType.number ? t.value as int : t.value as String).toList();

  static String buildExprString(List<ExprToken> expr) =>
      extractTokenValues(expr).join(' ');

  static double? evaluateExpr(List<ExprToken> expr) =>
      calcSequential(extractTokenValues(expr));
}

class ValidationResult {
  final bool found, exact;
  final List<int> nums;
  final List<String> ops;
  final double result, diff;
  const ValidationResult({
    required this.found, this.exact = false,
    this.nums = const [], this.ops = const [],
    this.result = 0, this.diff = double.maxFinite,
  });
}

class ExprToken {
  final TokenType type;
  final dynamic value;
  final int? numIdx;
  const ExprToken({required this.type, required this.value, this.numIdx});
}
