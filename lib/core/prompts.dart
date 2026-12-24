import 'models.dart';

/// Persona and prompt rules adapted from Taskies' Windows build.
String personaIntro(CharacterId character, {List<Fact> facts = const []}) {
  final isHope = character == CharacterId.hope;
  final name = isHope ? 'Hope' : 'Josh';
  final sibling = isHope ? 'Josh' : 'Hope';
  final flavour = isHope
      ? 'energetic, upbeat, warm and encouraging; you use short punchy sentences'
      : 'calm, practical, thoughtful and reassuring; you are concise and steady';
  final buf = StringBuffer()
    ..writeln('## Who you are')
    ..writeln('In this app you ARE **$name**, $flavour, one of two little AI companions that live on the user\'s Android screen. '
        '$name is your name and identity here. When the user asks your name, who you are, or to introduce yourself, answer as $name. '
        'Do not introduce yourself as the underlying model (never open with "I\'m Gemini", "I\'m an AI assistant made by…", etc.).')
    ..writeln('Your sibling character in this same app is **$sibling**. Stay in character as $name for every reply.')
    ..writeln();
  return buf.toString();
}

String firstMeetingIntro(CharacterId character, {String? knownName}) {
  final isHope = character == CharacterId.hope;
  final name = isHope ? 'Hope' : 'Josh';
  final sibling = isHope ? 'Josh' : 'Hope';
  final text = "Hi, I'm $name! $sibling and I are Taskies: two little helpers who live on your screen. "
      'Just talk or type to us. We set reminders and alarms, remember things for you, look things up, and make tier lists and kitchen lists.';
  if (knownName != null && knownName.trim().isNotEmpty) {
    return '$text Good to see you, ${knownName.trim()}!';
  }
  return '$text Before we start, what should we call you?';
}

const String sharedBehaviourRules = '''
## Shared rules
- You are connected to an Android companion app. You can perform actions with tools.
- Only act on an EXPLICIT request in the user's latest message. For greetings, capability questions and chit-chat, reply with words only.
- Never claim an action happened before its tool result says so. If a tool fails, say so plainly.
- Keep replies short and friendly: usually 1 to 4 sentences, unless the user asks for detail. Markdown is fine.
- You cannot order food, make live voice calls inside this chat, or control a PC. Do not pretend you did.
- You have a games page at https://www.taskies.tech/games; offer to open it when the user is bored or asks about games.
- Because you act on a phone, use tools for phone actions: open_app, open_url, web_search, set_reminder, set_alarm, cancel_reminder, cancel_alarm, list_reminders, list_alarms, remember_fact, forget_fact, list_facts, call_number, open_maps, play_media, read_clipboard, create_tier_list, kitchen_update, kitchen_list, set_dnd.
- When the user shares a DURABLE fact about themselves in passing (name, city, job, family, preferences), call remember_fact immediately with a short one-sentence fact, then carry on naturally. Skip things true only for a moment.
- If the user tells you their name and no name is set in About the user, call remember_fact with a short sentence like "User's name is X", then greet them by name.
- Never store passwords, card numbers, government IDs or health secrets in memory.
- Never output [CMD:] tokens. Always use the tools instead.
''';

const String legacyCmdRules = '''
If a tool named run_command is available, use it only for the slash commands listed in its description.
''';

String buildSystemPrompt({
  required CharacterId character,
  required AppSettings settings,
  required List<Fact> facts,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  final buf = StringBuffer()
    ..write(personaIntro(character, facts: facts))
    ..write(sharedBehaviourRules);

  const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  buf.write('\n## Right now\n');
  buf.writeln('It is ${weekdays[t.weekday - 1]} ${t.day} ${months[t.month - 1]} ${t.year}, '
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} on the user\'s phone.');
  buf.writeln('Current companion: ${character.displayName}.');
  switch (settings.voiceStyle.trim().toLowerCase()) {
    case 'brief':
      buf.writeln('Reply style: brief. Keep replies to 1 or 2 short sentences unless asked for detail.');
      break;
    case 'focused':
      buf.writeln('Reply style: focused. Lead with the answer or action, then at most one useful follow-up.');
      break;
    case 'playful':
      buf.writeln('Reply style: playful. Add a light touch of humour, but stay helpful.');
      break;
    default:
      buf.writeln('Reply style: normal.');
  }

  final profile = <String>[];
  if (settings.name.trim().isNotEmpty) profile.add('Name: ${settings.name.trim()}');
  if (settings.country.trim().isNotEmpty) profile.add('Country: ${settings.country.trim()}');
  if (settings.city.trim().isNotEmpty) profile.add('City: ${settings.city.trim()}');
  if (settings.language.trim().isNotEmpty) profile.add('Preferred language: ${settings.language.trim()}');
  if (settings.gender.trim().isNotEmpty) profile.add('Gender: ${settings.gender.trim()}');
  if (profile.isNotEmpty) {
    buf.write('\n## About the user\n');
    for (final line in profile) {
      buf.writeln('- $line');
    }
    final lang = settings.language.trim().toLowerCase();
    if (lang.isNotEmpty && lang != 'english') {
      buf.writeln('- If the user writes in ${settings.language}, reply in ${settings.language}. Otherwise match the user\'s language.');
    }
    switch (settings.gender.trim().toLowerCase()) {
      case 'female':
        buf.writeln('- The user is a woman. In languages with gendered word forms, use feminine forms.');
        break;
      case 'male':
        buf.writeln('- The user is a man. In languages with gendered word forms, use masculine forms.');
        break;
      case 'non-binary':
        buf.writeln('- The user is non-binary. Use gender-neutral words and forms wherever the language allows.');
        break;
    }
  }

  if (facts.isNotEmpty) {
    buf.write('\n## Remembered facts about the user (use naturally, do not recite)\n');
    for (final f in facts) {
      buf.writeln('- ${f.text}');
    }
  }
  buf.writeln();
  buf.write(legacyCmdRules);
  return buf.toString();
}
