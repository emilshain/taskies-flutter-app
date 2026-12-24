import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../features/home/home_shell.dart';
import '../features/kitchen/kitchen_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/tierlist/tierlist_screen.dart';
import '../services/app_services.dart';
import '../state/app_controller.dart';

class TaskiesApp extends ConsumerStatefulWidget {
  const TaskiesApp({super.key});

  @override
  ConsumerState<TaskiesApp> createState() => _TaskiesAppState();
}

class _TaskiesAppState extends ConsumerState<TaskiesApp> {
  late final GoRouter _router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeShell()),
      GoRoute(path: '/reminders', builder: (context, state) => const RemindersScreen()),
      GoRoute(path: '/tierlist', builder: (context, state) => const TierListScreen()),
      GoRoute(
        path: '/tierlist/:id',
        builder: (context, state) =>
            TierListDetailScreen(listId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(path: '/kitchen', builder: (context, state) => const KitchenScreen()),
    ],
  );

  StreamSubscription<String>? _tapSub;
  bool _overlayChecked = false;

  @override
  void initState() {
    super.initState();
    _tapSub = AppServices.instance.notifications.taps.listen(_onNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoShowOverlay());
  }

  void _onNotificationTap(String payload) {
    if (!AppServices.instance.settings.onboardingDone) return;
    if (payload == 'reminders') {
      _router.push('/reminders');
    } else if (payload.startsWith('chat:')) {
      AppServices.instance.overlay.requestOpenChat(CharacterX.fromId(payload.substring(5)));
      _router.go('/');
    } else {
      _router.go('/');
    }
  }

  /// Restarts the floating overlay on launch if the user left it on and the
  /// permission is already granted (never prompts from here).
  Future<void> _autoShowOverlay() async {
    if (_overlayChecked) return;
    _overlayChecked = true;
    final s = AppServices.instance.settings;
    if (!s.onboardingDone) return;
    if (!s.showJosh && !s.showHope) return;
    final overlay = AppServices.instance.overlay;
    if (await overlay.isPermissionGranted()) {
      await overlay.show(s);
    }
  }

  @override
  void dispose() {
    _tapSub?.cancel();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onboardingDone = ref.watch(
      appControllerProvider.select((s) => s.settings.onboardingDone),
    );
    final themeId = ref.watch(
      appControllerProvider.select((s) => s.settings.theme),
    );
    final theme = themeById(themeId).data;

    if (!onboardingDone) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: const OnboardingScreen(),
      );
    }

    if (!_overlayChecked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoShowOverlay());
    }

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: theme,
      routerConfig: _router,
    );
  }
}
