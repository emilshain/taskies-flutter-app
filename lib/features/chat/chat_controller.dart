import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/models.dart';
import '../../core/prompts.dart';
import '../../core/time_parse.dart';
import '../../core/tools.dart';
import '../../data/jokes.dart';
import '../../services/app_services.dart';
import '../../state/app_controller.dart';

/// One chat session per character. Owns streaming state and local slash commands.
class ChatSession extends ChangeNotifier {
  ChatSession({required this.character, required this.controller});

  final CharacterId character;
  final AppController controller;

  final List<ChatMessage> messages = [];
  bool loading = false;
  bool initialized = false;
  String? streamingText;
  String? errorText;

  AppServices get _s => AppServices.instance;

  bool get canRetry =>
      !loading && errorText != null && messages.isNotEmpty && messages.last.role == 'user';

  Future<void> init() async {
    if (initialized) return;
    initialized = true;
    final settings = controller.settings;
    if (settings.conversationMemoryEnabled) {
      final saved = await _s.db.loadMessages(character.id);
      messages.addAll(saved.where((m) => m.role == 'user' || m.role == 'model'));
    }
    if (!controller.settings.firstMeetingDone) {
      final intro = ChatMessage(
        role: 'model',
        text: firstMeetingIntro(character, knownName: settings.name),
      );
      messages.add(intro);
      await _s.db.addMessage(character.id, intro);
      await controller.markFirstMeetingDone();
    }
    notifyListeners();
  }

