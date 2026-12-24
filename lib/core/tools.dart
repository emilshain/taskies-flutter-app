import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/native_bridge.dart';
import '../state/app_controller.dart';
import 'time_parse.dart';

Map<String, dynamic> _str(String description) =>
    {'type': 'STRING', 'description': description};
Map<String, dynamic> _int(String description) =>
    {'type': 'INTEGER', 'description': description};
Map<String, dynamic> _bool(String description) =>
    {'type': 'BOOLEAN', 'description': description};
Map<String, dynamic> _arr(String description, String itemType) => {
      'type': 'ARRAY',
      'description': description,
      'items': {'type': itemType},
    };
Map<String, dynamic> _obj(Map<String, dynamic> properties, [List<String> required = const []]) => {
      'type': 'OBJECT',
      'properties': properties,
      if (required.isNotEmpty) 'required': required,
    };

const Map<String, String> kAppPackages = {
  'spotify': 'com.spotify.music',
  'whatsapp': 'com.whatsapp',
  'youtube': 'com.google.android.youtube',
  'instagram': 'com.instagram.android',
  'maps': 'com.google.android.apps.maps',
  'google maps': 'com.google.android.apps.maps',
  'chrome': 'com.android.chrome',
  'gmail': 'com.google.android.gm',
  'telegram': 'org.telegram.messenger',
  'netflix': 'com.netflix.mediaclient',
  'swiggy': 'in.swiggy.android',
  'zomato': 'com.application.zomato',
  'play store': 'com.android.vending',
  'google play': 'com.android.vending',
  'snapchat': 'com.snapchat.android',
  'discord': 'com.discord',
  'phone': 'com.google.android.dialer',
  'messages': 'com.google.android.apps.messaging',
  'clock': 'com.google.android.deskclock',
  'calendar': 'com.google.android.calendar',
  'camera': 'com.google.android.GoogleCamera',
  'files': 'com.google.android.documentsui',
  'settings': 'com.android.settings',
  'linkedin': 'com.linkedin.android',
  'x': 'com.twitter.android',
  'twitter': 'com.twitter.android',
  'reddit': 'com.reddit.frontpage',
  'amazon': 'in.amazon.mShop.android.shopping',
  'flipkart': 'com.flipkart.android',
};

