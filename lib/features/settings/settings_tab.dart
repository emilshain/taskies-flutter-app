import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/ui.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../services/app_services.dart';
import '../../services/gemini_service.dart';
import '../../state/app_controller.dart';

class SettingsTab extends ConsumerStatefulWidget {
  const SettingsTab({super.key});

  @override
  ConsumerState<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends ConsumerState<SettingsTab> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _countryCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  final TextEditingController _keyCtrl = TextEditingController();

  bool _profileFilled = false;
  bool _showKey = false;
  bool _testing = false;
  bool _fetchingModels = false;
  List<String> _fetchedModels = [];
  bool _keySaved = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _countryCtrl.dispose();
    _cityCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  void _fillProfile(AppSettings s) {
    if (_profileFilled) return;
    _profileFilled = true;
    _nameCtrl.text = s.name;
    _countryCtrl.text = s.country;
    _cityCtrl.text = s.city;
    _keyCtrl.text = AppServices.instance.apiKey;
  }

  String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  String _pick(String value, List<String> options) =>
      options.contains(value) ? value : options.first;

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
    String Function(String)? labelOf,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$value-${items.length}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, isDense: true),
      items: [
        for (final item in items)
          DropdownMenuItem(
            value: item,
            child: Text(labelOf != null ? labelOf(item) : item, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  Future<void> _saveKey() async {
    await ref.read(appControllerProvider.notifier).setApiKey(_keyCtrl.text);
    if (!mounted) return;
    setState(() => _keySaved = true);
    showSnack(
      context,
      _keyCtrl.text.trim().isEmpty ? 'API key removed' : 'API key saved securely on this phone',
    );
  }

  Future<List<String>?> _loadModels(String key) async {
    try {
      final models = await AppServices.instance.gemini.listModels(key);
      if (mounted) setState(() => _fetchedModels = models);
      return models;
    } on AiException catch (e) {
      if (mounted) showSnack(context, e.message);
      return null;
    } catch (_) {
      if (mounted) showSnack(context, 'Could not reach Gemini. Check your internet connection.');
      return null;
    }
  }

  Future<void> _refreshModels() async {
    final typed = _keyCtrl.text.trim();
    final key = typed.isEmpty ? AppServices.instance.apiKey : typed;
    if (key.isEmpty) {
      showSnack(context, 'Add a Gemini API key first.');
      return;
    }
    setState(() => _fetchingModels = true);
    final models = await _loadModels(key);
    if (!mounted) return;
    setState(() => _fetchingModels = false);
    if (models != null) showSnack(context, 'Found ${models.length} Gemini models.');
  }

  Future<void> _testKey() async {
    final typed = _keyCtrl.text.trim();
    final key = typed.isEmpty ? AppServices.instance.apiKey : typed;
    if (key.isEmpty) {
      showSnack(context, 'Add a Gemini API key first.');
      return;
    }
    setState(() => _testing = true);
    final models = await _loadModels(key);
    if (!mounted) return;
    setState(() => _testing = false);
    if (models != null) {
      showSnack(context, 'Key works — ${models.length} models available.');
    }
  }

  Future<void> _clearChat(String character) async {
    final name = character == 'josh' ? 'Josh' : 'Hope';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Clear saved $name chat?'),
        content: const Text('Saved messages for this character are deleted. Open chats refresh on the next launch.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    await AppServices.instance.db.clearMessages(character);
    if (mounted) showSnack(context, 'Saved $name chat cleared.');
  }

  Widget _stepper(
    BuildContext context, {
    required String label,
    required int value,
    required int min,
    required int max,
    required int step,
    required ValueChanged<int> onChanged,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Less',
            onPressed: value > min ? () => onChanged((value - step).clamp(min, max)) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '$value min',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'More',
            onPressed: value < max ? () => onChanged((value + step).clamp(min, max)) : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final s = state.settings;
    final controller = ref.read(appControllerProvider.notifier);
    _fillProfile(s);
    final cs = Theme.of(context).colorScheme;
    final models = <String>{...kGeminiModels, ..._fetchedModels, s.geminiModel}.toList()..sort();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          const Text('Settings', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          Text(
            'Local-first. Only your chat messages go to Gemini.',
            style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
          ),

          // ---------------------------------------------------------------- About you
          const SectionTitle('About you'),
          TaskiesCard(
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'What should Josh & Hope call you?',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _countryCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Country', hintText: 'e.g. India'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _cityCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'City', hintText: 'e.g. Mumbai'),
                ),
                const SizedBox(height: 10),
                _dropdown(
                  label: 'Language',
                  value: _pick(s.language, kLanguages),
                  items: kLanguages,
                  onChanged: (v) => controller.updateSettings((st) => st.language = v),
                ),
                const SizedBox(height: 10),
                _dropdown(
                  label: 'Gender (for natural replies)',
                  value: _pick(s.gender, kGenders),
                  items: kGenders,
                  onChanged: (v) => controller.updateSettings((st) => st.gender = v),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      await controller.updateSettings((st) {
                        st.name = _nameCtrl.text.trim();
                        st.country = _countryCtrl.text.trim();
                        st.city = _cityCtrl.text.trim();
                      });
                      if (context.mounted) showSnack(context, 'Profile saved');
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Save profile'),
                  ),
                ),
              ],
            ),
          ),

          // --------------------------------------------------------------- Companions
          const SectionTitle('Companions'),
          TaskiesCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Show Josh'),
                  subtitle: const Text('Calm, practical and steady'),
                  value: s.showJosh,
                  onChanged: (v) => controller.updateSettings((st) => st.showJosh = v),
                ),
                SwitchListTile(
                  title: const Text('Show Hope'),
                  subtitle: const Text('Upbeat, warm and full of energy'),
                  value: s.showHope,
                  onChanged: (v) => controller.updateSettings((st) => st.showHope = v),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _dropdown(
                              label: 'Josh size',
                              value: s.joshSize,
                              items: kSizes,
                              labelOf: _cap,
                              onChanged: (v) => controller.updateSettings((st) => st.joshSize = v),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _dropdown(
                              label: 'Hope size',
                              value: s.hopeSize,
                              items: kSizes,
                              labelOf: _cap,
                              onChanged: (v) => controller.updateSettings((st) => st.hopeSize = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => startFloating(context, ref),
                              icon: const Icon(Icons.layers_rounded, size: 18),
                              label: const Text('Float on screen'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => stopFloating(context),
                            child: const Text('Hide'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TaskiesCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: const Text('Do Not Disturb'),
              subtitle: const Text(
                'Pause greetings, hydration and eye-rest nudges. Reminders and alarms still fire.',
              ),
              value: s.dnd,
              onChanged: (v) => controller.updateSettings((st) => st.dnd = v),
            ),
          ),

          // ----------------------------------------------------------- AI provider
          const SectionTitle('AI provider & key'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  key: const ValueKey('provider-gemini'),
                  initialValue: 'gemini',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Provider', isDense: true),
                  items: const [
                    DropdownMenuItem(
                      value: 'gemini',
                      child: Text('Google Gemini (bring your own key)'),
                    ),
                  ],
                  onChanged: (_) {},
                ),
                const SizedBox(height: 10),
                const InfoNote(
                  'A ChatGPT/Codex subscription cannot be used directly from a third-party Android app. Gemini has a free tier. More providers can be added later.',
                  icon: Icons.key_rounded,
                ),
                const SizedBox(height: 12),
                _dropdown(
                  label: 'Model',
                  value: s.geminiModel,
                  items: models,
                  onChanged: (v) => controller.updateSettings((st) => st.geminiModel = v),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _fetchingModels ? null : _refreshModels,
                  icon: _fetchingModels
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Refresh models from my key'),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _keyCtrl,
                  obscureText: !_showKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Gemini API key',
                    hintText: 'AIza…',
                    suffixIcon: IconButton(
                      tooltip: _showKey ? 'Hide key' : 'Show key',
                      onPressed: () => setState(() => _showKey = !_showKey),
                      icon: Icon(
                        _showKey ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  (_keySaved || state.hasApiKey)
                      ? 'A key is saved in Android secure storage.'
                      : 'No key saved yet.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: state.hasApiKey ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton.icon(
                      onPressed: _saveKey,
                      icon: const Icon(Icons.lock_outline_rounded, size: 18),
                      label: const Text('Save key'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _testing ? null : _testKey,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.wifi_tethering_rounded, size: 18),
                      label: const Text('Test key'),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse('https://aistudio.google.com/apikey');
                        try {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        } catch (_) {
                          if (context.mounted) {
                            showSnack(context, 'Open aistudio.google.com/apikey in your browser.');
                          }
                        }
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Get a free key'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // --------------------------------------------------------------- Appearance
          const SectionTitle('Appearance'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in kTaskiesThemes)
                      ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: t.accent, radius: 8),
                        label: Text(t.label),
                        selected: s.theme == t.id,
                        onSelected: (_) => controller.updateSettings((st) => st.theme = t.id),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Alert sounds'),
                  subtitle: const Text('Play a sound for reminders and alarms'),
                  value: s.soundsEnabled,
                  onChanged: (v) => controller.updateSettings((st) => st.soundsEnabled = v),
                ),
              ],
            ),
          ),

          // -------------------------------------------------------------- Reply style
          const SectionTitle('Reply style'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dropdown(
                  label: 'Style',
                  value: _pick(s.voiceStyle, kVoiceStyles),
                  items: kVoiceStyles,
                  labelOf: _cap,
                  onChanged: (v) => controller.updateSettings((st) => st.voiceStyle = v),
                ),
                const SizedBox(height: 10),
                const InfoNote(
                  'Changes how chatty replies are. Spoken replies and live voice calls are a placeholder for Phase 2 — use the mic button in Chat to dictate.',
                  icon: Icons.record_voice_over_outlined,
                ),
              ],
            ),
          ),

          // ------------------------------------------------------------- Proactive
          const SectionTitle('Proactive nudges'),
          TaskiesCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Conversation memory'),
                  subtitle: const Text('Keep the last 60 messages of each chat on this phone'),
                  value: s.conversationMemoryEnabled,
                  onChanged: (v) => controller.updateSettings((st) => st.conversationMemoryEnabled = v),
                ),
                SwitchListTile(
                  title: const Text('Daily greeting'),
                  subtitle: const Text('A once-a-day hello from Hope or Josh'),
                  value: s.dailyGreetingEnabled,
                  onChanged: (v) => controller.updateSettings((st) => st.dailyGreetingEnabled = v),
                ),
                SwitchListTile(
                  title: const Text('Hydration nudge'),
                  subtitle: Text('A water reminder every ${s.hydrationMinutes} minutes'),
                  value: s.hydrationEnabled,
                  onChanged: (v) => controller.updateSettings((st) => st.hydrationEnabled = v),
                ),
                if (s.hydrationEnabled)
                  _stepper(
                    context,
                    label: 'Minutes between water nudges',
                    value: s.hydrationMinutes,
                    min: 10,
                    max: 240,
                    step: 5,
                    onChanged: (v) => controller.updateSettings((st) => st.hydrationMinutes = v),
                  ),
                SwitchListTile(
                  title: const Text('Eye rest (20-20-20)'),
                  subtitle: Text('A break nudge every ${s.eyeRestMinutes} minutes'),
                  value: s.eyeRestEnabled,
                  onChanged: (v) => controller.updateSettings((st) => st.eyeRestEnabled = v),
                ),
                if (s.eyeRestEnabled)
                  _stepper(
                    context,
                    label: 'Minutes between eye-rest nudges',
                    value: s.eyeRestMinutes,
                    min: 5,
                    max: 180,
                    step: 5,
                    onChanged: (v) => controller.updateSettings((st) => st.eyeRestMinutes = v),
                  ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: InfoNote('Do Not Disturb pauses these nudges.'),
                ),
              ],
            ),
          ),

          // ---------------------------------------------------------------- Privacy
          const SectionTitle('Data & privacy'),
          TaskiesCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InfoNote(
                  'Local-only by default: settings, chats (last 60 messages per character), memories, reminders, alarms, tier lists and kitchen items live in a SQLite database on this phone. Only the messages you send go to Google Gemini with your key.',
                  icon: Icons.lock_outline_rounded,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _clearChat('josh'),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                      label: const Text('Clear Josh chat'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _clearChat('hope'),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                      label: const Text('Clear Hope chat'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Taskies 0.1.0 (MVP) · Android 7.0+',
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