  /// First meeting reads up to 3 short replies to learn what to call the user.
  Future<void> _maybeCaptureName(String rawText) async {
    final settings = controller.settings;
    if (settings.name.trim().isNotEmpty) return;
    if (rawText.startsWith('/')) return;
    final userCount = messages.where((m) => m.role == 'user').length;
    if (userCount > 3) return;
    var raw = rawText.trim();
    if (raw.isEmpty || raw.length > 40 || raw.contains('?') || raw.contains('\n')) return;
    raw = raw.replaceFirst(
      RegExp(r'^(?:hi|hello|hey)[,!\s]+', caseSensitive: false),
      '',
    );
    raw = raw.replaceFirst(
      RegExp(
        r"^(?:my name is|you can call me|call me|i am|i'm|im|it's|its|name's)\s+",
        caseSensitive: false,
      ),
      '',
    );
    raw = raw.replaceAll(RegExp(r"[^A-Za-z\u00C0-\u024F .\-]"), '').trim();
    if (raw.isEmpty) return;
    final words = raw.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty || words.length > 3) return;
    final lower = raw.toLowerCase();
    const notNames = {
      'hi', 'hello', 'hey', 'ok', 'okay', 'yes', 'no', 'thanks', 'thank you',
      'josh', 'hope', 'taskies',
    };
    if (notNames.contains(lower)) return;
    final name = words.map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
    await controller.updateSettings((s) => s.name = name);
  }

  void _addNote(String text) {
    messages.add(ChatMessage(role: 'note', text: text));
    notifyListeners();
  }

  Future<void> clear() async {
    messages.clear();
    errorText = null;
    streamingText = null;
    await _s.db.clearMessages(character.id);
    notifyListeners();
  }

  Future<void> send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || loading) return;
    errorText = null;
    final userMsg = ChatMessage(role: 'user', text: text);
    messages.add(userMsg);
    notifyListeners();
    await _s.db.addMessage(character.id, userMsg);

    await _maybeCaptureName(text);

    if (text.startsWith('/')) {
      await _handleSlash(text);
      return;
    }
    await _askAi();
  }

  Future<void> retry() async {
    if (loading) return;
    if (messages.isEmpty || messages.last.role != 'user') return;
    errorText = null;
    await _askAi();
  }

  Future<void> _askAi() async {
    final settings = controller.settings;
    final apiKey = await controller.apiKey();
    if (apiKey.isEmpty) {
      errorText = 'No Gemini API key yet. Add one in Settings → AI provider, then tap Retry.';
      notifyListeners();
      return;
    }

    loading = true;
    streamingText = '';
    errorText = null;
    notifyListeners();

    final history = [
      for (final m in messages)
        if (m.role == 'user' || m.role == 'model') m
    ];
    final logs = <String>[];
    final tools = ToolExecutor(controller);
    try {
      final result = await _s.gemini.chat(
        apiKey: apiKey,
        model: settings.geminiModel,
        systemPrompt: buildSystemPrompt(
          character: character,
          settings: settings,
          facts: controller.facts,
        ),
        history: history,
        tools: buildToolDeclarations(),
        onTool: tools.run,
        toolLog: logs,
        onText: (t) {
          streamingText = t;
          notifyListeners();
        },
      );

      var finalText = result.trim();
      final cmdMatches =
          RegExp(r'\[CMD:\s*/([a-zA-Z]+)([^\]]*)\]').allMatches(finalText).toList();
      if (cmdMatches.isNotEmpty) {
        finalText = finalText.replaceAll(RegExp(r'\s*\[CMD:[^\]]*\]'), '').trim();
        if (cmdMatches.length == 1) {
          final note = await _runLegacyCmd(
            cmdMatches.first.group(1)!.toLowerCase(),
            cmdMatches.first.group(2)!.trim(),
          );
          if (note != null) _addNote(note);
        } else {
          _addNote('I asked for ${cmdMatches.length} actions in one reply, so I skipped them all.');
        }
      }
      if (finalText.isEmpty) finalText = 'Done.';

      final assistant = ChatMessage(role: 'model', text: finalText);
      messages.add(assistant);
      await _s.db.addMessage(character.id, assistant);
    } catch (e) {
      errorText = e.toString().replaceFirst('AiException: ', '');
    } finally {
      loading = false;
      streamingText = null;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Slash commands (answered locally, no AI call)
  // ---------------------------------------------------------------------------
  Future<void> _handleSlash(String input) async {
    final space = input.indexOf(' ');
    final cmd = (space == -1 ? input : input.substring(0, space)).toLowerCase();
    final rest = space == -1 ? '' : input.substring(space + 1).trim();
    final tools = ToolExecutor(controller);

    switch (cmd) {
      case '/help':
        _addNote('''
**Commands**
`/help` — this list
`/clear` — clear this chat
`/remember <fact>` — save a fact
`/forget <text>` — remove matching facts
`/facts` — list remembered facts
`/remind <when> <message>` — e.g. `/remind 20m stretch`
`/reminders` — list reminders
`/cancelreminder <id or text>` — cancel a reminder
`/alarm <HH:MM> [days] [label]` — e.g. `/alarm 07:30 weekdays wake up`
`/alarms` — list alarms
`/cancelalarm <id>` — cancel an alarm
`/open <app>` — open an installed app
`/tierlist <title> | item1, item2` — create a tier list
`/kitchen <item1, item2>` — add items to the kitchen list
`/call <number>` — open the dialer
`/joke` — hear a joke
`/theme <ember|coal|midnight|cloud|moss>` — change theme
`/dnd <on|off>` — silence proactive messages''');
        return;
      case '/clear':
        await clear();
        return;
      case '/copy':
        final last = messages.lastWhere(
          (m) => m.role == 'model',
          orElse: () => ChatMessage(role: 'model', text: ''),
        );
        if (last.text.isEmpty) {
          _addNote('Nothing to copy yet.');
        } else {
          await Clipboard.setData(ClipboardData(text: last.text));
          _addNote('Copied the last reply.');
        }
        return;
      case '/joke':
        _addNote('😄 ${kJokes[Random().nextInt(kJokes.length)].text}');
        return;
      case '/remember':
        if (rest.isEmpty) return _addNote('Usage: /remember <fact>');
        final added = await controller.addFact(rest);
        _addNote(added ? '✅ Remembered: $rest' : 'Already remembered.');
        return;
      case '/forget':
        if (rest.isEmpty) return _addNote('Usage: /forget <text>');
        final n = await controller.forgetFacts(rest);
        _addNote(n > 0 ? '🗑️ Forgot $n fact(s) matching "$rest".' : 'No remembered fact matches "$rest".');
        return;
      case '/facts':
        final facts = controller.facts;
        _addNote(facts.isEmpty
            ? 'No facts remembered yet. Use /remember <fact>.'
            : '**What I remember**\n${facts.map((f) => '• ${f.text}').join('\n')}');
        return;
      case '/remind':
        final parsed = _parseRemind(rest);
        if (parsed == null) {
          return _addNote('Usage: /remind <when> <message>, e.g. /remind 20m submit form');
        }
        final r = await controller.addReminder(parsed.$1, parsed.$2);
        _addNote('⏰ Reminder set: **${r.text}** at ${_fmtDateTime(r.dueAt)}.');
        return;
      case '/reminders':
        final list = controller.reminders;
        _addNote(list.isEmpty
            ? 'No reminders scheduled.'
            : '**Reminders**\n${list.map((r) => '• ${_fmtDateTime(r.dueAt)} — ${r.text}').join('\n')}');
        return;
      case '/cancelreminder':
        if (rest.isEmpty) return _addNote('Usage: /cancelreminder <id or words from the reminder>');
        final r = await tools.run('cancel_reminder', {'id_or_text': rest});
        _addNote(r['ok'] == true ? '🗑️ Cancelled reminder: ${r['cancelled']}' : '⚠️ ${r['error']}');
        return;
      case '/cancelalarm':
        if (rest.isEmpty) return _addNote('Usage: /cancelalarm <alarm id> (use /alarms to see ids)');
        final r = await tools.run('cancel_alarm', {'id': rest});
        _addNote(r['ok'] == true ? '🗑️ Cancelled alarm: ${r['cancelled']}' : '⚠️ ${r['error']}');
        return;
      case '/open':
        if (rest.isEmpty) return _addNote('Usage: /open <app name>, e.g. /open Spotify');
        final r = await tools.run('open_app', {'name': rest});
        _addNote(r['ok'] == true ? '📱 Opening $rest…' : '⚠️ ${r['error']}');
        return;
      case '/alarm':
        final parsed = _parseAlarm(rest);
        if (parsed == null) {
          return _addNote('Usage: /alarm <HH:MM> [days] [label], e.g. /alarm 7:30 weekdays wake up');
        }
        final a = await controller.addAlarm(
          hour: parsed.$1,
          minute: parsed.$2,
          daysMask: parsed.$3,
          label: parsed.$4,
        );
        _addNote('⏰ Alarm set: **${a.timeLabel}** (${a.daysLabel})${a.label.isEmpty ? '' : ' — ${a.label}'}.');
        return;
      case '/alarms':
        final list = controller.alarms;
        _addNote(list.isEmpty
            ? 'No alarms set. Use /alarm 7:30 weekdays wake up.'
            : '**Alarms**\n${list.map((a) => '• ${a.timeLabel} (${a.daysLabel})${a.label.isEmpty ? '' : ' — ${a.label}'}').join('\n')}');
        return;
      case '/tierlist':
        if (!rest.contains('|')) {
          return _addNote('Usage: /tierlist <title> | item1, item2, item3');
        }
        final parts = rest.split('|');
        final title = parts.first.trim();
        final items = parts.sublist(1).join('|').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        if (items.isEmpty) return _addNote('Add at least one item after |.');
        final list = await controller.createTierList(title, items);
        _addNote('📊 Tier list **${list.title}** created with ${list.items.length} items. Open Tier List to rank them.');
        return;
      case '/kitchen':
        if (rest.isEmpty) return _addNote('Usage: /kitchen <item1, item2>');
        final items = rest.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        final names = <String>[];
        for (final item in items) {
          if (await controller.addKitchenItem(item)) names.add(item);
        }
        _addNote(names.isEmpty ? 'Those items are already on the kitchen list.' : '🧺 Added to kitchen: ${names.join(', ')}.');
        return;
      case '/call':
        if (rest.isEmpty) return _addNote('Usage: /call <phone number>');
        final r = await tools.run('call_number', {'target': rest});
        _addNote(r['ok'] == true ? '📞 Opening the dialer for $rest…' : '⚠️ ${r['error']}');
        return;
      case '/theme':
        final id = rest.toLowerCase();
        if (!kThemes.contains(id)) return _addNote('Themes: ${kThemes.join(', ')}');
        await controller.updateSettings((s) => s.theme = id);
        _addNote('🎨 Theme set to $id.');
        return;
      case '/dnd':
        final v = rest.toLowerCase();
        if (v != 'on' && v != 'off') return _addNote('Usage: /dnd on|off');
        await controller.updateSettings((s) => s.dnd = v == 'on');
        _addNote(v == 'on' ? '🔕 Do Not Disturb is on.' : '🔔 Do Not Disturb is off.');
        return;
      default:
        _addNote('Unknown command `$cmd`. Type /help for the list.');
    }
  }

  // ---------------------------------------------------------------------------
  // Legacy [CMD: /x] support (fallback for models that ignore tools)
  // ---------------------------------------------------------------------------
  Future<String?> _runLegacyCmd(String name, String rest) async {
    final tools = ToolExecutor(controller);
    switch (name) {
      case 'remember':
        final added = await controller.addFact(rest);
        return added ? '✅ Remembered: $rest' : 'Already remembered: $rest';
      case 'forget':
        final n = await controller.forgetFacts(rest);
        return 'Forgot $n fact(s).';
      case 'remind':
        final parsed = _parseRemind(rest);
        if (parsed == null) return null;
        final r = await controller.addReminder(parsed.$1, parsed.$2);
        return '⏰ Reminder set: ${r.text}';
      case 'alarm':
        final parsed = _parseAlarm(rest);
        if (parsed == null) return null;
        final a = await controller.addAlarm(hour: parsed.$1, minute: parsed.$2, daysMask: parsed.$3, label: parsed.$4);
        return '⏰ Alarm set: ${a.timeLabel}';
      case 'openurl':
        final r = await tools.run('open_url', {'url': rest});
        return r['ok'] == true ? '🌐 Opened $rest' : null;
      case 'search':
        final r = await tools.run('web_search', {'query': rest});
        return r['ok'] == true ? '🔎 Searching for $rest' : null;
      case 'call':
        final r = await tools.run('call_number', {'target': rest});
        return r['ok'] == true ? '📞 Opening the dialer…' : '⚠️ ${r['error']}';
      case 'tierlist':
        final parts = rest.split('|');
        if (parts.length < 2) return null;
        final title = parts.first.trim();
        final items = parts.sublist(1).join('|').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        if (items.isEmpty) return null;
        final list = await controller.createTierList(title, items);
        return '📊 Tier list **${list.title}** created.';
      default:
        return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Parsing helpers shared by slash commands and legacy tokens
  // ---------------------------------------------------------------------------
  (DateTime, String)? _parseRemind(String rest) {
    final words = rest.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length < 2) return null;
    for (var take = 1; take <= min(3, words.length - 1); take++) {
      final when = parseWhen(words.sublist(0, take).join(' '));
      if (when != null) {
        final message = words.sublist(take).join(' ').trim();
        if (message.isEmpty) return null;
        return (when, message);
      }
    }
    return null;
  }

  (int, int, int, String)? _parseAlarm(String rest) {
    final words = rest.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return null;
    final m = RegExp(r'^(\d{1,2})(?::(\d{2}))?(am|pm)?$').firstMatch(words.first.toLowerCase());
    if (m == null) return null;
    var hour = int.parse(m.group(1)!);
    final minute = int.parse(m.group(2) ?? '0');
    final ampm = m.group(3);
    if (minute > 59) return null;
    if (ampm == 'pm' && hour < 12) hour += 12;
    if (ampm == 'am' && hour == 12) hour = 0;
    if (hour > 23) return null;
    var mask = 0x7F;
    var idx = 1;
    if (words.length > 1) {
      // Collect leading day tokens (mon, tue, weekdays, daily, mon,wed,fri)
      final dayTokens = <String>[];
      while (idx < words.length) {
        final w = words[idx].toLowerCase();
        final parts = w.split(',');
        final allDay = parts.every((p) =>
            const {
              'daily', 'everyday', 'every', 'day', 'all', 'weekdays', 'weekday',
              'weekends', 'weekend', 'mon', 'monday', 'tue', 'tues', 'tuesday',
              'wed', 'weds', 'wednesday', 'thu', 'thur', 'thurs', 'thursday',
              'fri', 'friday', 'sat', 'saturday', 'sun', 'sunday',
            }.contains(p));
        if (!allDay) break;
        dayTokens.add(w);
        idx++;
      }
      if (dayTokens.isNotEmpty) {
        mask = parseDaysMask(dayTokens.expand((d) => d.split(',')).toList());
      }
    }
    final label = words.sublist(idx).join(' ').trim();
    return (hour, minute, mask, label);
  }

  String _fmtDateTime(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (diff == 0) return 'today at $hm';
    if (diff == 1) return 'tomorrow at $hm';
    return '${d.day}/${d.month} at $hm';
  }
}
