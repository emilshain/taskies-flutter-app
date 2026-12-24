import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/ui.dart';
import '../../core/models.dart';
import '../../state/app_controller.dart';

/// Lists all tier lists and lets the user create a new one.
class TierListScreen extends ConsumerStatefulWidget {
  const TierListScreen({super.key});

  @override
  ConsumerState<TierListScreen> createState() => _TierListScreenState();
}

class _TierListScreenState extends ConsumerState<TierListScreen> {
  Future<void> _newList() async {
    final titleCtrl = TextEditingController();
    final itemsCtrl = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New tier list'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Title', hintText: 'Pizza toppings'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: itemsCtrl,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Items',
                  hintText: 'Pepperoni, Mushrooms, Onions',
                  helperText: 'Separate items with commas or new lines',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    if (created != true || !mounted) return;
    final items = itemsCtrl.text
        .split(RegExp(r'[,\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (items.isEmpty) {
      showSnack(context, 'Add at least one item.');
      return;
    }
    final list = await ref.read(appControllerProvider.notifier).createTierList(titleCtrl.text, items);
    if (!mounted) return;
    await context.push('/tierlist/${list.id}');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final lists = state.tierLists;

    return Scaffold(
      appBar: AppBar(title: const Text('Tier List')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newList,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New tier list'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
        children: [
          const InfoNote(
            'Rank anything from S to E. Drag items between tiers, or tap an item to move it. You can also ask Josh or Hope to make a tier list in chat.',
            icon: Icons.leaderboard_rounded,
          ),
          const SizedBox(height: 12),
          if (lists.isEmpty)
            const TaskiesCard(
              child: InfoNote(
                'No tier lists yet. Make one with the button below, or type /tierlist Pizza | Pepperoni, Mushrooms, Onions in chat.',
              ),
            )
          else
            for (final list in lists)
              TaskiesCard(
                margin: const EdgeInsets.only(bottom: 8),
                padding: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.leaderboard_rounded, size: 21, color: cs.primary),
                  ),
                  title: Text(list.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${list.items.length} item${list.items.length == 1 ? '' : 's'} · ${fmtDay(list.updatedAt)}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete tier list',
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete this tier list?'),
                          content: Text('"${list.title}" and its ${list.items.length} items will be removed from this phone.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                          ],
                        ),
                      );
                      if (ok == true) await controller.deleteTierList(list.id);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                  onTap: () => context.push('/tierlist/${list.id}'),
                ),
              ),
        ],
      ),
    );
  }
}

/// Drag-and-drop ranking screen for one tier list.
class TierListDetailScreen extends ConsumerStatefulWidget {
  const TierListDetailScreen({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<TierListDetailScreen> createState() => _TierListDetailScreenState();
}

class _TierListDetailScreenState extends ConsumerState<TierListDetailScreen> {
  static const List<String> _tiers = ['S', 'A', 'B', 'C', 'D', 'E'];
  static const Map<String, Color> _tierColors = {
    'S': Color(0xFFFF6B6B),
    'A': Color(0xFFFF9F43),
    'B': Color(0xFFFFD93D),
    'C': Color(0xFF6BCB77),
    'D': Color(0xFF4D96FF),
    'E': Color(0xFFB388FF),
    'unranked': Color(0xFF9CA3AF),
  };

  TierList? _find(AppState state) {
    for (final l in state.tierLists) {
      if (l.id == widget.listId) return l;
    }
    return null;
  }

  Future<void> _move(TierList list, String itemId, String tier) async {
    final updated = TierList(
      id: list.id,
      title: list.title,
      updatedAt: DateTime.now(),
      items: [
        for (final i in list.items)
          i.id == itemId ? TierItem(id: i.id, text: i.text, tier: tier) : i,
      ],
    );
    await ref.read(appControllerProvider.notifier).saveTierList(updated);
  }

  Future<void> _pickTier(TierList list, TierItem item) async {
    final options = [..._tiers, 'unranked'];
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Move "${item.text}" to',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
            for (final t in options)
              ListTile(
                leading: _badge(t),
                title: Text(t == 'unranked' ? 'Unranked' : '$t tier'),
                selected: item.tier == t,
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    if (picked != null) await _move(list, item.id, picked);
  }

  Widget _badge(String tier) {
    final color = _tierColors[tier]!;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
      child: Text(
        tier == 'unranked' ? '–' : tier,
        style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.black87, fontSize: 15),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _find(ref.watch(appControllerProvider));
    if (list == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This tier list no longer exists.')),
      );
    }
    final rows = [..._tiers, 'unranked'];
    return Scaffold(
      appBar: AppBar(title: Text(list.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 28),
        children: [
          const InfoNote('Drag an item into a tier, or tap an item to move it. Changes save automatically.'),
          const SizedBox(height: 10),
          for (final tier in rows) _tierRow(context, list, tier),
        ],
      ),
    );
  }

  Widget _tierRow(BuildContext context, TierList list, String tier) {
    final cs = Theme.of(context).colorScheme;
    final color = _tierColors[tier]!;
    final items = list.items.where((i) => i.tier == tier).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                tier == 'unranked' ? '–' : tier,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Colors.black87),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: DragTarget<String>(
                onWillAcceptWithDetails: (_) => true,
                onAcceptWithDetails: (d) => _move(list, d.data, tier),
                builder: (ctx, candidate, rejected) {
                  final hovering = candidate.isNotEmpty;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    constraints: const BoxConstraints(minHeight: 58),
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: hovering ? color.withValues(alpha: 0.22) : cs.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: hovering ? color : cs.outlineVariant.withValues(alpha: 0.4),
                        width: hovering ? 1.5 : 1,
                      ),
                    ),
                    child: items.isEmpty
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              tier == 'unranked' ? 'Unranked items appear here' : 'Drop items here',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant.withValues(alpha: 0.75),
                              ),
                            ),
                          )
                        : Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final item in items) _itemChip(context, list, item),
                            ],
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _itemChip(BuildContext context, TierList list, TierItem item) {
    final cs = Theme.of(context).colorScheme;
    Widget face({required bool dragging}) {
      return Material(
        color: cs.surfaceContainerHighest,
        elevation: dragging ? 6 : 0,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: dragging ? null : () => _pickTier(list, item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              item.text,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: cs.onSurface),
            ),
          ),
        ),
      );
    }

    return LongPressDraggable<String>(
      data: item.id,
      feedback: face(dragging: true),
      childWhenDragging: Opacity(opacity: 0.35, child: face(dragging: false)),
      child: face(dragging: false),
    );
  }
}
