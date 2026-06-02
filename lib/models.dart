import 'package:flutter/material.dart';

enum TokenType { number, operator, equals }

class GameToken {
  final TokenType type;
  final dynamic value;
  final bool isDouble;
  Offset position;
  bool used;

  GameToken({
    required this.type,
    required this.value,
    this.isDouble = false,
    required this.position,
    this.used = false,
  });

  String get displayText => value.toString();

  void reset() { used = false; }
}

class GameResult {
  final double result;
  final int target;
  final String expression;
  final bool isExact;
  final bool isClose;
  final double diff;
  final int basePts;
  final int bonusPts;
  int get totalPts => basePts + bonusPts;

  GameResult({
    required this.result,
    required this.target,
    required this.expression,
    required this.basePts,
    required this.bonusPts,
  })  : diff = (result - target).abs(),
        isExact = (result - target).abs() == 0,
        isClose = (result - target).abs() <= 10;
}
