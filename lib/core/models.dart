import 'dart:convert';

enum CharacterId { josh, hope }

extension CharacterX on CharacterId {
  String get id => name;
  String get displayName => this == CharacterId.josh ? 'Josh' : 'Hope';
  String get tagline => this == CharacterId.josh
      ? 'Calm, practical and always steady.'
      : 'Upbeat, warm and full of energy.';
  String get spriteAsset => 'assets/sprites/$name.png';
  String get animAsset => 'assets/sprites/$name.webp';
  static CharacterId fromId(String id) =>
      id == 'hope' ? CharacterId.hope : CharacterId.josh;
}

const List<String> kLanguages = [
  'English', 'Hindi', 'Bengali', 'Marathi', 'Tamil', 'Telugu', 'Gujarati',
  'Kannada', 'Malayalam', 'Punjabi', 'Urdu', 'Arabic', 'Chinese (Mandarin)',
  'Dutch', 'French', 'German', 'Indonesian', 'Italian', 'Japanese', 'Korean',
  'Polish', 'Portuguese', 'Russian', 'Spanish', 'Thai', 'Turkish', 'Ukrainian',
  'Vietnamese',
];

const List<String> kGenders = ['female', 'male', 'non-binary', 'prefer not to say'];

const List<String> kThemes = ['ember', 'coal', 'midnight', 'cloud', 'moss'];
const List<String> kSizes = ['small', 'medium', 'large'];
const List<String> kVoiceStyles = ['normal', 'brief', 'focused', 'playful'];
const List<String> kGeminiModels = [
  'gemini-2.5-flash',
  'gemini-2.5-pro',
  'gemini-2.0-flash',
];

class AppSettings {
  bool onboardingDone;
  String name;
  String country;
  String city;
  String language;
  String gender;
  bool showJosh;
  bool showHope;
  String joshSize;
  String hopeSize;
  String theme;
  bool soundsEnabled;
  bool dnd;
  String provider;
  String geminiModel;
  String voiceStyle;
  bool conversationMemoryEnabled;
  bool dailyGreetingEnabled;
  bool jokesEnabled;
  bool hydrationEnabled;
  int hydrationMinutes;
  bool eyeRestEnabled;
  int eyeRestMinutes;
  bool firstMeetingDone;
  String lastGreetingDate;

  AppSettings({
    this.onboardingDone = false,
    this.name = '',
    this.country = '',
    this.city = '',
    this.language = 'English',
    this.gender = 'prefer not to say',
    this.showJosh = true,
    this.showHope = true,
    this.joshSize = 'medium',
    this.hopeSize = 'medium',
    this.theme = 'coal',
    this.soundsEnabled = true,
    this.dnd = false,
    this.provider = 'gemini',
    this.geminiModel = 'gemini-2.5-flash',
    this.voiceStyle = 'normal',
    this.conversationMemoryEnabled = true,
    this.dailyGreetingEnabled = true,
    this.jokesEnabled = false,
    this.hydrationEnabled = false,
    this.hydrationMinutes = 45,
    this.eyeRestEnabled = false,
    this.eyeRestMinutes = 20,
    this.firstMeetingDone = false,
    this.lastGreetingDate = '',
  });

