import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/ui.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../services/app_services.dart';
import '../../state/app_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _pageCount = 6;

  final PageController _pageCtrl = PageController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _countryCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  final TextEditingController _keyCtrl = TextEditingController();

  int _page = 0;
  String _language = 'English';
  String _gender = 'prefer not to say';
  bool _showJosh = true;
  bool _showHope = true;
  String _joshSize = 'medium';
  String _hopeSize = 'medium';
  String _theme = 'coal';
  bool _sounds = true;
  bool _notifAsked = false;
  bool _overlayGranted = false;
  bool _finishing = false;

  @override
  void dispose() {
    _pageCtrl.dispose();
    _nameCtrl.dispose();
    _countryCtrl.dispose();
    _cityCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  void _next() {
    if (_page < _pageCount - 1) {
      _pageCtrl.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    } else {
      _finish();
    }
  }

  void _back() {
    if (_page > 0) {
      _pageCtrl.previousPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final controller = ref.read(appControllerProvider.notifier);
    final key = _keyCtrl.text.trim();
    if (key.isNotEmpty) await controller.setApiKey(key);
    await controller.updateSettings((s) {
      s.name = _nameCtrl.text.trim();
      s.country = _countryCtrl.text.trim();
      s.city = _cityCtrl.text.trim();
      s.language = _language;
      s.gender = _gender;
      s.showJosh = _showJosh;
      s.showHope = _showHope;
      s.joshSize = _joshSize;
      s.hopeSize = _hopeSize;
      s.theme = _theme;
      s.soundsEnabled = _sounds;
      s.onboardingDone = true;
    });
    // If "display over other apps" was granted during onboarding, float right away.
    final s = AppServices.instance.settings;
    if (_overlayGranted && (s.showJosh || s.showHope)) {
      await AppServices.instance.overlay.show(s);
    }
    if (mounted) setState(() => _finishing = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = themeById(_theme);
    return Theme(
      data: theme.data,
      child: Builder(
        builder: (context) {
          final cs = Theme.of(context).colorScheme;
          return Scaffold(
            body: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: theme.headerGradient,
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              'assets/branding/icon_192.png',
                              width: 28,
                              height: 28,
                              errorBuilder: (_, _, _) =>
                                  Icon(Icons.auto_awesome_rounded, color: cs.primary, size: 26),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('Taskies', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                          const Spacer(),
                          Text(
                            '${_page + 1} / $_pageCount',
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView(
                        controller: _pageCtrl,
                        onPageChanged: (i) => setState(() => _page = i),
                        children: [
                          _welcome(context),
                          _aboutYou(context),
                          _companions(context),
                          _look(context),
                          _aiKey(context),
                          _permissions(context),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < _pageCount; i++)
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  width: i == _page ? 22 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: i == _page ? cs.primary : cs.outlineVariant,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              if (_page > 0)
                                TextButton(onPressed: _back, child: const Text('Back'))
                              else
                                const SizedBox.shrink(),
                              const Spacer(),
                              FilledButton.icon(
                                onPressed: _finishing ? null : _next,
                                icon: _finishing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : Icon(
                                        _page == _pageCount - 1
                                            ? Icons.auto_awesome_rounded
                                            : Icons.arrow_forward_rounded,
                                      ),
                                label: Text(
                                  _page == _pageCount - 1 ? 'Start Taskies' : 'Continue',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Pages
  // ---------------------------------------------------------------------------
  Widget _welcome(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Image.asset(
              'assets/branding/icon_192.png',
              width: 108,
              height: 108,
              errorBuilder: (_, _, _) => Icon(Icons.auto_awesome_rounded, size: 96, color: cs.primary),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'Meet Josh & Hope',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.1),
        ),
        const SizedBox(height: 10),
        Text(
          'Two tiny companions who live on your screen, chat with you, remember what matters, and keep your day on track.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.45, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 26),
        const TaskiesCard(
          child: Column(
            children: [
              InfoNote(
                'Floating companions sit on top of other apps. Tap Josh or Hope to open their chat, or drag them to a corner.',
                icon: Icons.picture_in_picture_alt_rounded,
              ),
              SizedBox(height: 14),
              InfoNote(
                'Reminders, alarms, memories, tier lists and a kitchen list — all in one place.',
                icon: Icons.checklist_rounded,
              ),
              SizedBox(height: 14),
              InfoNote(
                'Private by default: your data stays on this phone. You bring your own Gemini API key for AI chat.',
                icon: Icons.lock_outline_rounded,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
    String Function(String)? labelOf,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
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

  Widget _aboutYou(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        const Text('About you', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Josh and Hope use this to greet you and reply naturally.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'What should they call you?', hintText: 'e.g. Emil'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _countryCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Country', hintText: 'e.g. India'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _cityCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'City (optional)', hintText: 'e.g. Mumbai'),
        ),
        const SizedBox(height: 12),
        _dropdown(
          label: 'Language',
          value: _language,
          items: kLanguages,
          onChanged: (v) => setState(() => _language = v),
        ),
        const SizedBox(height: 12),
        _dropdown(
          label: 'Gender (for natural replies)',
          value: _gender,
          items: kGenders,
          onChanged: (v) => setState(() => _gender = v),
        ),
        const SizedBox(height: 18),
        const InfoNote('This stays on your phone and is only shared with Gemini as part of your chat context.'),
      ],
    );
  }

  Widget _companions(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget card(CharacterId character, bool visible, ValueChanged<bool> onToggle, String size, ValueChanged<String> onSize) {
      return TaskiesCard(
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(
          children: [
            Row(
              children: [
                CharacterImage(character: character, width: 54),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(character.displayName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(character.tagline, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                Switch(value: visible, onChanged: onToggle),
              ],
            ),
            const SizedBox(height: 8),
            _dropdown(
              label: 'Size on screen',
              value: size,
              items: kSizes,
              labelOf: _cap,
              onChanged: onSize,
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        const Text('Your companions', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Choose who floats on your screen. You can change this any time.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
        ),
        const SizedBox(height: 18),
        card(CharacterId.josh, _showJosh, (v) => setState(() => _showJosh = v), _joshSize, (v) => setState(() => _joshSize = v)),
        card(CharacterId.hope, _showHope, (v) => setState(() => _showHope = v), _hopeSize, (v) => setState(() => _hopeSize = v)),
        const InfoNote('Josh is calm and practical. Hope is upbeat and full of energy. They share your memories but keep separate chats.'),
      ],
    );
  }

  Widget _look(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        const Text('Pick a vibe', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Five themes. Switch whenever you like.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in kTaskiesThemes)
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => _theme = t.id),
                child: Container(
                  width: 100,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _theme == t.id ? t.accent : t.muted.withValues(alpha: 0.35),
                      width: _theme == t.id ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _swatch(t.background),
                          const SizedBox(width: 4),
                          _swatch(t.seed),
                          const SizedBox(width: 4),
                          _swatch(t.accent),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.label,
                              style: TextStyle(
                                color: t.brightness == Brightness.dark ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (_theme == t.id)
                            Icon(Icons.check_circle_rounded, size: 16, color: t.accent),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TaskiesCard(
          padding: EdgeInsets.zero,
          child: SwitchListTile(
            title: const Text('Alert sounds'),
            subtitle: const Text('Play a sound for reminders and alarms'),
            value: _sounds,
            onChanged: (v) => setState(() => _sounds = v),
          ),
        ),
      ],
    );
  }

  Widget _swatch(Color c) => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.white24)),
      );

  Widget _aiKey(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        const Text('Bring your own AI key', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Chat and smart actions use Google Gemini. Your key is stored in Android secure storage on this phone and is sent only to Google.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _keyCtrl,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Gemini API key', hintText: 'AIza…'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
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
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: const Text('Get a free key at Google AI Studio'),
        ),
        const SizedBox(height: 18),
        const InfoNote(
          'You can skip this and add the key later in Settings → AI provider. Reminders, alarms, tier lists and the kitchen list work without a key.',
        ),
      ],
    );
  }

  Widget _permissions(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      children: [
        const Text('Permissions', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          'Two optional permissions make Taskies fully useful.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
        ),
        const SizedBox(height: 18),
        TaskiesCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.notifications_active_outlined, size: 22),
                  SizedBox(width: 8),
                  Expanded(child: Text('Notifications', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'For reminders, alarms, hydration and eye-rest nudges.',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await AppServices.instance.notifications.requestNotificationsPermission();
                  if (mounted) setState(() => _notifAsked = true);
                },
                icon: Icon(_notifAsked ? Icons.check_rounded : Icons.notifications_none_rounded, size: 18),
                label: Text(_notifAsked ? 'Asked — tap Allow if prompted' : 'Allow notifications'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TaskiesCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.picture_in_picture_alt_rounded, size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Floating companions', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Lets Josh and Hope float on top of other apps. Android opens a settings page where you switch on "Allow display over other apps".',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.35),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final granted = await AppServices.instance.overlay.requestPermission();
                  if (mounted) setState(() => _overlayGranted = granted);
                },
                icon: Icon(_overlayGranted ? Icons.check_rounded : Icons.layers_outlined, size: 18),
                label: Text(_overlayGranted ? 'Floating is allowed' : 'Allow floating companions'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const InfoNote('You can grant or change both permissions later in Settings.'),
      ],
    );
  }
}
