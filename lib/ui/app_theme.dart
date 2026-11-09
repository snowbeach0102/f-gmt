import 'package:flutter/material.dart';

/// 앱 전체에서 쓰는 색. 차분한 톤으로 제한하고 의미마다 색을 하나씩만 쓴다.
///
/// - focus(청록): 집중, 진행, 주요 버튼
/// - rest(호박색): 휴식, 아직 정하지 않은 것
/// - away(붉은 갈색): 확정 이탈
/// - neutral(회색): 제외, 보조 정보
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.card,
    required this.border,
    required this.focus,
    required this.focusSoft,
    required this.rest,
    required this.restSoft,
    required this.away,
    required this.awaySoft,
    required this.neutral,
    required this.neutralSoft,
  });

  final Color card;
  final Color border;
  final Color focus;
  final Color focusSoft;
  final Color rest;
  final Color restSoft;
  final Color away;
  final Color awaySoft;
  final Color neutral;
  final Color neutralSoft;

  /// 노트처럼 따뜻한 오프화이트 바탕.
  static const light = AppColors(
    card: Color(0xFFFFFFFF),
    border: Color(0xFFE4E0D6),
    focus: Color(0xFF0F766E),
    focusSoft: Color(0xFFDDEFEB),
    rest: Color(0xFF94590A),
    restSoft: Color(0xFFF5E9D2),
    away: Color(0xFFA8472F),
    awaySoft: Color(0xFFF6E1DA),
    neutral: Color(0xFF66706D),
    neutralSoft: Color(0xFFECEAE3),
  );

  /// 밤에도 눈이 편하도록 채도를 낮춘 어두운 바탕.
  static const dark = AppColors(
    card: Color(0xFF1A2124),
    border: Color(0xFF2B3639),
    focus: Color(0xFF5CC8B8),
    focusSoft: Color(0xFF1B3F3B),
    rest: Color(0xFFE0B25A),
    restSoft: Color(0xFF3A2F1A),
    away: Color(0xFFE8927C),
    awaySoft: Color(0xFF45261F),
    neutral: Color(0xFF9AA6A3),
    neutralSoft: Color(0xFF263033),
  );

  /// 테마에 색이 등록되지 않은 곳(기본 테마)에서도 밝기에 맞는 색을 돌려준다.
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppColors copyWith({
    Color? card,
    Color? border,
    Color? focus,
    Color? focusSoft,
    Color? rest,
    Color? restSoft,
    Color? away,
    Color? awaySoft,
    Color? neutral,
    Color? neutralSoft,
  }) {
    return AppColors(
      card: card ?? this.card,
      border: border ?? this.border,
      focus: focus ?? this.focus,
      focusSoft: focusSoft ?? this.focusSoft,
      rest: rest ?? this.rest,
      restSoft: restSoft ?? this.restSoft,
      away: away ?? this.away,
      awaySoft: awaySoft ?? this.awaySoft,
      neutral: neutral ?? this.neutral,
      neutralSoft: neutralSoft ?? this.neutralSoft,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      card: Color.lerp(card, other.card, t)!,
      border: Color.lerp(border, other.border, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      focusSoft: Color.lerp(focusSoft, other.focusSoft, t)!,
      rest: Color.lerp(rest, other.rest, t)!,
      restSoft: Color.lerp(restSoft, other.restSoft, t)!,
      away: Color.lerp(away, other.away, t)!,
      awaySoft: Color.lerp(awaySoft, other.awaySoft, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralSoft: Color.lerp(neutralSoft, other.neutralSoft, t)!,
    );
  }
}

/// 라이트·다크 테마. 색과 모양은 이 파일에서만 정한다.
abstract final class AppTheme {
  /// [fontFamily]는 글꼴을 따로 지정해야 하는 곳(화면 그림 생성 등)에서만 쓴다.
  static ThemeData light({String? fontFamily}) =>
      _build(Brightness.light, fontFamily);

  static ThemeData dark({String? fontFamily}) =>
      _build(Brightness.dark, fontFamily);

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0F766E),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDDEFEB),
    onPrimaryContainer: Color(0xFF0A4F49),
    secondary: Color(0xFF5B6B68),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFECE7D8),
    onSecondaryContainer: Color(0xFF3A3626),
    tertiary: Color(0xFF94590A),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFF5E9D2),
    onTertiaryContainer: Color(0xFF4A2E04),
    error: Color(0xFFA8472F),
    onError: Colors.white,
    errorContainer: Color(0xFFF6E1DA),
    onErrorContainer: Color(0xFF5C1F10),
    surface: Color(0xFFF6F5F1),
    onSurface: Color(0xFF1F2A28),
    onSurfaceVariant: Color(0xFF66706D),
    outline: Color(0xFFCFCABD),
    outlineVariant: Color(0xFFE4E0D6),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFF26302E),
    onInverseSurface: Color(0xFFF1F3F1),
    inversePrimary: Color(0xFF5CC8B8),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFFBFAF7),
    surfaceContainer: Color(0xFFF1EFE8),
    surfaceContainerHigh: Color(0xFFECEAE3),
    surfaceContainerHighest: Color(0xFFE6E3DA),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF5CC8B8),
    onPrimary: Color(0xFF04312C),
    primaryContainer: Color(0xFF1B3F3B),
    onPrimaryContainer: Color(0xFFBFEDE6),
    secondary: Color(0xFFA9B8B5),
    onSecondary: Color(0xFF1A2624),
    secondaryContainer: Color(0xFF2B2A22),
    onSecondaryContainer: Color(0xFFE7E0CC),
    tertiary: Color(0xFFE0B25A),
    onTertiary: Color(0xFF3A2600),
    tertiaryContainer: Color(0xFF3A2F1A),
    onTertiaryContainer: Color(0xFFF5E2B8),
    error: Color(0xFFE8927C),
    onError: Color(0xFF45170B),
    errorContainer: Color(0xFF45261F),
    onErrorContainer: Color(0xFFF8D9D0),
    surface: Color(0xFF111618),
    onSurface: Color(0xFFE6ECEA),
    onSurfaceVariant: Color(0xFF9AA6A3),
    outline: Color(0xFF3A4649),
    outlineVariant: Color(0xFF2B3639),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFFE6ECEA),
    onInverseSurface: Color(0xFF1F2A28),
    inversePrimary: Color(0xFF0F766E),
    surfaceContainerLowest: Color(0xFF0D1113),
    surfaceContainerLow: Color(0xFF151B1D),
    surfaceContainer: Color(0xFF1A2124),
    surfaceContainerHigh: Color(0xFF212A2D),
    surfaceContainerHighest: Color(0xFF263033),
  );

  static ThemeData _build(Brightness brightness, String? fontFamily) {
    final isDark = brightness == Brightness.dark;
    final colors = isDark ? AppColors.dark : AppColors.light;
    final scheme = isDark ? _darkScheme : _lightScheme;
    final round14 = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    // 버튼 글자는 테마 글꼴을 자동으로 이어받지 않으므로 같은 글꼴을 직접 넣는다.
    final buttonText = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      fontFamily: fontFamily,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          fontFamily: fontFamily,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: round14,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: round14,
          side: BorderSide(color: scheme.outline),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: round14,
          textStyle: buttonText.copyWith(fontSize: 14),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          fontFamily: fontFamily,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.card,
        modalBackgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          color: scheme.onInverseSurface,
          fontSize: 14,
          fontFamily: fontFamily,
        ),
        shape: round14,
      ),
      // 고른 칸은 청록 바탕으로 칠해 탭 막대·칩과 같은 색 말을 쓴다.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? colors.focusSoft
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? colors.focus
                : scheme.onSurface,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
          textStyle: WidgetStatePropertyAll(
            TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFamily: fontFamily,
            ),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.focusSoft,
        elevation: 0,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.focus
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? colors.focus : scheme.onSurfaceVariant,
            fontFamily: fontFamily,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.neutralSoft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
