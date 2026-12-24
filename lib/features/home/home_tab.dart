import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/ui.dart';
import '../../core/models.dart';
import '../../data/tips.dart';
import '../../state/app_controller.dart';

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key, required this.onOpenChat, required this.onOpenTab});

  final ValueChanged<CharacterId> onOpenChat;
  final ValueChanged<int> onOpenTab;

  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab> {
  String? _greeting;
  String? _joke;
  List<Reminder> _missed = [];

  static const _weekdays = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final g = ref.read(appControllerProvider.notifier).takeDailyGreeting();
      if (!mounted) return;
      final missed = ref.read(appControllerProvider).reminders.where((r) => r.overdue).toList();
      setState(() {
        if (g != null) _greeting = g;
        _missed = missed;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final s = state.settings;
    final cs = Theme.of(context).colorScheme;
    final controller = ref.read(appControllerProvider.notifier);

    final now = DateTime.now();
    final name = s.name.trim();
    final dayOfYear = DateTime(now.year, now.month, now.day).difference(DateTime(now.year)).inDays;
    final tip = kTips.isEmpty ? '' : kTips[dayOfYear % kTips.length];
    final pendingReminders = state.reminders.where((r) => !r.done).length;
    final lowKitchen = state.kitchenItems.where((k) => k.low).length;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Hello there' : 'Hi, $name',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_weekdays[now.weekday - 1]}, ${fmtDay(now)}',
                      style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Settings',
                onPressed: () => widget.onOpenTab(3),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          if (_greeting != null) ...[
            const SizedBox(height: 12),
            TaskiesCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CharacterImage(
                    character: s.showHope ? CharacterId.hope : CharacterId.josh,
                    width: 44,
                    animated: false,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_greeting!, style: const TextStyle(fontSize: 14, height: 1.35)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_missed.isNotEmpty) ...[
            const SizedBox(height: 12),
            TaskiesCard(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notification_important_outlined, size: 20, color: cs.error),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('You missed', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        const SizedBox(height: 4),
                        for (final r in _missed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              '• ${r.text} — ${fmtDateTime(r.dueAt)}',
                              style: const TextStyle(fontSize: 13, height: 1.35),
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => context.push('/reminders'),
                            child: const Text('Open reminders'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SectionTitle('Companions'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CompanionCard(
                  character: CharacterId.josh,
                  visible: s.showJosh,
                  onChat: () => widget.onOpenChat(CharacterId.josh),
                  onToggle: (v) => controller.updateSettings((st) => st.showJosh = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CompanionCard(
                  character: CharacterId.hope,
                  visible: s.showHope,
                  onChat: () => widget.onOpenChat(CharacterId.hope),
                  onToggle: (v) => controller.updateSettings((st) => st.showHope = v),
                ),
              ),
            ],
          ),
          const SectionTitle('Floating companions'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InfoNote(
                  'Keep Josh and Hope floating on top of other apps. Tap one to chat; drag to move them to a corner.',
                  icon: Icons.picture_in_picture_alt_rounded,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => startFloating(context, ref),
                        icon: const Icon(Icons.layers_rounded, size: 18),
                        label: const Text('Float on screen'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => stopFloating(context),
                      icon: const Icon(Icons.visibility_off_outlined, size: 18),
                      label: const Text('Hide'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    FilterChip(
                      avatar: Icon(
                        s.dnd ? Icons.do_not_disturb_on_outlined : Icons.notifications_active_outlined,
                        size: 18,
                      ),
                      label: const Text('Do Not Disturb'),
                      selected: s.dnd,
                      onSelected: (v) => controller.updateSettings((st) => st.dnd = v),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.dnd
                            ? 'Greetings, hydration and eye-rest nudges are paused.'
                            : 'Reminders and alarms always ring.',
                        style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SectionTitle('Your tools'),
          Row(
            children: [
              Expanded(
                child: _ToolTile(
                  icon: Icons.alarm_rounded,
                  title: 'Reminders & alarms',
                  subtitle: pendingReminders == 0
                      ? 'Nothing pending'
                      : '$pendingReminders reminder${pendingReminders == 1 ? '' : 's'}',
                  onTap: () => context.push('/reminders'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ToolTile(
                  icon: Icons.leaderboard_rounded,
                  title: 'Tier List',
                  subtitle: state.tierLists.isEmpty
                      ? 'Rank anything'
                      : '${state.tierLists.length} tier list${state.tierLists.length == 1 ? '' : 's'}',
                  onTap: () => context.push('/tierlist'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ToolTile(
                  icon: Icons.kitchen_rounded,
                  title: 'Kitchen',
                  subtitle: lowKitchen > 0
                      ? '$lowKitchen running low'
                      : '${state.kitchenItems.length} item${state.kitchenItems.length == 1 ? '' : 's'} in stock',
                  onTap: () => context.push('/kitchen'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ToolTile(
                  icon: Icons.psychology_rounded,
                  title: 'Memory',
                  subtitle: 'About you & ${state.facts.length} fact${state.facts.length == 1 ? '' : 's'}',
                  onTap: () => widget.onOpenTab(2),
                ),
              ),
            ],
          ),
          const SectionTitle('A little fun'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.emoji_emotions_outlined, size: 20),
                    SizedBox(width: 8),
                    Text('Need a smile?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ],
                ),
                if (_joke != null) ...[
                  const SizedBox(height: 10),
                  Text(_joke!, style: const TextStyle(fontSize: 14, height: 1.4)),
                ],
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () {
                    final j = ref.read(appControllerProvider.notifier).nextJoke();
                    setState(() => _joke = j);
                  },
                  icon: const Icon(Icons.casino_outlined, size: 18),
                  label: Text(_joke == null ? 'Tell me a joke' : 'Another one'),
                ),
              ],
            ),
          ),
          if (tip.isNotEmpty) ...[
            const SizedBox(height: 10),
            TaskiesCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline_rounded, size: 20, color: cs.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tip of the day', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(tip, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompanionCard extends StatelessWidget {
  const _CompanionCard({
    required this.character,
    required this.visible,
    required this.onChat,
    required this.onToggle,
  });

  final CharacterId character;
  final bool visible;
  final VoidCallback onChat;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = characterColor(character);
    return TaskiesCard(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      child: Column(
        children: [
          Opacity(
            opacity: visible ? 1 : 0.35,
            child: CharacterImage(character: character, width: 76),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(character.displayName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            visible ? character.tagline : 'Hidden from screen',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, height: 1.3),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: onChat,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    minimumSize: const Size(0, 38),
                  ),
                  child: const Text('Chat'),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: visible ? 'Hide ${character.displayName} on screen' : 'Show ${character.displayName} on screen',
                visualDensity: VisualDensity.compact,
                onPressed: () => onToggle(!visible),
                icon: Icon(
                  visible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                  size: 20,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TaskiesCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: cs.primary),
              ),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
