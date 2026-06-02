import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ses servisi — dış kütüphane yok.
/// Flutter AssetBundle ile WAV yükler, Android SoundPool MethodChannel ile çalar.
/// iOS / diğer platformlarda sadece haptic çalışır (ses sessiz geçer).
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  static const _ch = MethodChannel('com.sayioyunu/audio');

  bool _muted = false;
  bool _initialized = false;
  bool get muted => _muted;
  void toggleMute() => _muted = !_muted;

  /// Uygulama başlangıcında çağır
  Future<void> init() async {
    try {
      await _ch.invokeMethod('init');
      _initialized = true;
    } catch (_) {
      _initialized = false; // platformu desteklemiyorsa sessiz çalışır
    }
  }

  Future<void> _play(String name) async {
    if (_muted || !_initialized) return;
    try {
      final data = await rootBundle.load('assets/sounds/$name.wav');
      final bytes = data.buffer.asUint8List();
      await _ch.invokeMethod('play', {'bytes': bytes});
    } catch (_) {}
  }

  Future<void> _haptic(HapticType type) async {
    switch (type) {
      case HapticType.light:     await HapticFeedback.lightImpact(); break;
      case HapticType.medium:    await HapticFeedback.mediumImpact(); break;
      case HapticType.heavy:     await HapticFeedback.heavyImpact(); break;
      case HapticType.selection: await HapticFeedback.selectionClick(); break;
      case HapticType.error:
        await HapticFeedback.lightImpact();
        await Future.delayed(const Duration(milliseconds: 80));
        await HapticFeedback.lightImpact();
        break;
    }
  }

  Future<void> tapNum()   async => Future.wait([_play('tap_num'),  _haptic(HapticType.selection)]);
  Future<void> tapOp()    async => Future.wait([_play('tap_op'),   _haptic(HapticType.light)]);
  Future<void> delete_()  async => Future.wait([_play('delete'),   _haptic(HapticType.light)]);
  Future<void> equals_()  async => Future.wait([_play('equals'),   _haptic(HapticType.medium)]);
  Future<void> exact()    async => Future.wait([_play('exact'),    _haptic(HapticType.heavy)]);
  Future<void> close_()   async => Future.wait([_play('close'),    _haptic(HapticType.medium)]);
  Future<void> newRound() async => Future.wait([_play('new_round'),_haptic(HapticType.selection)]);
  Future<void> hint()     async => Future.wait([_play('hint'),     _haptic(HapticType.light)]);

  Future<void> streak() async {
    await _haptic(HapticType.heavy);
    await Future.delayed(const Duration(milliseconds: 100));
    await Future.wait([_play('streak'), _haptic(HapticType.heavy)]);
  }

  Future<void> hintFinal() async =>
      Future.wait([_play('delete'), _haptic(HapticType.error)]);
}

enum HapticType { light, medium, heavy, selection, error }
