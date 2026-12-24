import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../../core/models.dart';
import '../../core/theme.dart';

/// Root widget of the overlay engine (entry point `overlayMain`).
class OverlayApp extends StatefulWidget {
  const OverlayApp({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<OverlayApp> createState() => _OverlayAppState();
}

class _OverlayAppState extends State<OverlayApp> {
  late AppSettings _settings;
  StreamSubscription<dynamic>? _sub;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    try {
      _sub = FlutterOverlayWindow.overlayListener.listen((data) {
        if (!mounted) return;
        if (data is Map && data['type'] == 'state') {
          final raw = data['settings'];
          if (raw is Map) {
            setState(() {
              _settings = AppSettings.fromJson(Map<String, dynamic>.from(raw));
            });
          }
        }
      });
    } catch (_) {
      // Listener is optional; the overlay still shows with its initial state.
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = themeById(_settings.theme);
    final showJosh = _settings.showJosh;
    final showHope = _settings.showHope;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.data.copyWith(
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: Colors.transparent,
      ),
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: (showJosh || showHope)
            ? _FloatingCompanions(settings: _settings)
            : const SizedBox.shrink(),
      ),
    );
  }
}

class _FloatingCompanions extends StatelessWidget {
  const _FloatingCompanions({required this.settings});

  final AppSettings settings;

  double _widthFor(String size) {
    switch (size) {
      case 'small':
        return 62;
      case 'large':
        return 88;
      default:
        return 74;
    }
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (settings.showJosh) {
      children.add(_FloatingCharacter(
        character: CharacterId.josh,
        width: _widthFor(settings.joshSize),
      ));
    }
    if (settings.showHope) {
      children.add(_FloatingCharacter(
        character: CharacterId.hope,
        width: _widthFor(settings.hopeSize),
      ));
    }
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: children,
        ),
      ),
    );
  }
}

class _FloatingCharacter extends StatelessWidget {
  const _FloatingCharacter({required this.character, required this.width});

  final CharacterId character;
  final double width;

  @override
  Widget build(BuildContext context) {
    final color = character == CharacterId.josh ? kJoshColor : kHopeColor;
    final height = width * (480 / 270);
    return Semantics(
      button: true,
      label: 'Chat with ${character.displayName}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          try {
            await FlutterOverlayWindow.shareData({
              'type': 'open_chat',
              'character': character.id,
            });
          } catch (_) {
            // Main app is not running; nothing else we can do from here.
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withValues(alpha: 0.8), width: 1.2),
                ),
                child: Text(
                  character.displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Image.asset(
                character.animAsset,
                width: width,
                height: height,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => Image.asset(
                  character.spriteAsset,
                  width: width,
                  height: height,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
