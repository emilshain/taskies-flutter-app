import 'package:flutter/services.dart';

/// Calls the small native helpers we added in MainActivity.kt.
class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.emilshain.taskies/native');

  /// Set from `main()`; receives a character id ('josh' or 'hope') when the
  /// native activity asks the UI to open that chat.
  static void Function(String character)? onOpenChat;

  /// Registers the handler that receives calls from MainActivity.
  static void attach() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openChat') {
        final args = call.arguments;
        final raw = args is Map ? (args['character']?.toString() ?? 'josh') : 'josh';
        onOpenChat?.call(raw);
      }
      return null;
    });
  }

  /// Launches an installed app by package name. Returns false if it is not installed.
  static Future<bool> openApp(String package) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openApp', {'package': package});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Brings the main Taskies activity to the front (used when a floating
  /// character is tapped while another app is open).
  static Future<void> bringToFront({String? character}) async {
    try {
      await _channel.invokeMethod('openMain', {'character': character});
    } catch (_) {
      // Not on Android (tests) or channel missing: nothing to do.
    }
  }
}
