import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'edge_border.dart';
import 'trypto_colors.dart';

abstract final class TryptoFonts {
  static const sans = 'Pretendard';

  /// 제목과 큰 버튼에 쓰는 둥근 글꼴. 로고와 슬로건에는 쓰지 않는다(글꼴 이용 조건).
  static const display = 'TmoneyRoundWind';
}

abstract final class TryptoRadius {
  static const xs = 2.0;
  static const base = 6.0;
  static const sm = 10.0;

  /// 버튼의 기본 반경.
  static const md = 15.0;

  /// 입력칸.
  static const lg = 17.0;

  /// 카드.
  static const xl = 24.0;

  /// 창과 바텀시트 상단.
  static const xxl = 26.0;
}

/// §8.3.2 — Tailwind 4px 단위 스케일.
abstract final class TryptoSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;

  /// 모바일 좌우 패딩. 웹의 `max-w-6xl` 제약은 버리고 이것만 유지한다.
  static const screen = 16.0;
}

/// §8.4 — 웹 애니메이션 상수.
abstract final class TryptoMotion {
  static const enterCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const enter = Duration(milliseconds: 500);
  static const enterStagger = Duration(milliseconds: 80);
  static const dialog = Duration(milliseconds: 200);
  static const sheet = Duration(milliseconds: 300);
  static const colorTransition = Duration(milliseconds: 150);

  /// 가격 플래시. 페이드 없이 켜고 끈다 (§3.3.3).
  static const priceFlash = Duration(milliseconds: 100);
}

/// 숫자는 어디서나 자릿수를 맞춘다. 본문 글꼴 하나로 글자와 숫자를 함께 쓴다.
const _sansFeatures = [
  FontFeature('cv02'),
  FontFeature('cv03'),
  FontFeature('cv04'),
  FontFeature('cv11'),
  FontFeature.tabularFigures(),
];

TextStyle _sans(
  double size,
  double height,
  FontWeight weight, {
  double tracking = -0.005,
}) {
  return TextStyle(
    fontFamily: TryptoFonts.sans,
    fontSize: size,
    height: height,
    fontWeight: weight,
    letterSpacing: size * tracking,
    fontFeatures: _sansFeatures,
  );
}

TextStyle _display(double size, double height) => TextStyle(
  fontFamily: TryptoFonts.display,
  // 제목 글꼴에는 빼기 기호(−)가 없다. 기기 글꼴 대신 본문 글꼴에서 가져온다.
  fontFamilyFallback: const [TryptoFonts.sans],
  fontSize: size,
  height: height,
  fontWeight: FontWeight.w800,
  letterSpacing: size * -0.02,
);

final _textTheme = TextTheme(
  displaySmall: _display(34, 1.2),
  headlineMedium: _display(28, 1.2),
  headlineSmall: _display(23, 1.35),
  titleLarge: _display(19, 1.4),
  titleMedium: _sans(16, 1.5, FontWeight.w700),
  bodyLarge: _sans(16, 1.5, FontWeight.w400),
  bodyMedium: _sans(14, 1.45, FontWeight.w400),
  labelLarge: _sans(14, 1.45, FontWeight.w600),
  bodySmall: _sans(13, 1.4, FontWeight.w600),
  labelMedium: _sans(12, 1.3333, FontWeight.w500),
  labelSmall: _sans(11, 1.36, FontWeight.w400),
);

/// TextTheme 슬롯에 없는 커스텀 스타일.
abstract final class TryptoText {
  /// 초소형 배지.
  static const micro = TextStyle(
    fontFamily: TryptoFonts.sans,
    fontSize: 10,
    height: 1.4,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.05,
    fontFeatures: _sansFeatures,
  );

  /// 코인 심볼.
  static const symbol = TextStyle(
    fontFamily: TryptoFonts.sans,
    fontSize: 13,
    height: 1.4,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    fontFeatures: _sansFeatures,
  );

  /// 모든 수치 표시.
  static TextStyle numeric({
    double size = 14,
    FontWeight weight = FontWeight.w600,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: TryptoFonts.sans,
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: _sansFeatures,
      letterSpacing: 0,
    );
  }
}

/// 꺼진 버튼의 진하기.
const _disabledOpacity = 0.42;

/// 누르면 두께가 줄어 눌린 것처럼 보인다.
const _edgeWidth = 4.0;
const _pressedEdgeWidth = 2.0;

/// 버튼 변형. 기본(청록)과 외곽선은 테마가 입히고, 나머지는 여기서 골라 `style` 에 준다.
abstract final class TryptoButtons {
  static ButtonStyle secondary(BuildContext context) {
    final colors = context.tryptoColors;
    return _flat(
      background: colors.primarySoft,
      foreground: colors.onPrimarySoft,
    );
  }

  static ButtonStyle destructive(BuildContext context) {
    final colors = context.tryptoColors;
    return _raised(
      background: colors.destructive,
      foreground: colors.onDestructive,
      edge: colors.destructiveEdge,
    );
  }

