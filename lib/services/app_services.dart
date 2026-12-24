import '../core/db.dart';
import '../core/models.dart';
import 'gemini_service.dart';
import 'notifications_service.dart';
import 'overlay_service.dart';
import 'secure_keys.dart';

/// Simple service locator + cache. `main()` calls [init] before the UI starts.
class AppServices {
  AppServices._();
  static final AppServices instance = AppServices._();

  final AppDatabase db = AppDatabase();
  final SecureKeys keys = SecureKeys();
  final NotificationService notifications = NotificationService();
  final GeminiService gemini = GeminiService();
  final OverlayService overlay = OverlayService();

  AppSettings settings = AppSettings();
  List<Fact> facts = [];
  List<Reminder> reminders = [];
  List<Alarm> alarms = [];
  List<TierList> tierLists = [];
  List<KitchenItem> kitchenItems = [];
  String apiKey = '';
  bool initialized = false;

  Future<void> init() async {
    if (initialized) return;
    await db.open();
    settings = await db.loadSettings();
    facts = await db.listFacts();
    reminders = await db.listReminders();
    alarms = await db.listAlarms();
    tierLists = await db.listTierLists();
    kitchenItems = await db.listKitchenItems();
    apiKey = await keys.readGeminiKey();
    await notifications.init();
    await notifications.applyProactive(settings);
    initialized = true;
  }

  Future<String> getApiKey() async {
    if (apiKey.isNotEmpty) return apiKey;
    apiKey = await keys.readGeminiKey();
    return apiKey;
  }
}
