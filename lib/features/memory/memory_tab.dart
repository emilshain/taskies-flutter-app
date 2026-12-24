import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/ui.dart';
import '../../state/app_controller.dart';

/// "About You" profile summary and everything Josh & Hope remember.
class MemoryTab extends ConsumerStatefulWidget {
  const MemoryTab({super.key, this.onOpenSettings});

  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<MemoryTab> createState() => _MemoryTabState();
}

class _MemoryTabState extends ConsumerState<MemoryTab> {
  final TextEditingController _factCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _factCtrl.dispose();
    super.dispose();
  }

  Future<void> _addFact() async {
    final text = _factCtrl.text.trim();
    if (text.isEmpty || _saving) return;
    setState(() => _saving = true);
    final added = await ref.read(appControllerProvider.notifier).addFact(text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (added) {
      _factCtrl.clear();
      showSnack(context, 'Saved to memory');
    } else {
      showSnack(context, 'Already remembered');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final s = state.settings;
    final facts = state.facts;
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Memory', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              ),
              IconButton(
                tooltip: 'Edit profile',
                onPressed: widget.onOpenSettings,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          Text(
            'What Josh and Hope know about you. Everything stays on this phone.',
            style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
          ),
          const SectionTitle('About you'),
          TaskiesCard(
            child: Column(
              children: [
                _row('Name', s.name.trim().isEmpty ? 'Not set yet' : s.name.trim()),
                _divider(cs),
                _row('City', s.city.trim().isEmpty ? 'Not set yet' : s.city.trim()),
                _divider(cs),
                _row('Language', s.language),
                _divider(cs),
                _row('Gender', s.gender),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: widget.onOpenSettings,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Edit in Settings'),
                  ),
                ),
              ],
            ),
          ),
          SectionTitle(
            'Remembered facts',
            subtitle: 'Shared by both Josh and Hope',
            trailing: Text(
              '${facts.length}',
              style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _factCtrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addFact(),
                  decoration: const InputDecoration(
                    hintText: 'e.g. I love filter coffee',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _addFact,
                child: const Text('Save'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (facts.isEmpty)
            const TaskiesCard(
              child: InfoNote(
                'No facts yet. Ask Josh or Hope to remember something, or type /remember <fact> in chat.',
                icon: Icons.psychology_outlined,
              ),
            )
          else
            for (final f in facts)
              TaskiesCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                child: Row(
                  children: [
                    Icon(Icons.push_pin_outlined, size: 18, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(f.text, style: const TextStyle(fontSize: 14, height: 1.3)),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Forget this',
                      onPressed: f.id == null
                          ? null
                          : () => ref.read(appControllerProvider.notifier).deleteFact(f.id!),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
          const SectionTitle('Chat history'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InfoNote(
                  'Each character keeps its own chat and saves the last 60 messages on this phone. Clearing a chat is done from the chat screen (trash icon).',
                  icon: Icons.forum_outlined,
                ),
                const SizedBox(height: 10),
                Text(
                  s.conversationMemoryEnabled
                      ? 'Conversation memory is on.'
                      : 'Conversation memory is off — new chats start fresh each time.',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
        ],
      ),
    );
  }

  Widget _divider(ColorScheme cs) => Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.35));
}
