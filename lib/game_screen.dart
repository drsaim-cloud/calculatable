import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'game_logic.dart';
import 'game_painter.dart';
import 'result_sheet.dart';
import 'audio_service.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  int target = 0;
  List<GameToken> tokens = [];
  List<ExprToken> expr   = [];
  Set<String> usedOps    = {};

  int scTotal = 0, scRound = 0, streak = 0;
  bool exactFound = false;
  int  hintLevel  = 0;
  String hintText = '';
  int    hintStyle = 0;

  ValidationResult? bestSolution;

  late AnimationController _pulseCtrl;
  late Animation<double>   _pulseAnim;

  final GlobalKey _canvasKey = GlobalKey();
  Size _canvasSize = const Size(380, 380);
  double _numRadius = 38.0;

  final _audio = AudioService.instance;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700))
      ..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.08)
        .animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateSize();
      _newRound();
    });
  }

  @override
  void dispose() { _pulseCtrl.dispose(); super.dispose(); }

  void _updateSize() {
    final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      _canvasSize = box.size;
      _numRadius  = _canvasSize.width * 0.105;
    }
  }

  // ── Yeni tur ──────────────────────────────────────────────
  void _newRound() {
    _updateSize();
    _audio.newRound();
    setState(() {
      scRound++;
      target  = GameLogic.generateTarget();
      tokens  = GameLogic.generateTokens(_canvasSize);
      expr    = []; usedOps = {}; exactFound = false;
      hintLevel = 0; hintText = ''; hintStyle = 0;
      bestSolution = null;
    });
    Future.microtask(() {
      final ns = tokens.map((t) => t.value as int).toList();
      for (int att = 0; att < 200; att++) {
        final r = GameLogic.validate(ns, target);
        if (r.found) { setState(() => bestSolution = r); return; }
        setState(() => target = GameLogic.generateTarget());
      }
    });
  }

  void _resetRound() {
    setState(() {
      for (final t in tokens) t.used = false;
      expr = []; usedOps = {}; exactFound = false;
      hintLevel = 0; hintText = ''; hintStyle = 0;
    });
  }

  // ── Tıklama ───────────────────────────────────────────────
  void _handleTap(Offset local) {
    if (exactFound) return;
    for (int i = 0; i < tokens.length; i++) {
      if ((tokens[i].position - local).distance <= _numRadius + 8) {
        _selectNum(i); return;
      }
    }
  }

  void _selectNum(int idx) {
    final t = tokens[idx];
    if (t.used) return;
    final last = expr.isNotEmpty ? expr.last : null;
    if (last != null && last.type != TokenType.operator) return;
    _audio.tapNum();
    setState(() {
      t.used = true;
      expr.add(ExprToken(type: TokenType.number, value: t.value, numIdx: idx));
    });
    _checkExact();
  }

  void _selectOp(String op) {
    if (exactFound || usedOps.contains(op)) return;
    final last = expr.isNotEmpty ? expr.last : null;
    if (last == null || last.type != TokenType.number) return;
    _audio.tapOp();
    setState(() {
      usedOps.add(op);
      expr.add(ExprToken(type: TokenType.operator, value: op));
    });
  }

  void _clearLast() {
    if (exactFound || expr.isEmpty) return;
    _audio.delete_();
    setState(() {
      final last = expr.removeLast();
      if (last.type == TokenType.number && last.numIdx != null) {
        tokens[last.numIdx!].used = false;
      }
      if (last.type == TokenType.operator) usedOps.remove(last.value);
    });
  }

  void _doEquals() {
    if (exactFound) return;
    final res = GameLogic.evaluateExpr(expr);
    if (res == null || res.isNaN) { HapticFeedback.lightImpact(); return; }
    _audio.equals_();
    _showResult(res);
  }

  void _checkExact() {
    final last = expr.isNotEmpty ? expr.last : null;
    if (last == null || last.type != TokenType.number) return;
    final res = GameLogic.evaluateExpr(expr);
    if (res != null && res == target.toDouble()) {
      _audio.exact();
      setState(() => exactFound = true);
      Future.delayed(const Duration(milliseconds: 500), () => _showResult(res));
    }
  }

  // ── İpucu ─────────────────────────────────────────────────
  void _hint() {
    final sol = bestSolution;
    if (sol == null || !sol.found) return;
    _audio.hint();
    setState(() {
      hintLevel++;
      if (hintLevel == 1) {
        hintStyle = 1;
        hintText = sol.exact
            ? 'Bu sayılarla tam sonuca ulaşmak mümkün!'
            : '${sol.diff.round()} farkla yakına gelebilirsin.';
      } else if (hintLevel == 2) {
        hintStyle = 2;
        final f = sol.nums.isNotEmpty ? '${sol.nums[0]}' : '?';
        final o = sol.ops.isNotEmpty  ? sol.ops[0] : '';
        hintText = o.isNotEmpty ? '$f $o ile başla.' : '$f ile başla.';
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

  // ── Sonuç ─────────────────────────────────────────────────
  void _showResult(double res, {bool forcedByHint = false}) {
    final diff = (target - res).abs();
    int base, bonus;
    if (forcedByHint) {
      streak = 0; base = 0; bonus = 0;
    } else if (diff == 0) {
      streak++;
      base  = 10;
      bonus = GameLogic.streakBonus(streak);
      if (streak >= 2) _audio.streak();
    } else if (diff <= 10) {
      streak = 0; base = (10 - diff.round()).clamp(0, 10); bonus = 0;
      _audio.close_();
    } else {
      streak = 0; base = 0; bonus = 0;
    }
    setState(() => scTotal += base + bonus);

    final gr = GameResult(
      result: res, target: target,
      expression: GameLogic.buildExprString(expr),
      basePts: base, bonusPts: bonus,
    );
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ResultSheet(
        result: gr, streak: streak,
        onRetry: () { Navigator.pop(context); _resetRound(); },
        onNext:  () { Navigator.pop(context); _newRound(); },
      ),
    );
  }

  double? get _liveRes => GameLogic.evaluateExpr(expr);
  String  get _liveStr => GameLogic.buildExprString(expr);

  // ── Build ─────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final top   = MediaQuery.of(context).padding.top;
    final bot   = MediaQuery.of(context).padding.bottom;
    final liveR = _liveRes;

    return Scaffold(
      backgroundColor: const Color(0xFFF0EFF8),
      body: Column(children: [

        // ── Header ──────────────────────────────────────────
        Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(14, top + 10, 14, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _chip('Puan', '$scTotal', const Color(0xFF3C3489), const Color(0xFFEEEDFE)),
              const SizedBox(height: 4),
              if (streak >= 2)
                _chip('Seri', '${streak}×', const Color(0xFF085041), const Color(0xFFE1F5EE))
              else
                _chip('Tur', '$scRound', const Color(0xFF444441), const Color(0xFFF1EFE8)),
            ]),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(children: [
                GestureDetector(
                  onTap: () { _audio.toggleMute(); setState(() {}); },
                  child: _pill(
                    _audio.muted ? 'Ses kapalı' : 'Ses açık',
                    const Color(0xFF5F5E5A), const Color(0xFFF1EFE8),
                    icon: _audio.muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(onTap: _newRound,
                    child: _pill('Yeni tur', const Color(0xFF5F5E5A), const Color(0xFFF1EFE8))),
              ]),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: hintLevel < 3 ? _hint : null,
                child: Stack(clipBehavior: Clip.none, children: [
                  _pill(
                    hintLevel == 0 ? 'İpucu'
                        : hintLevel == 1 ? 'İpucu 2'
                        : hintLevel == 2 ? 'İpucu 3' : 'İpucu ✓',
                    const Color(0xFF3C3489), const Color(0xFFEEEDFE),
                  ),
                  if (hintLevel < 3)
                    Positioned(top: -5, right: -5,
                      child: Container(
                        width: 15, height: 15,
                        decoration: const BoxDecoration(color: Color(0xFFD85A30), shape: BoxShape.circle),
                        child: Center(child: Text('${hintLevel + 1}',
                            style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w600))),
                      )),
                ]),
              ),
            ]),
          ]),
        ),

        // ── İfade satırı ────────────────────────────────────
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          width: double.infinity,
          child: _liveStr.isEmpty
              ? const Text('Rakam → işlem → rakam...',
                  style: TextStyle(fontSize: 12, color: Color(0xFFB4B2A9)),
                  textAlign: TextAlign.center)
              : Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
                  ..._liveStr.split(' ').map((s) {
                    final isOp = kOps.contains(s);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isOp ? const Color(0xFFFAEEDA) : const Color(0xFFE1F5EE),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(s, style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500,
                        color: isOp ? const Color(0xFF633806) : const Color(0xFF085041),
                      )),
                    );
                  }),
                ]),
        ),

        // ── İpucu kutusu ────────────────────────────────────
        if (hintText.isNotEmpty)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: hintStyle == 1 ? const Color(0xFFEEEDFE)
                  : hintStyle == 2 ? const Color(0xFFFAEEDA)
                  : const Color(0xFFFAECE7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: hintStyle == 1
                  ? const Color(0xFFAFA9EC)
                  : hintStyle == 2
                      ? const Color(0xFFEF9F27)
                      : const Color(0xFFD85A30)),
            ),
            child: Text(hintText,
                style: TextStyle(fontSize: 12,
                    color: hintStyle == 1 ? const Color(0xFF3C3489)
                        : hintStyle == 2 ? const Color(0xFF633806)
                        : const Color(0xFF712B13)),
                textAlign: TextAlign.center),
          ),

        // ── Oyun alanı ──────────────────────────────────────
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
              if (box == null) return;
              _handleTap(box.globalToLocal(d.globalPosition));
            },
            child: AnimatedBuilder(
              animation: _pulseAnim,
              builder: (_, __) => CustomPaint(
                key: _canvasKey,
                painter: GameBoardPainter(
                  tokens: List.from(tokens),
                  exactFound: exactFound,
                  liveResult: liveR,
                  target: target,
                  pulseScale: exactFound ? _pulseAnim.value : 1.0,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),

        // ── Alt bar: + - ⌫ = × ÷ ────────────────────────────
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _opBall('+'),
            _opBall('-'),
            _delBall(),
            _eqBall(),
            _opBall('×'),
            _opBall('÷'),
          ]),
        ),

        Container(color: Colors.white, height: bot + 4),
      ]),
    );
  }

  // ── Yardımcı ──────────────────────────────────────────────
  Widget _chip(String lbl, String val, Color text, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
    child: RichText(text: TextSpan(children: [
      TextSpan(text: '$lbl ', style: TextStyle(fontSize: 11, color: text.withOpacity(0.7))),
      TextSpan(text: val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: text)),
    ])),
  );

  Widget _pill(String lbl, Color text, Color bg, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 13, color: text), const SizedBox(width: 4)],
      Text(lbl, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: text)),
    ]),
  );

  Widget _opBall(String op) {
    final used = usedOps.contains(op);
    return GestureDetector(
      onTap: () => _selectOp(op),
      child: _ball(
        child: Text(op == '-' ? '−' : op,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500,
                color: used ? Colors.white.withOpacity(0.4) : Colors.white)),
        colors: used
            ? [const Color(0xFFD3D1C7), const Color(0xFF888780)]
            : [const Color(0xFFFAC775), const Color(0xFF633806)],
        shadow: used ? const Color(0xFF888780) : const Color(0xFF633806),
      ),
    );
  }

  Widget _delBall() => GestureDetector(
    onTap: _clearLast,
    child: _ball(
      child: const Icon(Icons.backspace_outlined, size: 22, color: Colors.white),
      colors: [const Color(0xFFF0997B), const Color(0xFF712B13)],
      shadow: const Color(0xFF712B13),
    ),
  );

  Widget _eqBall() => GestureDetector(
    onTap: _doEquals,
    child: _ball(
      child: const Text('=', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: Colors.white)),
      colors: [const Color(0xFFAFA9EC), const Color(0xFF26215C)],
      shadow: const Color(0xFF26215C),
    ),
  );

  Widget _ball({required Widget child, required List<Color> colors, required Color shadow}) =>
      Container(
        width: 52, height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
              center: const Alignment(-0.3, -0.4), radius: 0.9, colors: colors),
          boxShadow: [
            BoxShadow(color: shadow.withOpacity(0.38), blurRadius: 10, offset: const Offset(0, 5)),
            BoxShadow(color: shadow.withOpacity(0.18), blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: Stack(children: [
          Container(decoration: const BoxDecoration(shape: BoxShape.circle,
              gradient: RadialGradient(center: Alignment(-0.35, -0.45), radius: 0.55,
                  colors: [Color(0x6AFFFFFF), Colors.transparent]))),
          Center(child: child),
        ]),
      );
}
