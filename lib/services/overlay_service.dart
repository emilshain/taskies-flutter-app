import 'dart:async';

import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../core/models.dart';
import 'native_bridge.dart';

/// Controls the floating companion overlay (the small always-on-top window
/// with Josh & Hope). The overlay itself runs in a second Flutter engine; see
/// `overlayMain()` in `lib/main.dart`.
class OverlayService {
  final StreamController<CharacterId> _openChatRequests = StreamController.broadcast();

  /// Taps on a floating character, delivered to the UI running in the main app.
  Stream<CharacterId> get openChatRequests => _openChatRequests.stream;

  /// Character requested before the UI was ready (cold start); read once by the shell.
  CharacterId? pendingChat;

  bool _listeningInMain = false;

  void requestOpenChat(CharacterId character) {
    pendingChat = character;
    if (!_openChatRequests.isClosed) _openChatRequests.add(character);
  }

  CharacterId? takePendingChat() {
    final c = pendingChat;
    pendingChat = null;
    return c;
  }

  Future<bool> isPermissionGranted() async {
    try {
      return await FlutterOverlayWindow.isPermissionGranted();
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      return await FlutterOverlayWindow.requestPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isActive() async {
    try {
      return await FlutterOverlayWindow.isActive();
    } catch (_) {
      return false;
    }
  }

  /// Starts (or reveals) the floating window if at least one character is on
  /// and the "display over other apps" permission is granted.
  Future<bool> show(AppSettings settings) async {
    if (!settings.showJosh && !settings.showHope) return false;
    if (!await isPermissionGranted()) return false;
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.setOverlayVisible(visible: true);
        await pushState(settings);
        return true;
      }
      await FlutterOverlayWindow.showOverlay(
        width: 230,
        height: 280,
        alignment: OverlayAlignment.bottomRight,
        flag: OverlayFlag.defaultFlag,
        enableDrag: true,
        positionGravity: PositionGravity.auto,
        overlayTitle: 'Taskies',
        overlayContent: 'Josh & Hope are floating. Tap one to chat, or hide them in the app.',
        visibility: NotificationVisibility.visibilitySecret,
      );
      await pushState(settings);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Stops the overlay service completely.
  Future<void> hide() async {
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.closeOverlay();
      }
    } catch (_) {
      // Overlay not running / not on Android.
    }
  }

  /// Sends the current visibility, sizes and theme to the overlay engine.
  Future<void> pushState(AppSettings settings) async {
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.shareData({
          'type': 'state',
          'settings': settings.toJson(),
        });
      }
    } catch (_) {
      // Overlay not running.
    }
  }

  /// Called once from `main()`: listens for taps on floating characters while
  /// the main engine is alive, then brings Taskies back to the front.
  void listenInMain() {
    if (_listeningInMain) return;
    _listeningInMain = true;
    try {
      FlutterOverlayWindow.overlayListener.listen((data) async {
        if (data is Map && data['type'] == 'open_chat') {
          final character = CharacterX.fromId(data['character']?.toString() ?? 'josh');
          requestOpenChat(character);
          await NativeBridge.bringToFront(character: character.id);
        }
      });
    } catch (_) {
      // Not available (e.g. tests).
    }
  }
}
