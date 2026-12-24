import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models.dart';
import '../services/app_services.dart';
import '../data/jokes.dart';

class AppState {
  final AppSettings settings;
  final List<Fact> facts;
  final List<Reminder> reminders;
  final List<Alarm> alarms;
  final List<TierList> tierLists;
  final List<KitchenItem> kitchenItems;
  final bool hasApiKey;
  final int jokeIndex;

  const AppState({
    required this.settings,
    required this.facts,
    required this.reminders,
    required this.alarms,
    required this.tierLists,
    required this.kitchenItems,
    required this.hasApiKey,
    this.jokeIndex = 0,
  });

  AppState copyWith({
    AppSettings? settings,
    List<Fact>? facts,
    List<Reminder>? reminders,
    List<Alarm>? alarms,
    List<TierList>? tierLists,
    List<KitchenItem>? kitchenItems,
    bool? hasApiKey,
    int? jokeIndex,
  }) {
    return AppState(
      settings: settings ?? this.settings,
      facts: facts ?? this.facts,
      reminders: reminders ?? this.reminders,
      alarms: alarms ?? this.alarms,
      tierLists: tierLists ?? this.tierLists,
      kitchenItems: kitchenItems ?? this.kitchenItems,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      jokeIndex: jokeIndex ?? this.jokeIndex,
    );
  }

  int get overdueReminders =>
      reminders.where((r) => !r.done && r.dueAt.isBefore(DateTime.now())).length;
}

final appControllerProvider =
    NotifierProvider<AppController, AppState>(AppController.new);

class AppController extends Notifier<AppState> {
  AppServices get _s => AppServices.instance;
  int _jokeCursor = 0;

  // Public read accessors so services and chat sessions do not touch Notifier.state.
  AppSettings get settings => state.settings;
  List<Fact> get facts => state.facts;
  List<Reminder> get reminders => state.reminders;
  List<Alarm> get alarms => state.alarms;
  List<TierList> get tierLists => state.tierLists;
  List<KitchenItem> get kitchenItems => state.kitchenItems;

  @override
  AppState build() {
    _jokeCursor = 0;
    return AppState(
      settings: _s.settings,
      facts: _s.facts,
      reminders: _s.reminders,
      alarms: _s.alarms,
      tierLists: _s.tierLists,
      kitchenItems: _s.kitchenItems,
      hasApiKey: _s.apiKey.isNotEmpty,
    );
  }

  // ---------------- Settings ----------------
  Future<void> updateSettings(void Function(AppSettings s) mutate) async {
    final next = AppSettings.decode(state.settings.encode());
    mutate(next);
    await _s.db.saveSettings(next);
    _s.settings = next;
    state = state.copyWith(settings: next);
    await _s.notifications.applyProactive(next);
    if (!next.showJosh && !next.showHope) {
      await _s.overlay.hide();
    } else {
      await _s.overlay.pushState(next);
    }
  }

  Future<void> completeOnboarding() async {
    await updateSettings((s) => s.onboardingDone = true);
  }

  Future<void> markFirstMeetingDone() async {
    await updateSettings((s) => s.firstMeetingDone = true);
  }

  Future<void> setApiKey(String key) async {
    final trimmed = key.trim();
    await _s.keys.saveGeminiKey(trimmed);
    _s.apiKey = trimmed;
    state = state.copyWith(hasApiKey: trimmed.isNotEmpty);
  }

  Future<String> apiKey() => _s.getApiKey();

  // ---------------- Facts ----------------
  Future<bool> addFact(String text) async {
    final ok = await _s.db.addFact(text);
    if (ok) {
      // "I live in X" facts also keep About You -> City in sync.
      final place = RegExp(
        r'\b(?:i\s+|user\s+)?(?:live|lives|living)\s+in\s+([A-Za-z][A-Za-z .\-]{1,40})',
        caseSensitive: false,
      ).firstMatch(text);
      if (place != null) {
        final city = place.group(1)!.trim().replaceFirst(RegExp(r'[.,!?]+$'), '');
        if (city.isNotEmpty) await updateSettings((s) => s.city = city);
      }
    }
    await _reloadFacts();
    return ok;
  }

  Future<int> forgetFacts(String query) async {
    final n = await _s.db.forgetFacts(query);
    await _reloadFacts();
    return n;
  }

  Future<void> deleteFact(int id) async {
    await _s.db.deleteFact(id);
    await _reloadFacts();
  }

  Future<void> _reloadFacts() async {
    state = state.copyWith(facts: await _s.db.listFacts());
  }

  // ---------------- Reminders ----------------
  Future<Reminder> addReminder(DateTime dueAt, String text) async {
    final reminder = Reminder(
      id: 'r${DateTime.now().microsecondsSinceEpoch}',
      dueAt: dueAt,
      text: text.trim(),
    );
    await _s.db.saveReminder(reminder);
    await _s.notifications.scheduleReminder(reminder, settings: state.settings);
    await _reloadReminders();
    return reminder;
  }

