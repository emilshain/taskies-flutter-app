import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/ui.dart';
import '../../state/app_controller.dart';

/// Rough kitchen inventory: what is in stock and what is running low.
class KitchenScreen extends ConsumerStatefulWidget {
  const KitchenScreen({super.key});

  @override
  ConsumerState<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends ConsumerState<KitchenScreen> {
  final TextEditingController _itemCtrl = TextEditingController();

  static const List<String> _quick = [
    'Milk', 'Eggs', 'Bread', 'Rice', 'Coffee', 'Tea', 'Onions', 'Tomatoes',
  ];

  @override
  void dispose() {
    _itemCtrl.dispose();
    super.dispose();
  }

  Future<void> _add(String raw) async {
    final name = raw.trim();
    if (name.isEmpty) return;
    final added = await ref.read(appControllerProvider.notifier).addKitchenItem(name);
    if (!mounted) return;
    if (added) {
      _itemCtrl.clear();
      showSnack(context, 'Added $name');
    } else {
      showSnack(context, '$name is already on the list');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final items = state.kitchenItems;
    final low = items.where((i) => i.low).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Kitchen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
        children: [
          const InfoNote(
            'Keep a rough list of what is at home. Mark items as running low, or ask Josh or Hope what is running low or what to cook.',
            icon: Icons.kitchen_rounded,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _itemCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _add,
                  decoration: const InputDecoration(hintText: 'Add an item, e.g. Milk', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _add(_itemCtrl.text), child: const Text('Add')),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final q in _quick)
                ActionChip(
                  label: Text(q, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _add(q),
                ),
            ],
          ),
          if (low.isNotEmpty) ...[
            const SectionTitle('Running low'),
            TaskiesCard(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in low)
                    Chip(
                      avatar: Icon(Icons.warning_amber_rounded, size: 18, color: cs.error),
                      label: Text(item.name),
                    ),
                ],
              ),
            ),
          ],
          SectionTitle(
            'In the kitchen',
            trailing: Text(
              '${items.length}',
              style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
            ),
          ),
          if (items.isEmpty)
            const TaskiesCard(
              child: InfoNote('The kitchen list is empty. Add what you bought, or tell Josh or Hope in chat.'),
            )
          else
            for (final item in items)
              TaskiesCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(6, 2, 4, 2),
                child: ListTile(
                  contentPadding: const EdgeInsets.only(left: 4),
                  leading: IconButton(
                    tooltip: item.low ? 'Mark as in stock' : 'Mark as running low',
                    onPressed: () => controller.toggleKitchenLow(item),
                    icon: Icon(
                      item.low ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                      color: item.low ? cs.error : cs.primary,
                    ),
                  ),
                  title: Text(item.name),
                  subtitle: Text(item.low ? 'Running low' : 'In stock'),
                  trailing: IconButton(
                    tooltip: 'Remove from kitchen',
                    onPressed: () => controller.deleteKitchenItem(item.id),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