/// Declarations sent to Gemini as functionDeclarations.
List<Map<String, dynamic>> buildToolDeclarations() => [
      {
        'name': 'remember_fact',
        'description': 'Save a durable fact about the user to long-term memory.',
        'parameters': _obj({'fact': _str('One short sentence, e.g. "User loves filter coffee".')}, ['fact']),
      },
      {
        'name': 'forget_fact',
        'description': 'Remove remembered facts whose text contains the query (case-insensitive).',
        'parameters': _obj({'query': _str('A word or phrase to forget.')}, ['query']),
      },
      {'name': 'list_facts', 'description': 'List all remembered facts about the user.', 'parameters': _obj({})},
      {
        'name': 'set_reminder',
        'description': 'Set a one-off reminder that fires as a notification. Understands "20m", "2h", "5pm", "tomorrow 9am".',
        'parameters': _obj({
          'when': _str('When, e.g. "20m", "2h", "5pm", "tomorrow 9am".'),
          'message': _str('What to remind the user about.'),
        }, ['when', 'message']),
      },
      {'name': 'list_reminders', 'description': 'List scheduled reminders with ids and times.', 'parameters': _obj({})},
      {
        'name': 'cancel_reminder',
        'description': 'Cancel a reminder by id or by a few words of its text.',
        'parameters': _obj({'id_or_text': _str('The reminder id or words from its text.')}, ['id_or_text']),
      },
      {
        'name': 'set_alarm',
        'description': 'Set a recurring alarm at a clock time (24-hour hour and minute).',
        'parameters': _obj({
          'hour': _int('Hour 0-23.'),
          'minute': _int('Minute 0-59.'),
          'label': _str('Optional label, e.g. "Wake up".'),
          'days': _arr('Optional days: daily, weekdays, weekends, or mon,tue,wed…', 'STRING'),
        }, ['hour', 'minute']),
      },
      {'name': 'list_alarms', 'description': 'List all alarms with ids, times and days.', 'parameters': _obj({})},
      {
        'name': 'cancel_alarm',
        'description': 'Delete an alarm by its id (use list_alarms first).',
        'parameters': _obj({'id': _str('Alarm id from list_alarms.')}, ['id']),
      },
      {
        'name': 'open_app',
        'description': 'Open an installed Android app by name (Spotify, WhatsApp, YouTube, Maps, Chrome, Instagram, …). Falls back to Play Store search.',
        'parameters': _obj({'name': _str('The app name, e.g. "Spotify".')}, ['name']),
      },
      {
        'name': 'open_url',
        'description': 'Open a web URL in the browser.',
        'parameters': _obj({'url': _str('Full URL, e.g. https://taskies.tech/games.')}, ['url']),
      },
      {
        'name': 'web_search',
        'description': 'Open a Google search for a query in the browser.',
        'parameters': _obj({'query': _str('What to search for.')}, ['query']),
      },
      {
        'name': 'call_number',
        'description': 'Open the dialer to call a phone number, or WhatsApp chat with a number. Needs a full phone number.',
        'parameters': _obj({
          'target': _str('Phone number, preferably with country code.'),
          'whatsapp': _bool('True to open WhatsApp instead of the phone dialer.'),
        }, ['target']),
      },
      {
        'name': 'open_maps',
        'description': 'Open a map search for an address or place.',
        'parameters': _obj({'query': _str('Address, place name or coordinates.')}, ['query']),
      },
      {
        'name': 'play_media',
        'description': 'Open a search for a song, artist or video on YouTube or Spotify.',
        'parameters': _obj({
          'query': _str('Song, artist or video to search for.'),
          'platform': _str('Optional: "youtube" (default) or "spotify".'),
        }, ['query']),
      },
      {'name': 'read_clipboard', 'description': 'Read the text currently on the clipboard.', 'parameters': _obj({})},
      {
        'name': 'create_tier_list',
        'description': 'Create a tier list (S to E) for any set of items. Items start unranked so the user can drag them.',
        'parameters': _obj({
          'title': _str('Title, e.g. "Pizza toppings".'),
          'items': _arr('Items to rank.', 'STRING'),
        }, ['title', 'items']),
      },
      {
        'name': 'kitchen_update',
        'description': 'Update the Kitchen inventory: add items, remove items, or mark items as running low.',
        'parameters': _obj({
          'items': _arr('Item names.', 'STRING'),
          'action': _str('One of: add (default), remove, low, unlow.'),
        }, ['items']),
      },
      {'name': 'kitchen_list', 'description': 'List what is in the Kitchen inventory and what is running low.', 'parameters': _obj({})},
      {
        'name': 'set_dnd',
        'description': 'Turn Do Not Disturb on or off (silences proactive bubbles and notifications).',
        'parameters': _obj({'enabled': _bool('True to turn DND on.')}, ['enabled']),
      },
    ];

class ToolExecutor {
  ToolExecutor(this.controller);
  final AppController controller;