  Future<void> deleteReminder(String id) async {
    await _s.db.deleteReminder(id);
    await _s.notifications.cancelReminder(id);
    await _reloadReminders();
  }

  Future<void> _reloadReminders() async {
    state = state.copyWith(reminders: await _s.db.listReminders());
  }

  // ---------------- Alarms ----------------
  Future<Alarm> addAlarm({
    required int hour,
    required int minute,
    required int daysMask,
    String label = '',
  }) async {
    final alarm = Alarm(
      id: 'a${DateTime.now().microsecondsSinceEpoch}',
      hour: hour,
      minute: minute,
      daysMask: daysMask,
      label: label.trim(),
    );
    await _s.db.saveAlarm(alarm);
    await _s.notifications.scheduleAlarm(alarm, settings: state.settings);
    await _reloadAlarms();
    return alarm;
  }

  Future<void> deleteAlarm(String id) async {
    await _s.db.deleteAlarm(id);
    await _s.notifications.cancelAlarm(id);
    await _reloadAlarms();
  }

  Future<void> toggleAlarm(Alarm alarm) async {
    final next = Alarm(
      id: alarm.id,
      hour: alarm.hour,
      minute: alarm.minute,
      daysMask: alarm.daysMask,
      label: alarm.label,
      enabled: !alarm.enabled,
    );
    await _s.db.saveAlarm(next);
    if (next.enabled) {
      await _s.notifications.scheduleAlarm(next, settings: state.settings);
    } else {
      await _s.notifications.cancelAlarm(next.id);
    }
    await _reloadAlarms();
  }

  Future<void> _reloadAlarms() async {
    state = state.copyWith(alarms: await _s.db.listAlarms());
  }

  // ---------------- Tier lists ----------------
  Future<TierList> createTierList(String title, List<String> items) async {
    final now = DateTime.now();
    final list = TierList(
      id: 't${now.microsecondsSinceEpoch}',
      title: title.trim().isEmpty ? 'Untitled tier list' : title.trim(),
      items: [
        for (var i = 0; i < items.length; i++)
          if (items[i].trim().isNotEmpty)
            TierItem(id: 'i${now.microsecondsSinceEpoch}_$i', text: items[i].trim())
      ],
      updatedAt: now,
    );
    await _s.db.saveTierList(list);
    await _reloadTierLists();
    return list;
  }

  Future<void> saveTierList(TierList list) async {
    await _s.db.saveTierList(list);
    await _reloadTierLists();
  }

  Future<void> deleteTierList(String id) async {
    await _s.db.deleteTierList(id);
    await _reloadTierLists();
  }

  Future<void> _reloadTierLists() async {
    state = state.copyWith(tierLists: await _s.db.listTierLists());
  }

  // ---------------- Kitchen ----------------
  Future<bool> addKitchenItem(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return false;
    final lower = clean.toLowerCase();
    for (final item in state.kitchenItems) {
      if (item.name.toLowerCase() == lower) return false;
    }
    await _s.db.saveKitchenItem(
      KitchenItem(id: 'k${DateTime.now().microsecondsSinceEpoch}', name: clean, updatedAt: DateTime.now()),
    );
    await _reloadKitchen();
    return true;
  }

  Future<void> toggleKitchenLow(KitchenItem item) async {
    await _s.db.saveKitchenItem(
      KitchenItem(id: item.id, name: item.name, low: !item.low, updatedAt: DateTime.now()),
    );
    await _reloadKitchen();
  }

  Future<void> deleteKitchenItem(String id) async {
    await _s.db.deleteKitchenItem(id);
    await _reloadKitchen();
  }

  Future<void> _reloadKitchen() async {
    state = state.copyWith(kitchenItems: await _s.db.listKitchenItems());
  }

  // ---------------- Proactive ----------------
  String nextJoke() {
    _jokeCursor = (_jokeCursor + 1) % kJokes.length;
    return kJokes[_jokeCursor].text;
  }

  /// A one-time daily greeting for the home screen, or null if already shown / disabled.
  String? takeDailyGreeting() {
    final s = state.settings;
    if (!s.dailyGreetingEnabled || s.dnd || s.onboardingDone == false) return null;
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (s.lastGreetingDate == today) return null;
    final hour = now.hour;
    final String part;
    if (hour < 5) {
      part = 'Burning the midnight oil';
    } else if (hour < 12) {
      part = 'Good morning';
    } else if (hour < 17) {
      part = 'Good afternoon';
    } else {
      part = 'Good evening';
    }
    final who = s.name.trim().isNotEmpty ? ', ${s.name.trim()}' : '';
    // Save without awaiting; UI calls this once per launch/session.
    updateSettings((st) => st.lastGreetingDate = today);
    final character = s.showHope ? 'Hope' : 'Josh';
    return '$part$who! $character here. Tap a character to chat, or ask me for help with your day.';
  }
}
