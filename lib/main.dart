import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/db.dart';
import 'core/models.dart';
import 'features/overlay/overlay_app.dart';
import 'services/app_services.dart';
import 'services/native_bridge.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = AppServices.instance;
  await services.init();
  NativeBridge.attach();
  services.overlay.listenInMain();
  NativeBridge.onOpenChat =
      (raw) => services.overlay.requestOpenChat(CharacterX.fromId(raw));
  runApp(const ProviderScope(child: TaskiesApp()));
}

/// Entry point of the floating overlay engine (see flutter_overlay_window).
/// It runs in its own isolate, so it loads settings directly from the local DB.
@pragma('vm:entry-point')
void overlayMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  var settings = AppSettings();
  try {
    await db.open();
    settings = await db.loadSettings();
  } catch (_) {
    // Fall back to defaults if the DB cannot be opened.
  }
  runApp(OverlayApp(initialSettings: settings));
}
