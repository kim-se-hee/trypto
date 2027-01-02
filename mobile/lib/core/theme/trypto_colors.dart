import 'package:flutter/material.dart';

/// 앱 색의 단일 출처. 웹(`frontend/src/index.css`)과 같은 값을 라이트·다크 두 벌로 갖는다.
///
/// 이름이 같은 짝이라 화면은 `context.tryptoColors` 만 쓰면 두 모드가 함께 맞는다.
/// `Edge` 는 버튼·카드 아래쪽의 두께, `Soft` 는 옅은 바탕이다.
@immutable
class TryptoColors extends ThemeExtension<TryptoColors> {
  const TryptoColors({
    required this.brightness,
    required this.background,
    required this.foreground,
    required this.card,
    required this.cardEdge,
    required this.popover,
    required this.popoverBorder,
    required this.primary,
    required this.onPrimary,
    required this.primaryEdge,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.muted,
    required this.mutedForeground,
    required this.subtleForeground,
    required this.accent,
    required this.link,
    required this.destructive,
    required this.onDestructive,
    required this.destructiveEdge,
    required this.highlight,
    required this.onHighlight,
    required this.highlightEdge,
    required this.highlightSoft,
    required this.highlightBorder,
    required this.marker,
    required this.coinBlue,
    required this.onCoinBlue,
    required this.coinBlueEdge,
    required this.coinPink,
    required this.onCoinPink,
    required this.coinPinkEdge,
    required this.border,
    required this.divider,
    required this.outlineBorder,
    required this.input,
    required this.segment,
    required this.segmentEdge,
    required this.brand,
    required this.onBrand,
    required this.brandEdge,
    required this.switchOff,
    required this.switchOffEdge,
    required this.switchMuted,
    required this.switchMutedEdge,
    required this.lineActual,
    required this.lineFollowed,
    required this.positive,
    required this.positiveSoft,
    required this.negative,
    required this.negativeSoft,
    required this.warning,
    required this.warningSoft,
    required this.flashNeutral,
    required this.scrollbarThumb,
    required this.overlay,
    required this.page,
  });

  static const light = TryptoColors(
    brightness: Brightness.light,
    background: Color(0xFFEAF1FF),
    foreground: Color(0xFF2A1259),
    card: Color(0xFFFFFFFF),
    cardEdge: Color(0xFFD3C6EC),
    popover: Color(0xFFFFFFFF),
    popoverBorder: Color(0x00FFFFFF),
    primary: Color(0xFF2BCBD2),
    onPrimary: Color(0xFF1C0B42),
    primaryEdge: Color(0xFF129CA3),
    primarySoft: Color(0xFFDCF8F8),
    onPrimarySoft: Color(0xFF08767D),
    muted: Color(0xFFF2EDFB),
    mutedForeground: Color(0xFF665694),
    subtleForeground: Color(0xFF6F609C),
    accent: Color(0xFFEFE8FF),
    link: Color(0xFF6A3BD0),
    destructive: Color(0xFFC9283F),
    onDestructive: Color(0xFFFFFFFF),
    destructiveEdge: Color(0xFF96182C),
    highlight: Color(0xFFFFCB38),
    onHighlight: Color(0xFF3A2200),
    highlightEdge: Color(0xFFDD9E0F),
    highlightSoft: Color(0xFFFFF5D6),
    highlightBorder: Color(0xFFFBDD8A),
    marker: Color(0xFFFFCB38),
    coinBlue: Color(0xFF4C8DF0),
    onCoinBlue: Color(0xFFFFFFFF),
    coinBlueEdge: Color(0xFF2E65BC),
    coinPink: Color(0xFFF78DBC),
    onCoinPink: Color(0xFF3D0A24),
    coinPinkEdge: Color(0xFFD3618F),
    border: Color(0xFFE3DAF5),
    divider: Color(0xFFEEE8F8),
    outlineBorder: Color(0xFFD5C4FB),
    input: Color(0xFFE0D6F2),
    segment: Color(0xFFFFFFFF),
    segmentEdge: Color(0xFFD3C6EC),
    brand: Color(0xFF7A4BE0),
    onBrand: Color(0xFFFFFFFF),
    brandEdge: Color(0xFF5930B4),
    switchOff: Color(0xFFB9ACD8),
    switchOffEdge: Color(0xFFA192C6),
    switchMuted: Color(0xFF6F609C),
    switchMutedEdge: Color(0xFF57497F),
    lineActual: Color(0xFF7A4BE0),
    lineFollowed: Color(0xFF129CA3),
    positive: Color(0xFF0A7A43),
    positiveSoft: Color(0xFFDDF6E8),
    negative: Color(0xFFC9283F),
    negativeSoft: Color(0xFFFFE8EB),
    warning: Color(0xFF8A5A00),
    warningSoft: Color(0xFFFFF5D6),
    flashNeutral: Color(0x66665694),
    scrollbarThumb: Color(0xFFD3C6EC),
    overlay: Color(0x752A1259),
    page: LinearGradient(
      begin: Alignment(-0.5, -1),
      end: Alignment(0.5, 1),
      colors: [Color(0xFFDDF8FB), Color(0xFFEAF1FF), Color(0xFFF2EBFF)],
      stops: [0, 0.48, 1],
    ),
  );

