import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../services/app_services.dart';
import '../state/app_controller.dart';

void showSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

const List<String> kMonthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String fmtDay(DateTime d) => '${d.day} ${kMonthNames[d.month - 1]} ${d.year}';

String fmtDateTime(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;
  final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (diff == 0) return 'Today at $hm';
  if (diff == 1) return 'Tomorrow at $hm';
  if (diff == -1) return 'Yesterday at $hm';
  return '${d.day}/${d.month}/${d.year} at $hm';
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8, left: 2, right: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class TaskiesCard extends StatelessWidget {
  const TaskiesCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.35)),
      ),
      child: child,
    );
  }
}

class InfoNote extends StatelessWidget {
  const InfoNote(this.text, {super.key, this.icon = Icons.info_outline_rounded});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 18, color: cs.primary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: cs.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

class CharacterImage extends StatelessWidget {
  const CharacterImage({
    super.key,
    required this.character,
    required this.width,
    this.animated = true,
  });

  final CharacterId character;
  final double width;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final height = width * 480 / 270;
    return Image.asset(
      animated ? character.animAsset : character.spriteAsset,
      width: width,
      height: height,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Image.asset(
        character.spriteAsset,
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => SizedBox(
          width: width,
          height: height,
          child: Icon(Icons.face_rounded, size: width * 0.7),
        ),
      ),
    );
  }
}

/// Asks for overlay permission if needed, then starts the floating characters.
Future<void> startFloating(BuildContext context, WidgetRef ref) async {
  final overlay = AppServices.instance.overlay;
  final settings = ref.read(appControllerProvider).settings;
  if (!settings.showJosh && !settings.showHope) {
    showSnack(context, 'Turn on Josh or Hope first.');
    return;
  }
  var granted = await overlay.isPermissionGranted();
  if (!granted) granted = await overlay.requestPermission();
  if (!granted) {
    if (context.mounted) {
      showSnack(context, 'Allow "display over other apps" to float Josh and Hope.');
    }
    return;
  }
  final ok = await overlay.show(settings);
  if (!context.mounted) return;
  showSnack(
    context,
    ok ? 'Josh & Hope are floating. Tap one to chat.' : 'Could not start the floating overlay.',
  );
}

Future<void> stopFloating(BuildContext context) async {
  await AppServices.instance.overlay.hide();
  if (context.mounted) showSnack(context, 'Floating companions hidden.');
}

Color characterColor(CharacterId c) => c == CharacterId.josh ? kJoshColor : kHopeColor;
