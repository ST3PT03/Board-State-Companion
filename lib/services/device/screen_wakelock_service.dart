import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final screenWakelockServiceProvider = Provider<ScreenWakelockService>((ref) {
  return const ScreenWakelockService();
});

/// Lightweight native MethodChannel wrapper to keep the mobile screen awake
/// during tabletop games without requiring external plugin symlinks.
class ScreenWakelockService {
  const ScreenWakelockService();

  static const MethodChannel _channel = MethodChannel(
    'com.jsboardstatebuilders.board_state_companion/device',
  );

  Future<void> setKeepScreenOn(bool enabled) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {
        'enabled': enabled,
      });
    } catch (_) {
      // Gracefully ignore in unit/widget tests or unsupported desktop targets.
    }
  }
}