  static ButtonStyle highlight(BuildContext context) {
    final colors = context.tryptoColors;
    return _raised(
      background: colors.highlight,
      foreground: colors.onHighlight,
      edge: colors.highlightEdge,
    );
  }

  /// 화면 아래에 크게 놓는 버튼의 크기. 색은 버튼 변형이 정한다.
  static ButtonStyle large(ButtonStyle? base, {double height = 56}) =>
      (base ?? const ButtonStyle()).copyWith(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        textStyle: WidgetStatePropertyAll(_display(19, 1.25)),
      );

  static ButtonStyle link(BuildContext context) => TextButton.styleFrom(
    foregroundColor: context.tryptoColors.link,
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    textStyle: _sans(14, 1.45, FontWeight.w700),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// 아래쪽 두께가 있는 버튼.
  static ButtonStyle _raised({
    required Color background,
    required Color foreground,
    required Color edge,
    BorderSide side = BorderSide.none,
  }) {
    return FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: background.withValues(alpha: _disabledOpacity),
      disabledForegroundColor: foreground.withValues(alpha: _disabledOpacity),
      elevation: 0,
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 3),
      iconSize: 16,
      textStyle: _display(16, 1.25),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ).copyWith(
      shape: WidgetStateProperty.resolveWith((states) {
        final disabled = states.contains(WidgetState.disabled);
        return EdgeBorder(
          radius: TryptoRadius.md,
          edgeColor: disabled ? edge.withValues(alpha: _disabledOpacity) : edge,
          edgeWidth: states.contains(WidgetState.pressed)
              ? _pressedEdgeWidth
              : _edgeWidth,
        );
      }),
      // 모양에만 테두리를 주면 버튼의 기본 테두리가 덮어쓴다.
      side: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.disabled) && side != BorderSide.none
            ? side.copyWith(
                color: side.color.withValues(alpha: _disabledOpacity),
              )
            : side,
      ),
    );
  }

  static ButtonStyle _flat({
    required Color background,
    required Color foreground,
  }) {
    return FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: background.withValues(alpha: _disabledOpacity),
      disabledForegroundColor: foreground.withValues(alpha: _disabledOpacity),
      elevation: 0,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      iconSize: 16,
      textStyle: _sans(14, 1.45, FontWeight.w700),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(TryptoRadius.md)),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

ColorScheme _schemeOf(TryptoColors colors) => ColorScheme(
  brightness: colors.brightness,
  primary: colors.primary,
  onPrimary: colors.onPrimary,
  secondary: colors.muted,
  onSecondary: colors.foreground,
  error: colors.negative,
  onError: colors.card,
  surface: colors.card,
  onSurface: colors.foreground,
  surfaceContainerLowest: colors.card,
  surfaceContainerLow: colors.background,
  surfaceContainer: colors.muted,
  surfaceContainerHigh: colors.muted,
  surfaceContainerHighest: colors.muted,
  onSurfaceVariant: colors.mutedForeground,
  outline: colors.border,
  outlineVariant: colors.border,
);

/// 모든 화면 뒤에 번지는 바탕을 깐다. 화면마다 깔지 않고 화면 전환 단계에서 한 번에 입힌다 —
/// Scaffold 를 투명하게 두고 바탕을 앱 맨 뒤에 하나만 깔면, 화면이 넘어갈 때 이전 화면이 비친다.
class _PageBackgroundTransitionsBuilder extends PageTransitionsBuilder {
  const _PageBackgroundTransitionsBuilder(this.background, this.inner);

  final Gradient background;
  final PageTransitionsBuilder inner;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return inner.buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      DecoratedBox(
        decoration: BoxDecoration(gradient: background),
        child: child,
      ),
    );
  }
}