  Future<Map<String, dynamic>> run(String name, Map<String, dynamic> args) async {
    try {
      switch (name) {
        case 'remember_fact':
          return await _remember(args);
        case 'forget_fact':
          return await _forget(args);
        case 'list_facts':
          return {
            'facts': [for (final f in controller.facts) f.text]
          };
        case 'set_reminder':
          return await _setReminder(args);
        case 'list_reminders':
          return {
            'reminders': [
              for (final r in controller.reminders)
                {
                  'id': r.id,
                  'text': r.text,
                  'due': r.dueAt.toIso8601String(),
                  if (r.overdue) 'overdue': true,
                }
            ]
          };
        case 'cancel_reminder':
          return await _cancelReminder(args);
        case 'set_alarm':
          return await _setAlarm(args);
        case 'list_alarms':
          return {
            'alarms': [
              for (final a in controller.alarms)
                {'id': a.id, 'time': a.timeLabel, 'days': a.daysLabel, 'label': a.label, 'enabled': a.enabled}
            ]
          };
        case 'cancel_alarm':
          return await _cancelAlarm(args);
        case 'open_app':
          return await _openApp(args);
        case 'open_url':
          return await _openUrl(args);
        case 'web_search':
          return await _webSearch(args);
        case 'call_number':
          return await _call(args);
        case 'open_maps':
          return await _openMaps(args);
        case 'play_media':
          return await _playMedia(args);
        case 'read_clipboard':
          return await _readClipboard();
        case 'create_tier_list':
          return await _createTierList(args);
        case 'kitchen_update':
          return await _kitchenUpdate(args);
        case 'kitchen_list':
          return {
            'items': [
              for (final i in controller.kitchenItems) {'name': i.name, if (i.low) 'low': true}
            ]
          };
        case 'set_dnd':
          final enabled = args['enabled'] == true;
          await controller.updateSettings((s) => s.dnd = enabled);
          return {'ok': true, 'dnd': enabled};
        default:
          return {'ok': false, 'error': 'Unknown tool: $name'};
      }
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> _remember(Map<String, dynamic> args) async {
    final fact = (args['fact'] ?? '').toString().trim();
    if (fact.isEmpty) return {'ok': false, 'error': 'Empty fact.'};
    final added = await controller.addFact(fact);
    return {'ok': true, 'added': added, 'message': added ? 'Remembered.' : 'Already remembered.'};
  }

  Future<Map<String, dynamic>> _forget(Map<String, dynamic> args) async {
    final query = (args['query'] ?? '').toString().trim();
    if (query.isEmpty) return {'ok': false, 'error': 'Empty query.'};
    final n = await controller.forgetFacts(query);
    return {'ok': true, 'removed': n};
  }

  Future<Map<String, dynamic>> _setReminder(Map<String, dynamic> args) async {
    final when = (args['when'] ?? '').toString();
    final message = (args['message'] ?? '').toString().trim();
    if (message.isEmpty) return {'ok': false, 'error': 'Missing reminder message.'};
    final due = parseWhen(when);
    if (due == null) {
      return {'ok': false, 'error': 'Could not understand the time "$when". Try "20m", "2h", "5pm" or "tomorrow 9am".'};
    }
    final r = await controller.addReminder(due, message);
    return {'ok': true, 'id': r.id, 'due': r.dueAt.toIso8601String(), 'text': r.text, 'note': 'Reminder set.'};
  }

  Future<Map<String, dynamic>> _cancelReminder(Map<String, dynamic> args) async {
    final key = (args['id_or_text'] ?? '').toString().trim().toLowerCase();
    if (key.isEmpty) return {'ok': false, 'error': 'Missing id or text.'};
    for (final r in controller.reminders) {
      if (r.id.toLowerCase() == key || r.text.toLowerCase().contains(key)) {
        await controller.deleteReminder(r.id);
        return {'ok': true, 'cancelled': r.text};
      }
    }
    return {'ok': false, 'error': 'No reminder matched "$key".'};
  }

  Future<Map<String, dynamic>> _setAlarm(Map<String, dynamic> args) async {
    final hour = (args['hour'] as num?)?.toInt();
    final minute = (args['minute'] as num?)?.toInt() ?? 0;
    if (hour == null || hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return {'ok': false, 'error': 'Invalid time. Use hour 0-23 and minute 0-59.'};
    }
    final rawDays = args['days'];
    final days = rawDays is List ? rawDays.map((e) => e.toString()).toList() : <String>[];
    final mask = days.isEmpty ? 0x7F : parseDaysMask(days);
    final label = (args['label'] ?? '').toString().trim();
    final a = await controller.addAlarm(hour: hour, minute: minute, daysMask: mask, label: label);
    return {'ok': true, 'id': a.id, 'time': a.timeLabel, 'days': a.daysLabel, 'label': a.label};
  }

  Future<Map<String, dynamic>> _cancelAlarm(Map<String, dynamic> args) async {
    final id = (args['id'] ?? '').toString().trim();
    for (final a in controller.alarms) {
      if (a.id == id) {
        await controller.deleteAlarm(id);
        return {'ok': true, 'cancelled': a.timeLabel};
      }
    }
    return {'ok': false, 'error': 'No alarm with id "$id".'};
  }

  Future<Map<String, dynamic>> _openApp(Map<String, dynamic> args) async {
    final raw = (args['name'] ?? '').toString().trim();
    if (raw.isEmpty) return {'ok': false, 'error': 'Missing app name.'};
    final key = raw.toLowerCase();
    final pkg = kAppPackages[key] ?? (key.contains('.') ? key : null);
    if (pkg != null) {
      final opened = await NativeBridge.openApp(pkg);
      if (opened) return {'ok': true, 'opened': raw};
      final store = Uri.parse('market://details?id=$pkg');
      if (await _launch(store)) return {'ok': true, 'note': '$raw is not installed, so the Play Store page was opened.'};
      return {'ok': false, 'error': 'Could not open $raw.'};
    }
    final search = Uri.parse('market://search?q=${Uri.encodeComponent(raw)}');
    if (await _launch(search)) return {'ok': true, 'note': 'I do not know that app by heart, so I opened a Play Store search.'};
    return {'ok': false, 'error': 'I do not know an app called "$raw".'};
  }

  Future<Map<String, dynamic>> _openUrl(Map<String, dynamic> args) async {
    var raw = (args['url'] ?? '').toString().trim();
    if (raw.isEmpty) return {'ok': false, 'error': 'Missing URL.'};
    if (!raw.contains('://')) raw = 'https://$raw';
    final uri = Uri.tryParse(raw);
    if (uri == null) return {'ok': false, 'error': 'That URL is not valid.'};
    final ok = await _launch(uri);
    return ok ? {'ok': true, 'opened': uri.toString()} : {'ok': false, 'error': 'No app could open that URL.'};
  }

  Future<Map<String, dynamic>> _webSearch(Map<String, dynamic> args) async {
    final q = (args['query'] ?? '').toString().trim();
    if (q.isEmpty) return {'ok': false, 'error': 'Missing query.'};
    final uri = Uri.parse('https://www.google.com/search?q=${Uri.encodeComponent(q)}');
    final ok = await _launch(uri);
    return ok ? {'ok': true, 'searched': q} : {'ok': false, 'error': 'Could not open the browser.'};
  }

  Future<Map<String, dynamic>> _call(Map<String, dynamic> args) async {
    final raw = (args['target'] ?? '').toString().trim();
    final whatsapp = args['whatsapp'] == true;
    final digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.length < 6) {
      return {'ok': false, 'error': 'I need a full phone number (with country code) to call or open WhatsApp.'};
    }
    final Uri uri;
    if (whatsapp) {
      final phone = digits.replaceAll('+', '');
      uri = Uri.parse('https://wa.me/$phone');
    } else {
      uri = Uri.parse('tel:$digits');
    }
    final ok = await _launch(uri);
    return ok ? {'ok': true, 'opened': whatsapp ? 'WhatsApp chat' : 'dialer', 'number': digits} : {'ok': false, 'error': 'Could not open the dialer.'};
  }

  Future<Map<String, dynamic>> _openMaps(Map<String, dynamic> args) async {
    final q = (args['query'] ?? '').toString().trim();
    if (q.isEmpty) return {'ok': false, 'error': 'Missing place or address.'};
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(q)}');
    final ok = await _launch(uri);
    return ok ? {'ok': true, 'opened': q} : {'ok': false, 'error': 'Could not open maps.'};
  }

