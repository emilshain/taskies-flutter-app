import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models.dart';
import '../../services/app_services.dart';
import '../chat/chat_view.dart';
import '../memory/memory_tab.dart';
import '../settings/settings_tab.dart';
import 'home_tab.dart';

/// Root shell with the four bottom tabs: Home, Chat, Memory, Settings.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;
  CharacterId _chatCharacter = CharacterId.josh;
  StreamSubscription<CharacterId>? _chatSub;

  @override
  void initState() {
    super.initState();
    final overlay = AppServices.instance.overlay;
    final pending = overlay.takePendingChat();
    if (pending != null) {
      _chatCharacter = pending;
      _index = 1;
    }
    _chatSub = overlay.openChatRequests.listen((c) {
      if (!mounted) return;
      setState(() {
        _chatCharacter = c;
        _index = 1;
      });
    });
  }

  @override
  void dispose() {
    _chatSub?.cancel();
    super.dispose();
  }

  void _openChat(CharacterId c) {
    setState(() {
      _chatCharacter = c;
      _index = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeTab(
            onOpenChat: _openChat,
            onOpenTab: (i) => setState(() => _index = i),
          ),
          ChatTab(
            character: _chatCharacter,
            onCharacterChanged: (c) => setState(() => _chatCharacter = c),
            onOpenSettings: () => setState(() => _index = 3),
          ),
          MemoryTab(onOpenSettings: () => setState(() => _index = 3)),
          const SettingsTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_outlined),
            selectedIcon: Icon(Icons.psychology_rounded),
            label: 'Memory',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