/// 상태 표시줄 글자가 바탕과 반대 밝기가 되게 한다. 앱바가 투명해서 플러터가 알아서 정하지 못한다.
SystemUiOverlayStyle systemBarsOf(Brightness brightness) =>
    (brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(statusBarColor: Colors.transparent);

ThemeData buildTryptoTheme([Brightness brightness = Brightness.light]) {
  final colors = brightness == Brightness.dark
      ? TryptoColors.dark
      : TryptoColors.light;

  OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
    borderRadius: const BorderRadius.all(Radius.circular(TryptoRadius.lg)),
    borderSide: BorderSide(color: color),
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: _schemeOf(colors),
    fontFamily: TryptoFonts.sans,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: colors.background,
    focusColor: colors.accent,
    highlightColor: colors.link.withValues(alpha: 0.04),
    splashColor: colors.link.withValues(alpha: 0.06),
    extensions: [colors],
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final entry in const PageTransitionsTheme().builders.entries)
          entry.key: _PageBackgroundTransitionsBuilder(
            colors.page,
            entry.value,
          ),
      },
    ),
    iconTheme: IconThemeData(size: 16, color: colors.mutedForeground),
    appBarTheme: AppBarThemeData(
      toolbarHeight: 56,
      backgroundColor: Colors.transparent,
      foregroundColor: colors.foreground,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: systemBarsOf(brightness),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: TryptoSpacing.screen,
      actionsPadding: const EdgeInsets.only(right: 14),
      titleTextStyle: _display(20, 1.3).copyWith(color: colors.foreground),
      iconTheme: IconThemeData(size: 22, color: colors.link),
      actionsIconTheme: IconThemeData(size: 20, color: colors.mutedForeground),
    ),
    cardTheme: CardThemeData(
      color: colors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: EdgeBorder(
        radius: TryptoRadius.xl,
        edgeColor: colors.cardEdge,
        edgeWidth: 3,
        side: BorderSide(color: colors.border),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colors.divider,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: TryptoButtons._raised(
        background: colors.primary,
        foreground: colors.onPrimary,
        edge: colors.primaryEdge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: TryptoButtons._raised(
        background: colors.card,
        foreground: colors.link,
        edge: colors.cardEdge,
        side: BorderSide(color: colors.outlineBorder, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.mutedForeground,
        disabledForegroundColor: colors.mutedForeground.withValues(
          alpha: _disabledOpacity,
        ),
        backgroundColor: Colors.transparent,
        minimumSize: const Size(0, 42),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        iconSize: 16,
        textStyle: _sans(15, 1.4, FontWeight.w700),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(TryptoRadius.md)),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.muted,
      isDense: true,
      constraints: const BoxConstraints(minHeight: 46),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      hintStyle: _sans(
        15,
        1.5,
        FontWeight.w400,
      ).copyWith(color: colors.subtleForeground),
      enabledBorder: inputBorder(colors.input),
      focusedBorder: inputBorder(colors.link),
      errorBorder: inputBorder(colors.negative),
      focusedErrorBorder: inputBorder(colors.negative),
      disabledBorder: inputBorder(colors.input.withValues(alpha: 0.5)),
    ),
    tabBarTheme: TabBarThemeData(
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: colors.link, width: 2),
      ),
      labelColor: colors.link,
      unselectedLabelColor: colors.mutedForeground,
      labelStyle: _sans(15, 1.4, FontWeight.w700),
      unselectedLabelStyle: _sans(15, 1.4, FontWeight.w600),
      dividerColor: colors.divider,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.popover,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: colors.popover,
      modalBarrierColor: colors.overlay,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: true,
      dragHandleColor: colors.outlineBorder,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TryptoRadius.xxl),
        ),
        side: BorderSide(color: colors.popoverBorder),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.popover,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      barrierColor: colors.overlay,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: TryptoSpacing.screen,
        vertical: TryptoSpacing.xxl,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(TryptoRadius.xxl)),
        side: BorderSide(color: colors.popoverBorder),
      ),
      titleTextStyle: _sans(
        20,
        1.35,
        FontWeight.w700,
        tracking: -0.02,
      ).copyWith(color: colors.foreground),
      contentTextStyle: _sans(
        15,
        1.6,
        FontWeight.w500,
      ).copyWith(color: colors.mutedForeground),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.foreground,
      actionTextColor: colors.card,
      elevation: 0,
      insetPadding: const EdgeInsets.all(TryptoSpacing.screen),
      contentTextStyle: _sans(
        14,
        1.45,
        FontWeight.w600,
      ).copyWith(color: colors.card),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(TryptoRadius.md)),
      ),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 8,
      activeTrackColor: colors.primary,
      inactiveTrackColor: colors.input,
      thumbColor: Colors.white,
      overlayColor: colors.primary.withValues(alpha: 0.14),
      thumbShape: _RingThumbShape(colors.primary),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      trackShape: const RoundedRectSliderTrackShape(),
      showValueIndicator: ShowValueIndicator.never,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.primary
            : colors.switchOff,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackOutlineWidth: const WidgetStatePropertyAll(0),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.muted,
      selectedColor: colors.accent,
      side: BorderSide(color: colors.border),
      labelStyle: _sans(
        13,
        1.3333,
        FontWeight.w600,
      ).copyWith(color: colors.foreground),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      showCheckmark: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: colors.muted,
      circularTrackColor: Colors.transparent,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
      thumbColor: WidgetStatePropertyAll(colors.scrollbarThumb),
      thumbVisibility: const WidgetStatePropertyAll(false),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.link,
      selectionColor: colors.link.withValues(alpha: 0.2),
      selectionHandleColor: colors.link,
    ),
  );

  // ThemeData(fontFamily:) 는 TextTheme 전 슬롯의 패밀리를 덮어쓴다. 제목 글꼴을 지키려면
  // textTheme 은 생성자 밖에서 얹어야 한다.
  return base.copyWith(
    textTheme: base.textTheme
        .merge(_textTheme)
        .apply(bodyColor: colors.foreground, displayColor: colors.foreground),
  );
}

/// 슬라이더 손잡이. 흰 원에 청록 테두리를 두른다.
class _RingThumbShape extends SliderComponentShape {
  const _RingThumbShape(this.ring);

  final Color ring;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(20, 20);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(center, 10, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      9,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }
}
