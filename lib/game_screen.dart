import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'game_logic.dart';
import 'game_painter.dart';
import 'result_sheet.dart';
import 'audio_service.dart';

const double kTopReserved    = kRadius * 2 + 20;
const double kBottomReserved = kRadius * 2 + 24;

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  int target = 0;
  List<GameToken> tokens = [];
  List<ExprToken> expr = [];
  Set<String> usedOps = {};

  int scTotal = 0, scRound = 0, streak = 0;
  bool exactFound = false;
  int hintLevel = 0;           // 0=basılmadı 1=genel 2=ilk adım 3=tam(biter)
  String hintText = '';
  int hintStyle = 0;           // 1=mor 2=turuncu 3=kırmızı

  ValidationResult? bestSolution;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;
  late AnimationController _exactCtrl;

  final GlobalKey _canvasKey = GlobalKey();
  Size _canvasSize = const Size(380, 560);

  final _audio = AudioService.instance;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.1)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _exactCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateCanvasSize();
      _newRound();
    });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _exactCtrl.dispose();
    super.dispose();
  }

  void _updateCanvasSize() {
    final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) _canvasSize = box.size;
  }

  // ── Yeni tur ──────────────────────────────────────────────
  void _newRound() {
    _updateCanvasSize();
    _audio.newRound();
    setState(() {
      scRound++;
      target = GameLogic.generateTarget();
      tokens = GameLogic.generateTokens(_canvasSize,
          topReserved: kTopReserved, bottomReserved: kBottomReserved);
      expr = []; usedOps = {}; exactFound = false;
      hintLevel = 0; hintText = ''; hintStyle = 0;
    });
    Future.microtask(() {
      final numVals = tokens
          .where((t) => t.type == TokenType.number)
          .map((t) => t.value as int)
          .toList();
      int attempts = 0;
      while (attempts < 200) {
        attempts++;
        final res = GameLogic.validate(numVals, target);
        if (res.found) { setState(() => bestSolution = res); return; }
        setState(() => target = GameLogic.generateTarget());
      }
      setState(() => bestSolution = null);
    });
  }

  void _resetRound() {
    setState(() {
      for (final t in tokens) t.used = false;
      expr = []; usedOps = {}; exactFound = false;
      hintLevel = 0; hintText = ''; hintStyle = 0;
    });
  }

  // ── Kademeli ipucu ─────────────────────────────────────────
  void _hint() {
    final sol = bestSolution;
    if (sol == null || !sol.found) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('İpucu bulunamadı.'),
          duration: Duration(seconds: 2)));
      return;
    }

    _audio.hint();

    setState(() {
      hintLevel++;
      if (hintLevel == 1) {
        hintStyle = 1;
        hintText = sol.exact
            ? '✓ Bu sayılarla tam sonuca ulaşmak mümkün!'
            : '≈ Tam sonuç mümkün değil — ${sol.diff.round()} farkla çok yakına gelebilirsin.';
      } else if (hintLevel == 2) {
        hintStyle = 2;
        final firstNum = sol.nums.isNotEmpty ? sol.nums[0] : '?';
        final firstOp  = sol.ops.isNotEmpty  ? sol.ops[0]  : '';
        hintText = firstOp.isNotEmpty
            ? '2. İpucu: $firstNum $firstOp ile başla.'
            : '2. İpucu: $firstNum ile başla.';
      } else if (hintLevel == 3) {
        hintStyle = 3;
        final parts = <dynamic>[];
        for (int i = 0; i < sol.nums.length; i++) {
          parts.add(sol.nums[i]);
          if (i < sol.ops.length) parts.add(sol.ops[i]);
        }
        hintText = 'Tam çözüm: ${parts.join(' ')} = ${sol.result.toInt()}  (0 puan)';
        exactFound = true;
      }
    });

    if (hintLevel == 3) {
      _audio.hintFinal();
      Future.delayed(const Duration(milliseconds: 1200),
          () => _showResult(bestSolution!.result, forcedByHint: true));
    }
  }

  // ── Sayı seç ──────────────────────────────────────────────
  void _selectNum(int idx) {
    if (exactFound) return;
    final token = tokens[idx];
    if (token.used || token.type != TokenType.number) return;
    final last = expr.isNotEmpty ? expr.last : null;
    if (last != null && last.type != TokenType.operator) return;
    _audio.tapNum();
    setState(() {
      token.used = true;
      expr.add(ExprToken(type: TokenType.number, value: token.value, numIdx: idx));
    });
    _updateLive();
    _checkExact();
  }

  // ── İşaret seç ────────────────────────────────────────────
  void _selectOp(String op) {
    if (exactFound || usedOps.contains(op)) return;
    final last = expr.isNotEmpty ? expr.last : null;
    if (last == null || last.type != TokenType.number) return;
    _audio.tapOp();
    setState(() {
      usedOps.add(op);
      for (final t in tokens) {
        if (t.type == TokenType.operator && t.value == op && !t.used) {
          t.used = true; break;
        }
      }
      expr.add(ExprToken(type: TokenType.operator, value: op));
    });
    _updateLive();
  }

  // ── Geri al ───────────────────────────────────────────────
  void _clearLast() {
    if (exactFound || expr.isEmpty) return;
    _audio.delete_();
    setState(() {
      final last = expr.removeLast();
      if (last.type == TokenType.number && last.numIdx != null) {
        tokens[last.numIdx!].used = false;
      }
      if (last.type == TokenType.operator) {
        usedOps.remove(last.value);
        for (final t in tokens) {
          if (t.type == TokenType.operator && t.value == last.value && t.used) {
            t.used = false; break;
          }
        }
      }
    });
    _updateLive();
  }

  // ── Eşittir ───────────────────────────────────────────────
  void _doEquals() {
    if (exactFound) return;
    final res = GameLogic.evaluateExpr(expr);
    if (res == null || res.isNaN) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Geçerli bir ifade oluştur!'),
          duration: Duration(seconds: 1)));
      return;
    }
    _audio.equals_();
    _showResult(res);
  }

  void _updateLive() {
    final res = GameLogic.evaluateExpr(expr);

    setState(() {
      if (res == null || res.isNaN) return;
    });
    // live display update handled in build via expr list

  }

  void _checkExact() {
    final last = expr.isNotEmpty ? expr.last : null;
    if (last == null || last.type != TokenType.number) return;
    final res = GameLogic.evaluateExpr(expr);
    if (res != null && res == target.toDouble()) {
      _audio.exact();
      setState(() => exactFound = true);
      _exactCtrl.forward(from: 0);
      Future.delayed(const Duration(milliseconds: 500), () => _showResult(res));
    }
  }

  void _showResult(double res, {bool forcedByHint = false}) {
    final diff = (target - res).abs();
    int base, bonus;
    String badge; Color badgeBg, badgeTextColor, numColor;

    if (forcedByHint) {
      streak = 0; base = 0; bonus = 0;
      badge = 'İpucu kullanıldı — 0 puan';
      badgeBg = const Color(0xFFFAECE7);
      badgeTextColor = const Color(0xFF712B13);
      numColor = const Color(0xFF444441);
    } else if (diff == 0) {
      streak++;
      base = 10;
      bonus = GameLogic.streakBonus(streak);
      final bonusTxt = bonus > 0 ? ' (+$bonus seri)' : '';
      badge = 'Tam isabet! +${base + bonus} puan$bonusTxt';
      badgeBg = const Color(0xFFE1F5EE);
      badgeTextColor = const Color(0xFF085041);
      numColor = const Color(0xFF0F6E56);
      if (streak >= 2) _audio.streak();
    } else if (diff <= 10) {
      streak = 0;
      base = (10 - diff.round()).clamp(0, 10);
      bonus = 0;
      badge = 'Yakın! +$base puan  (fark ${diff.round()})';
      badgeBg = const Color(0xFFFAEEDA);
      badgeTextColor = const Color(0xFF633806);
      numColor = const Color(0xFF854F0B);
      _audio.close_();
    } else {
      streak = 0; base = 0; bonus = 0;
      badge = 'Fark çok büyük — 0 puan';
      badgeBg = const Color(0xFFF1EFE8);
      badgeTextColor = const Color(0xFF444441);
      numColor = const Color(0xFF444441);
    }

    setState(() => scTotal += base + bonus);

    final result = GameResult(
      result: res, target: target,
      expression: GameLogic.buildExprString(expr),
      basePts: base, bonusPts: bonus,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ResultSheet(
        result: result, streak: streak,
        onRetry: () { Navigator.pop(context); _resetRound(); },
        onNext:  () { Navigator.pop(context); _newRound(); },
      ),
    );
  }

  // ── Canlı hesap ───────────────────────────────────────────
  double? get _liveResult => GameLogic.evaluateExpr(expr);
  String get _liveExprStr => GameLogic.buildExprString(expr);

  // ── Build ─────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final liveRes = _liveResult;
    final liveDiff = liveRes != null ? (target - liveRes).abs() : null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7F4),
      body: Column(children: [
        // ── Header ──────────────────────────────────────────
        Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(14, top + 10, 14, 10),
          child: Row(children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _chip('Puan', '$scTotal', const Color(0xFF3C3489), const Color(0xFFEEEDFE)),
              const SizedBox(height: 4),
              if (streak >= 2)
                _chip('Seri', '${streak}×', const Color(0xFF085041), const Color(0xFFE1F5EE))
              else
                _chip('Tur', '$scRound', const Color(0xFF444441), const Color(0xFFF1EFE8)),
            ]),

            Expanded(child: Column(children: [
              const Text('HEDEF', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600,
                  color: Color(0xFF888780), letterSpacing: 1.2)),
              AnimatedBuilder(
                animation: _pulseAnim,
                builder: (_, child) => Transform.scale(
                  scale: exactFound ? _pulseAnim.value : 1.0, child: child),
                child: Text('$target', style: TextStyle(
                  fontSize: 40, fontWeight: FontWeight.w500, height: 1.1,
                  color: exactFound ? const Color(0xFF0F6E56) : const Color(0xFF2C2C2A),
                )),
              ),
            ])),

            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(children: [
                // Ses toggle
                GestureDetector(
                  onTap: () { _audio.toggleMute(); setState(() {}); },
                  child: _smallBtn(
                    _audio.muted ? 'Ses kapalı' : 'Ses açık',
                    const Color(0xFF5F5E5A), const Color(0xFFF1EFE8),
                    icon: _audio.muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(onTap: _newRound,
                    child: _smallBtn('Yeni tur', const Color(0xFF5F5E5A), const Color(0xFFF1EFE8))),
              ]),
              const SizedBox(height: 6),
              // Fark badge
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: exactFound ? const Color(0xFFE1F5EE) : const Color(0xFFF1EFE8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  liveDiff == null ? '—'
                      : liveDiff == 0 ? 'Tam!'
                      : 'Fark ${liveDiff.toInt()}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: liveDiff == null ? const Color(0xFF888780)
                          : liveDiff == 0 ? const Color(0xFF0F6E56)
                          : liveDiff <= 10 ? const Color(0xFF854F0B)
                          : const Color(0xFF888780)),
                ),
              ),
              const SizedBox(height: 4),
              // İpucu butonu
              GestureDetector(
                onTap: hintLevel < 3 ? _hint : null,
                child: Stack(clipBehavior: Clip.none, children: [
                  _smallBtn(
                    hintLevel == 0 ? 'İpucu'
                        : hintLevel == 1 ? 'İpucu 2'
                        : hintLevel == 2 ? 'İpucu 3' : 'İpucu ✓',
                    const Color(0xFF3C3489), const Color(0xFFEEEDFE),
                  ),
                  if (hintLevel < 3)
                    Positioned(
                      top: -6, right: -6,
                      child: Container(
                        width: 16, height: 16,
                        decoration: const BoxDecoration(
                          color: Color(0xFFD85A30),
                          shape: BoxShape.circle,
                        ),
                        child: Center(child: Text('${hintLevel + 1}',
                            style: const TextStyle(fontSize: 10, color: Colors.white,
                                fontWeight: FontWeight.w600))),
                      ),
                    ),
                ]),
              ),
            ]),
          ]),
        ),

        // ── Canlı ifade ─────────────────────────────────────
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Column(children: [
            if (_liveExprStr.isNotEmpty)
              Text(_liveExprStr, style: const TextStyle(fontSize: 12, color: Color(0xFF888780)),
                  overflow: TextOverflow.ellipsis),
            if (liveRes != null)
              Text('= ${liveRes % 1 == 0 ? liveRes.toInt() : liveRes.toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500,
                      color: exactFound ? const Color(0xFF0F6E56) : const Color(0xFF444441))),
          ]),
        ),

        // ── İpucu kutusu ────────────────────────────────────
        if (hintText.isNotEmpty)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: hintStyle == 1 ? const Color(0xFFEEEDFE)
                  : hintStyle == 2 ? const Color(0xFFFAEEDA)
                  : const Color(0xFFFAECE7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hintStyle == 1 ? const Color(0xFFAFA9EC)
                    : hintStyle == 2 ? const Color(0xFFEF9F27)
                    : const Color(0xFFD85A30),
              ),
            ),
            child: Text(hintText,
                style: TextStyle(
                  fontSize: 13,
                  color: hintStyle == 1 ? const Color(0xFF3C3489)
                      : hintStyle == 2 ? const Color(0xFF633806)
                      : const Color(0xFF712B13),
                ),
                textAlign: TextAlign.center),
          ),

        // ── Oyun alanı ──────────────────────────────────────
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _handleTap(d.localPosition),
            child: CustomPaint(
              key: _canvasKey,
              painter: GameBoardPainter(tokens: List.from(tokens), exactFound: exactFound),
              child: const SizedBox.expand(),
            ),
          ),
        ),

        // ── Alt bar ─────────────────────────────────────────
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _opCircle('+'),
            _opCircle('-'),
            _delCircle(),
            _eqCircle(),
            _opCircle('×'),
            _opCircle('÷'),
          ]),
        ),

        Container(
          color: Colors.white,
          padding: const EdgeInsets.only(bottom: 8),
          child: const Text('Rakam → işlem → rakam → = ile bitir',
              style: TextStyle(fontSize: 11, color: Color(0xFFB4B2A9)),
              textAlign: TextAlign.center),
        ),
      ]),
    );
  }

  void _handleTap(Offset pos) {
    for (int i = 0; i < tokens.length; i++) {
      if ((tokens[i].position - pos).distance <= kRadius + 6) {
        if (tokens[i].type == TokenType.number) { _selectNum(i); return; }
        if (tokens[i].type == TokenType.equals)  { _doEquals(); return; }
      }
    }
  }

  Widget _chip(String label, String val, Color text, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: RichText(text: TextSpan(children: [
        TextSpan(text: '$label ', style: TextStyle(fontSize: 11, color: text.withOpacity(0.7))),
        TextSpan(text: val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: text)),
      ])),
    );
  }

  Widget _smallBtn(String label, Color text, Color bg, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: text),
          const SizedBox(width: 4),
        ],
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: text)),
      ]),
    );
  }

  Widget _opCircle(String op) {
    final used = usedOps.contains(op);
    return GestureDetector(
      onTap: () => _selectOp(op),
      child: Container(
        width: 50, height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.3, -0.4),
            radius: 0.9,
            colors: used
                ? [const Color(0xFFD3D1C7), const Color(0xFF888780)]
                : [const Color(0xFFFAD48A), const Color(0xFF633806)],
          ),
          boxShadow: used ? const [] : [
            BoxShadow(color: Color(0x66633806), blurRadius: 8, offset: Offset(0, 4)),
            BoxShadow(color: Color(0x33633806), blurRadius: 3, offset: Offset(0, 2)),
          ],
        ),
        child: Center(child: Text(op == '-' ? '−' : op,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500,
                color: used ? const Color(0xAAFFFFFF) : Colors.white))),
      ),
    );
  }

  Widget _delCircle() {
    return GestureDetector(
      onTap: _clearLast,
      child: Container(
        width: 50, height: 50,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: Alignment(-0.3, -0.4), radius: 0.9,
            colors: [Color(0xFFF0997B), Color(0xFF712B13)],
          ),
          boxShadow: [
            BoxShadow(color: Color(0x66712B13), blurRadius: 8, offset: Offset(0, 4)),
          ],
        ),
        child: const Center(child: Icon(Icons.backspace_outlined, size: 22, color: Colors.white)),
      ),
    );
  }

  Widget _eqCircle() {
    return GestureDetector(
      onTap: _doEquals,
      child: Container(
        width: 50, height: 50,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: Alignment(-0.3, -0.4), radius: 0.9,
            colors: [Color(0xFFAFA9EC), Color(0xFF26215C)],
          ),
          boxShadow: [
            BoxShadow(color: Color(0x6626215C), blurRadius: 8, offset: Offset(0, 4)),
          ],
        ),
        child: const Center(child: Text('=',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: Colors.white))),
      ),
    );
  }
}