  Future<Map<String, dynamic>> _playMedia(Map<String, dynamic> args) async {
    final q = (args['query'] ?? '').toString().trim();
    if (q.isEmpty) return {'ok': false, 'error': 'Missing song or video.'};
    final platform = (args['platform'] ?? 'youtube').toString().toLowerCase();
    final enc = Uri.encodeComponent(q);
    final uri = platform.contains('spotify')
        ? Uri.parse('https://open.spotify.com/search/$enc')
        : Uri.parse('https://www.youtube.com/results?search_query=$enc');
    final ok = await _launch(uri);
    return ok ? {'ok': true, 'platform': platform, 'query': q} : {'ok': false, 'error': 'Could not open the media app.'};
  }

  Future<Map<String, dynamic>> _readClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) return {'ok': true, 'clipboard': '', 'note': 'Clipboard is empty.'};
    return {'ok': true, 'clipboard': text.length > 1500 ? '${text.substring(0, 1500)}…' : text};
  }

  Future<Map<String, dynamic>> _createTierList(Map<String, dynamic> args) async {
    final title = (args['title'] ?? 'Tier list').toString().trim();
    final rawItems = args['items'];
    final items = <String>[
      if (rawItems is List)
        for (final i in rawItems)
          if (i.toString().trim().isNotEmpty) i.toString().trim()
    ];
    if (items.isEmpty) return {'ok': false, 'error': 'No items to rank.'};
    final list = await controller.createTierList(title, items);
    return {
      'ok': true,
      'id': list.id,
      'title': list.title,
      'items': [for (final i in list.items) i.text],
      'note': 'Tier list created. The user can open Tier List to drag items between S and E.',
    };
  }

  Future<Map<String, dynamic>> _kitchenUpdate(Map<String, dynamic> args) async {
    final rawItems = args['items'];
    final items = <String>[
      if (rawItems is List)
        for (final i in rawItems)
          if (i.toString().trim().isNotEmpty) i.toString().trim()
    ];
    final action = (args['action'] ?? 'add').toString().toLowerCase();
    if (items.isEmpty) return {'ok': false, 'error': 'No items given.'};
    final messages = <String>[];
    switch (action) {
      case 'remove':
        for (final name in items) {
          final lower = name.toLowerCase();
          final matches = controller.kitchenItems.where((k) => k.name.toLowerCase() == lower).toList();
          for (final m in matches) {
            await controller.deleteKitchenItem(m.id);
          }
          messages.add(matches.isEmpty ? '$name (not found)' : 'removed $name');
        }
        break;
      case 'low':
      case 'unlow':
        final wantLow = action == 'low';
        for (final name in items) {
          final lower = name.toLowerCase();
          final matches = controller.kitchenItems.where((k) => k.name.toLowerCase().contains(lower)).toList();
          if (matches.isEmpty) {
            await controller.addKitchenItem(name);
            final added = controller.kitchenItems.where((k) => k.name.toLowerCase() == lower).toList();
            for (final a in added) {
              if (a.low != wantLow) await controller.toggleKitchenLow(a);
            }
            messages.add('${wantLow ? 'marked low' : 'added'} $name');
          } else {
            for (final m in matches) {
              if (m.low != wantLow) await controller.toggleKitchenLow(m);
            }
            messages.add('${wantLow ? 'marked low' : 'in stock'}: $name');
          }
        }
        break;
      default: // add
        for (final name in items) {
          final ok = await controller.addKitchenItem(name);
          messages.add(ok ? 'added $name' : '$name already on the list');
        }
    }
    return {
      'ok': true,
      'changes': messages,
      'items': [for (final i in controller.kitchenItems) i.name],
    };
  }

  Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