  static const dark = TryptoColors(
    brightness: Brightness.dark,
    background: Color(0xFF150D36),
    foreground: Color(0xFFF6F1FF),
    card: Color(0xFF231948),
    cardEdge: Color(0xFF150D33),
    popover: Color(0xFF2A1E57),
    popoverBorder: Color(0xFF4A3A85),
    primary: Color(0xFF2FD3DA),
    onPrimary: Color(0xFF12082E),
    primaryEdge: Color(0xFF1495A0),
    primarySoft: Color(0xFF14394F),
    onPrimarySoft: Color(0xFF5BE3E8),
    muted: Color(0xFF18103A),
    mutedForeground: Color(0xFFC0B3E2),
    subtleForeground: Color(0xFFAFA1D6),
    accent: Color(0xFF38286F),
    link: Color(0xFFC6ADFF),
    destructive: Color(0xFFC9283F),
    onDestructive: Color(0xFFFFFFFF),
    destructiveEdge: Color(0xFF96182C),
    highlight: Color(0xFFFFCB38),
    onHighlight: Color(0xFF3A2200),
    highlightEdge: Color(0xFFC98F10),
    highlightSoft: Color(0xFF42305F),
    highlightBorder: Color(0xFF8A6B3C),
    marker: Color(0xFF6B4F9A),
    coinBlue: Color(0xFF4C8DF0),
    onCoinBlue: Color(0xFF071833),
    coinBlueEdge: Color(0xFF2E65BC),
    coinPink: Color(0xFFE573A9),
    onCoinPink: Color(0xFF2B0518),
    coinPinkEdge: Color(0xFFA8447A),
    border: Color(0xFF3B2E6C),
    divider: Color(0xFF33285F),
    outlineBorder: Color(0xFF523E98),
    input: Color(0xFF3A2D69),
    segment: Color(0xFF38286F),
    segmentEdge: Color(0xFF523E98),
    brand: Color(0xFF8056E6),
    onBrand: Color(0xFFFFFFFF),
    brandEdge: Color(0xFF5B36B8),
    switchOff: Color(0xFF5A4A93),
    switchOffEdge: Color(0xFF45377A),
    switchMuted: Color(0xFF9C8DCB),
    switchMutedEdge: Color(0xFF7F6FB0),
    lineActual: Color(0xFFA681FF),
    lineFollowed: Color(0xFF2FD3DA),
    positive: Color(0xFF46DA92),
    positiveSoft: Color(0xFF17413F),
    negative: Color(0xFFFF8091),
    negativeSoft: Color(0xFF4B2144),
    warning: Color(0xFFFFCB38),
    warningSoft: Color(0xFF42305F),
    flashNeutral: Color(0x66C0B3E2),
    scrollbarThumb: Color(0xFF45377A),
    overlay: Color(0xB8080418),
    page: LinearGradient(
      begin: Alignment(-0.26, -1),
      end: Alignment(0.26, 1),
      colors: [Color(0xFF130A30), Color(0xFF1A1145), Color(0xFF0E2142)],
      stops: [0, 0.5, 1],
    ),
  );

