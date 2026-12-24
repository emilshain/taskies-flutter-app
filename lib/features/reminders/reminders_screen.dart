import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/ui.dart';
import '../../core/time_parse.dart';
import '../../services/app_services.dart';
import '../../state/app_controller.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  final TextEditingController _textCtrl = TextEditingController();
  final TextEditingController _whenCtrl = TextEditingController(text: '20m');
  DateTime? _picked;

  @override
  void dispose() {
    _textCtrl.dispose();
    _whenCtrl.dispose();
    super.dispose();
  }

  Future<void> _addReminder() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty) {
      showSnack(context, 'What should I remind you about?');
      return;
    }
    final when = _picked ?? parseWhen(_whenCtrl.text);
    if (when == null) {
      showSnack(context, 'Try 20m, 1h, 5pm or tomorrow 9am.');
      return;
    }
    if (!when.isAfter(DateTime.now())) {
      showSnack(context, 'Pick a time in the future.');
      return;
    }
    await ref.read(appControllerProvider.notifier).addReminder(when, text);
    if (!mounted) return;
    _textCtrl.clear();
    _whenCtrl.text = '20m';
    setState(() => _picked = null);
    showSnack(context, 'Reminder set for ${fmtDateTime(when)}');
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final initial = now.add(const Duration(minutes: 10));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    setState(() {
      _picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _addAlarm() async {
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null || !mounted) return;
    await _showAlarmDialog(time.hour, time.minute);
  }

  Future<void> _showAlarmDialog(int hour, int minute) async {
    final labelCtrl = TextEditingController();
    final selected = <int>{};
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Widget dayChip(int idx, String label) {
            return FilterChip(
              label: Text(label, style: const TextStyle(fontSize: 12)),
              selected: selected.contains(idx),
              onSelected: (v) => setLocal(() {
                if (v) {
                  selected.add(idx);
                } else {
                  selected.remove(idx);
                }
              }),
            );
          }

          return AlertDialog(
            title: Text('Alarm at $hh:$mm'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: labelCtrl,
                    decoration: const InputDecoration(labelText: 'Label (optional)', hintText: 'Wake up'),
                  ),
                  const SizedBox(height: 14),
                  const Text('Repeat', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < 7; i++)
                        dayChip(i, const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i]),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        label: const Text('Every day', style: TextStyle(fontSize: 12)),
                        onPressed: () => setLocal(() => selected
                          ..clear()
                          ..addAll([0, 1, 2, 3, 4, 5, 6])),
                      ),
                      ActionChip(
                        label: const Text('Weekdays', style: TextStyle(fontSize: 12)),
                        onPressed: () => setLocal(() => selected
                          ..clear()
                          ..addAll([0, 1, 2, 3, 4])),
                      ),
                      ActionChip(
                        label: const Text('Weekends', style: TextStyle(fontSize: 12)),
                        onPressed: () => setLocal(() => selected
                          ..clear()
                          ..addAll([5, 6])),
                      ),
                      ActionChip(
                        label: const Text('Once', style: TextStyle(fontSize: 12)),
                        onPressed: () => setLocal(() => selected.clear()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'No days selected = one-off alarm.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Set alarm')),
            ],
          );
        },
      ),
    );
    if (created != true) return;
    var mask = 0;
    for (final d in selected) {
      mask |= 1 << d;
    }
    await ref.read(appControllerProvider.notifier).addAlarm(
          hour: hour,
          minute: minute,
          daysMask: mask,
          label: labelCtrl.text.trim(),
        );
    if (mounted) showSnack(context, 'Alarm set');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final reminders = state.reminders;
    final alarms = state.alarms;

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders & alarms')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: TaskiesCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const InfoNote(
                    'Notifications alert you when a reminder or alarm is due. Allow exact alarms so they fire on time.',
                    icon: Icons.notifications_outlined,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await AppServices.instance.notifications.requestNotificationsPermission();
                          if (context.mounted) showSnack(context, 'Tap Allow if Android asks.');
                        },
                        icon: const Icon(Icons.notifications_none_rounded, size: 18),
                        label: const Text('Allow notifications'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await AppServices.instance.notifications.requestExactAlarmsPermission();
                        },
                        icon: const Icon(Icons.alarm_on_rounded, size: 18),
                        label: const Text('Allow exact alarms'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 28),
              children: [
                SectionTitle(
                  'Reminders',
                  subtitle: 'Natural times: 20m, 1h, 5pm, tomorrow 9am',
                  trailing: Text(
                    '${reminders.length}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                  ),
                ),
                TaskiesCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _textCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(hintText: 'Remind me to…'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _whenCtrl,
                              decoration: const InputDecoration(labelText: 'When'),
                              onChanged: (_) {
                                if (_picked != null) setState(() => _picked = null);
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Pick date & time',
                            onPressed: _pickDateTime,
                            icon: const Icon(Icons.event_rounded),
                          ),
                        ],
                      ),
                      if (_picked != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: InputChip(
                            label: Text(fmtDateTime(_picked!)),
                            onDeleted: () => setState(() => _picked = null),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final q in const ['20m', '1h', '2h', 'tonight', 'tomorrow 9am'])
                            ActionChip(
                              label: Text(q, style: const TextStyle(fontSize: 12)),
                              onPressed: () => setState(() {
                                _picked = null;
                                _whenCtrl.text = q;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _addReminder,
                          icon: const Icon(Icons.add_alert_rounded, size: 18),
                          label: const Text('Set reminder'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (reminders.isEmpty)
                  const TaskiesCard(
                    child: InfoNote('No reminders yet. Set one here, or ask Josh or Hope in chat.'),
                  )
                else
                  for (final r in reminders)
                    TaskiesCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          r.overdue ? Icons.notification_important_rounded : Icons.alarm_rounded,
                          color: r.overdue ? cs.error : cs.primary,
                        ),
                        title: Text(r.text),
                        subtitle: Text(
                          r.overdue ? '${fmtDateTime(r.dueAt)} · overdue' : fmtDateTime(r.dueAt),
                          style: TextStyle(
                            color: r.overdue ? cs.error : cs.onSurfaceVariant,
                            fontWeight: r.overdue ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete reminder',
                          onPressed: () => controller.deleteReminder(r.id),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                    ),
                SectionTitle(
                  'Alarms',
                  trailing: FilledButton.tonalIcon(
                    onPressed: _addAlarm,
                    icon: const Icon(Icons.add_alarm_rounded, size: 18),
                    label: const Text('Add alarm'),
                  ),
                ),
                if (alarms.isEmpty)
                  const TaskiesCard(
                    child: InfoNote('No alarms yet. Add one here, or type /alarm 7:30 weekdays wake up in chat.'),
                  )
                else
                  for (final a in alarms)
                    TaskiesCard(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.timeLabel,
                                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.1),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${a.daysLabel}${a.label.isEmpty ? '' : ' · ${a.label}'}',
                                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: a.enabled,
                            onChanged: (_) => controller.toggleAlarm(a),
                          ),
                          IconButton(
                            tooltip: 'Delete alarm',
                            onPressed: () => controller.deleteAlarm(a.id),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
