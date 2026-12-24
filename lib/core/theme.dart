import 'package:material_ui/material_ui.dart';

class TaskiesTheme {
  final String id;
  final String label;
  final Color background;
  final Color surface;
  final Color seed;
  final Color accent;
  final Color muted;
  final Brightness brightness;
  final List<Color> headerGradient;

  const TaskiesTheme({
    required this.id,
    required this.label,
    required this.background,
    required this.surface,
    required this.seed,
    required this.accent,
    required this.muted,
    required this.brightness,
    required this.headerGradient,
  });

  ColorScheme get colorScheme => ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      ).copyWith(
        surface: surface,
        primary: accent,
        onPrimary: brightness == Brightness.dark ? Colors.black : Colors.white,
      );

  ThemeData get data {
    final scheme = colorScheme;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

const Color kJoshColor = Color(0xFFFF6B6B);
const Color kHopeColor = Color(0xFF5B8CFF);

const List<TaskiesTheme> kTaskiesThemes = [
  TaskiesTheme(
    id: 'ember',
    label: 'Ember',
    background: Color(0xFF16100D),
    surface: Color(0xFF221914),
    seed: Color(0xFFFF7A3D),
    accent: Color(0xFFFF9A62),
    muted: Color(0xFFB9A89C),
    brightness: Brightness.dark,
    headerGradient: [Color(0xFF2A160D), Color(0xFF16100D)],
  ),
  TaskiesTheme(
    id: 'coal',
    label: 'Coal',
    background: Color(0xFF0F1012),
    surface: Color(0xFF1A1C20),
    seed: Color(0xFF9AA3AF),
    accent: Color(0xFFE6E8EC),
    muted: Color(0xFF9CA3AF),
    brightness: Brightness.dark,
    headerGradient: [Color(0xFF1D2026), Color(0xFF0F1012)],
  ),
  TaskiesTheme(
    id: 'midnight',
    label: 'Midnight',
    background: Color(0xFF0B1020),
    surface: Color(0xFF141B33),
    seed: Color(0xFF5B7CFA),
    accent: Color(0xFF8EA2FF),
    muted: Color(0xFF9AA6C8),
    brightness: Brightness.dark,
    headerGradient: [Color(0xFF17224A), Color(0xFF0B1020)],
  ),
  TaskiesTheme(
    id: 'cloud',
    label: 'Cloud',
    background: Color(0xFFF4F6FB),
    surface: Color(0xFFFFFFFF),
    seed: Color(0xFF3B82F6),
    accent: Color(0xFF2563EB),
    muted: Color(0xFF64748B),
    brightness: Brightness.light,
    headerGradient: [Color(0xFFE3ECFF), Color(0xFFF4F6FB)],
  ),
  TaskiesTheme(
    id: 'moss',
    label: 'Moss',
    background: Color(0xFFF2F6EF),
    surface: Color(0xFFFFFFFF),
    seed: Color(0xFF4F9D69),
    accent: Color(0xFF3B8255),
    muted: Color(0xFF5E7263),
    brightness: Brightness.light,
    headerGradient: [Color(0xFFDDEFD9), Color(0xFFF2F6EF)],
  ),
];

TaskiesTheme themeById(String id) =>
    kTaskiesThemes.firstWhere((t) => t.id == id, orElse: () => kTaskiesThemes[1]);