  final Brightness brightness;
  final Color background;
  final Color foreground;
  final Color card;

  /// 카드 아래쪽 두께.
  final Color cardEdge;

  /// 창과 바텀시트 바탕.
  final Color popover;
  final Color popoverBorder;

  /// 청록. 주요 버튼과 매수에 칠한다. 글자색으로 쓰면 라이트에서 안 읽힌다 — 글자는 [link] 다.
  final Color primary;
  final Color onPrimary;
  final Color primaryEdge;
  final Color primarySoft;
  final Color onPrimarySoft;

  /// 입력칸과 전환 단추의 바탕.
  final Color muted;
  final Color mutedForeground;
  final Color subtleForeground;

  /// 고른 항목의 옅은 바탕. 글자는 [link].
  final Color accent;

  /// 보라 글자. 링크와 고른 항목에 쓴다.
  final Color link;

  /// 매도와 위험한 동작에 칠하는 빨강. 글자색으로는 [negative] 를 쓴다.
  final Color destructive;
  final Color onDestructive;
  final Color destructiveEdge;
  final Color highlight;
  final Color onHighlight;
  final Color highlightEdge;

  /// 긴급 자금 카드의 옅은 노랑 바탕과 테두리.
  final Color highlightSoft;
  final Color highlightBorder;

  /// 제목 속 금액에 긋는 형광펜.
  final Color marker;

  /// 코인 아이콘에만 쓰는 파랑과 분홍.
  final Color coinBlue;
  final Color onCoinBlue;
  final Color coinBlueEdge;
  final Color coinPink;
  final Color onCoinPink;
  final Color coinPinkEdge;
  final Color border;
  final Color divider;
  final Color outlineBorder;
  final Color input;

  /// 전환 단추에서 고른 칸.
  final Color segment;
  final Color segmentEdge;

  /// 보라로 칠하는 칸(거래소 전환).
  final Color brand;
  final Color onBrand;
  final Color brandEdge;
  final Color switchOff;
  final Color switchOffEdge;

  /// 나란히 놓인 다른 스위치와 성격이 다른 스위치를 켰을 때의 색.
  final Color switchMuted;
  final Color switchMutedEdge;

  /// 복기 그래프의 실제 자산 선과 원칙을 지켰을 때의 선.
  final Color lineActual;
  final Color lineFollowed;

  /// 상승은 초록, 하락은 빨강이다. 한국 관행(빨강 상승·파랑 하락)이 아니라 국제 관행을 따른다.
  final Color positive;
  final Color positiveSoft;
  final Color negative;
  final Color negativeSoft;

  /// 대기·경고 글자.
  final Color warning;
  final Color warningSoft;
  final Color flashNeutral;
  final Color scrollbarThumb;
  final Color overlay;

  /// 화면 전체에 까는 바탕. 단색이 필요하면 [background] 를 쓴다.
  final LinearGradient page;

  @override
  TryptoColors copyWith() => this;

  /// 모드 전환은 즉시 바뀐다(`themeAnimationDuration` 이 0 이다). 중간색을 만들 일이 없다.
  @override
  TryptoColors lerp(ThemeExtension<TryptoColors>? other, double t) =>
      other is TryptoColors && t >= 0.5 ? other : this;
}

extension TryptoColorsX on BuildContext {
  TryptoColors get tryptoColors =>
      Theme.of(this).extension<TryptoColors>() ?? TryptoColors.light;

  /// 손익·등락 글자색. 양수는 상승색, 음수는 하락색, **0 은 색을 입히지 않는다**
  /// (§5.1.3, §6.2.4 — 웹이 0 을 기본색·무부호로 그린다).
  Color profitColor(num value, {Color? neutral}) {
    if (value > 0) return tryptoColors.positive;
    if (value < 0) return tryptoColors.negative;
    return neutral ?? Theme.of(this).colorScheme.onSurface;
  }
}