  Map<String, dynamic> toJson() => {
        'onboardingDone': onboardingDone,
        'name': name,
        'country': country,
        'city': city,
        'language': language,
        'gender': gender,
        'showJosh': showJosh,
        'showHope': showHope,
        'joshSize': joshSize,
        'hopeSize': hopeSize,
        'theme': theme,
        'soundsEnabled': soundsEnabled,
        'dnd': dnd,
        'provider': provider,
        'geminiModel': geminiModel,
        'voiceStyle': voiceStyle,
        'conversationMemoryEnabled': conversationMemoryEnabled,
        'dailyGreetingEnabled': dailyGreetingEnabled,
        'jokesEnabled': jokesEnabled,
        'hydrationEnabled': hydrationEnabled,
        'hydrationMinutes': hydrationMinutes,
        'eyeRestEnabled': eyeRestEnabled,
        'eyeRestMinutes': eyeRestMinutes,
        'firstMeetingDone': firstMeetingDone,
        'lastGreetingDate': lastGreetingDate,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        onboardingDone: j['onboardingDone'] as bool? ?? false,
        name: j['name'] as String? ?? '',
        country: j['country'] as String? ?? '',
        city: j['city'] as String? ?? '',
        language: j['language'] as String? ?? 'English',
        gender: j['gender'] as String? ?? 'prefer not to say',
        showJosh: j['showJosh'] as bool? ?? true,
        showHope: j['showHope'] as bool? ?? true,
        joshSize: j['joshSize'] as String? ?? 'medium',
        hopeSize: j['hopeSize'] as String? ?? 'medium',
        theme: j['theme'] as String? ?? 'coal',
        soundsEnabled: j['soundsEnabled'] as bool? ?? true,
        dnd: j['dnd'] as bool? ?? false,
        provider: j['provider'] as String? ?? 'gemini',
        geminiModel: j['geminiModel'] as String? ?? 'gemini-2.5-flash',
        voiceStyle: j['voiceStyle'] as String? ?? 'normal',
        conversationMemoryEnabled: j['conversationMemoryEnabled'] as bool? ?? true,
        dailyGreetingEnabled: j['dailyGreetingEnabled'] as bool? ?? true,
        jokesEnabled: j['jokesEnabled'] as bool? ?? false,
        hydrationEnabled: j['hydrationEnabled'] as bool? ?? false,
        hydrationMinutes: j['hydrationMinutes'] as int? ?? 45,
        eyeRestEnabled: j['eyeRestEnabled'] as bool? ?? false,
        eyeRestMinutes: j['eyeRestMinutes'] as int? ?? 20,
        firstMeetingDone: j['firstMeetingDone'] as bool? ?? false,
        lastGreetingDate: j['lastGreetingDate'] as String? ?? '',
      );

  String encode() => jsonEncode(toJson());
  static AppSettings decode(String raw) =>
      AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

class Fact {
  final int? id;
  final String text;
  final DateTime createdAt;
  Fact({this.id, required this.text, required this.createdAt});
}

class ChatMessage {
  final String role; // 'user' or 'model'
  final String text;
  final DateTime createdAt;
  ChatMessage({required this.role, required this.text, DateTime? createdAt})
      : createdAt = createdAt ?? DateTime.now();
}

class Reminder {
  final String id;
  final DateTime dueAt;
  final String text;
  final bool done;
  Reminder({required this.id, required this.dueAt, required this.text, this.done = false});

  bool get overdue => !done && dueAt.isBefore(DateTime.now());
}

class Alarm {
  final String id;
  final int hour;
  final int minute;
  final int daysMask; // bit 0 = Monday ... bit 6 = Sunday; 0 = one-off next occurrence
  final String label;
  final bool enabled;

  Alarm({
    required this.id,
    required this.hour,
    required this.minute,
    required this.daysMask,
    required this.label,
    this.enabled = true,
  });

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get daysLabel {
    if (daysMask == 0) return 'Once';
    if (daysMask == 0x7F) return 'Every day';
    if (daysMask == 0x1F) return 'Weekdays';
    if (daysMask == 0x60) return 'Weekends';
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return [for (var i = 0; i < 7; i++) if (daysMask & (1 << i) != 0) names[i]].join(', ');
  }
}

class TierItem {
  final String id;
  final String text;
  final String tier; // 'S','A','B','C','D','E' or 'unranked'
  TierItem({required this.id, required this.text, this.tier = 'unranked'});

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'tier': tier};
  factory TierItem.fromJson(Map<String, dynamic> j) =>
      TierItem(id: j['id'] as String, text: j['text'] as String, tier: j['tier'] as String? ?? 'unranked');
}

class TierList {
  final String id;
  final String title;
  final List<TierItem> items;
  final DateTime updatedAt;
  TierList({required this.id, required this.title, required this.items, required this.updatedAt});

  String encodeItems() => jsonEncode([for (final i in items) i.toJson()]);
  static List<TierItem> decodeItems(String raw) => [
        for (final e in jsonDecode(raw) as List) TierItem.fromJson(e as Map<String, dynamic>)
      ];
}

class KitchenItem {
  final String id;
  final String name;
  final bool low;
  final DateTime updatedAt;
  KitchenItem({required this.id, required this.name, this.low = false, required this.updatedAt});
}
