import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../models/candle.dart';
import '../../models/enums.dart';
import 'candle_scale.dart';
import 'chart_ticks.dart';

/// 페인터가 쓰는 색·서체. `BuildContext` 는 페인트 시점에 없다.
@immutable
class CandleChartTheme {
  const CandleChartTheme({
    required this.positive,
    required this.negative,
    required this.grid,
    required this.label,
    required this.crosshair,
    required this.lastLine,
    required this.lastTag,
    required this.onLastTag,
    required this.baseCurrency,
  });

  factory CandleChartTheme.of(BuildContext context, String baseCurrency) {
    final colors = context.tryptoColors;
    return CandleChartTheme(
      positive: colors.positive,
      negative: colors.negative,
      grid: colors.divider,
      label: colors.subtleForeground,
      crosshair: colors.foreground,
      lastLine: colors.link,
      lastTag: colors.brand,
      onLastTag: colors.onBrand,
      baseCurrency: baseCurrency,
    );
  }

  final Color positive;
  final Color negative;
  final Color grid;
  final Color label;
  final Color crosshair;

  /// 현재가 점선과 오른쪽 이름표.
  final Color lastLine;
  final Color lastTag;
  final Color onLastTag;
  final String baseCurrency;

  @override
  bool operator ==(Object other) =>
      other is CandleChartTheme &&
      other.positive == positive &&
      other.negative == negative &&
      other.grid == grid &&
      other.label == label &&
      other.crosshair == crosshair &&
      other.lastLine == lastLine &&
      other.lastTag == lastTag &&
      other.onLastTag == onLastTag &&
      other.baseCurrency == baseCurrency;

  @override
  int get hashCode =>
      Object.hash(
        positive,
        negative,
        grid,
        label,
        crosshair,
        lastLine,
        lastTag,
        onLastTag,
        baseCurrency,
      );
}

/// 눈금 사이 최소 간격(px).
const double _kPriceTickGap = 58;
const double _kTimeTickGap = 56;

/// 현재가 이름표에서 이만큼 안에 있는 가격 글자는 겹친다.
const double _kTagClearance = 19;

/// 캔들·격자·축. 크로스헤어는 별개 레이어다 — 손가락이 움직여도 이 레이어는 다시 칠하지
/// 않는다.
class CandlePainter extends CustomPainter {
  const CandlePainter({
    required this.server,
    required this.visible,
    required this.startIndex,
    required this.endIndex,
    required this.liveVisible,
    required this.revision,
    required this.interval,
    required this.theme,
  });

  /// 서버 캔들 배열의 **참조**. 재조회로 교체되면 다시 칠한다.
  final List<Candle> server;
  final List<Candle> visible;
  final int startIndex;
  final int endIndex;

  /// 실시간 값이 반영된 봉이 표시 구간 안에 있는가.
  final bool liveVisible;
  final int revision;
  final CandleInterval interval;
  final CandleChartTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    if (visible.isEmpty) return;
    final scale = CandleScale.of(size, kChartPadding, visible);

    _paintGrid(canvas, size, scale);
    _paintCandles(canvas, scale);
    _paintTimeAxis(canvas, size, scale);
  }

  void _paintGrid(Canvas canvas, Size size, CandleScale scale) {
    final line = Paint()
      ..color = theme.grid
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final right = size.width - kChartPadding.right;

    for (final price in _ticksOf(scale)) {
      final y = scale.getY(price);
      _dashedLine(
        canvas,
        Offset(kChartPadding.left, y),
        Offset(right, y),
        line,
        dash: 1,
        gap: 7,
      );
    }
  }

  void _paintCandles(Canvas canvas, CandleScale scale) {
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kCandleStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint();

    for (var i = 0; i < visible.length; i++) {
      final candle = visible[i];
      final color = candle.close >= candle.open ? theme.positive : theme.negative;
      outline.color = color;
      fill.color = color;

      final x = scale.getX(i);
      canvas.drawLine(
        Offset(x, scale.getY(candle.high)),
        Offset(x, scale.getY(candle.low)),
        outline,
      );

      final openY = scale.getY(candle.open);
      final closeY = scale.getY(candle.close);
      final top = math.min(openY, closeY);
      final body = Rect.fromLTWH(
        x - scale.candleWidth / 2,
        top,
        scale.candleWidth,
        (closeY - openY).abs(),
      );
      // 시가와 종가가 같아도 윤곽선이 한 줄로 남는다.
      canvas
        ..drawRect(body, fill)
        ..drawRect(body, outline);
    }
  }

  void _paintTimeAxis(Canvas canvas, Size size, CandleScale scale) {
    final ticks = timeTicks(
      [for (final candle in visible) candle.time],
      interval,
      (_kTimeTickGap / scale.slotWidth).ceil(),
    );

    for (final tick in ticks) {
      final label = _text(tick.label, theme.label);
      final x = (scale.getX(tick.index) - label.width / 2).clamp(
        0.0,
        size.width - label.width,
      );
      label.paint(canvas, Offset(x, size.height - label.height));
    }
  }

  @override
  bool shouldRepaint(CandlePainter old) {
    if (!identical(old.server, server) ||
        old.startIndex != startIndex ||
        old.endIndex != endIndex ||
        old.interval != interval ||
        old.liveVisible != liveVisible ||
        old.theme != theme) {
      return true;
    }
    // 실시간 봉이 표시 구간 밖이면 값이 바뀌어도 그림이 같다. y 스케일도 보이는 구간만으로
    // 정해지므로 결과가 동일하다 — 초당 수백 틱에서 repaint 가 0이 된다.
    if (!liveVisible) return false;
    return old.revision != revision;
  }
}

/// 크로스헤어. 캔들 레이어와 분리되어 있어 틱이 와도(값이 바뀌어도) 손가락이 없으면 아예
/// 칠하지 않는다.
class CrosshairPainter extends CustomPainter {
  const CrosshairPainter({
    required this.visible,
    required this.index,
    required this.revision,
    required this.theme,
  });

  final List<Candle> visible;

  /// 표시 구간 안의 인덱스. null 이면 아무것도 그리지 않는다.
  final int? index;
  final int revision;
  final CandleChartTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final i = index;
    if (i == null || i < 0 || i >= visible.length) return;

    final scale = CandleScale.of(size, kChartPadding, visible);
    final candle = visible[i];
    final x = scale.getX(i);
    final y = scale.getY(candle.close);

    final vertical = Paint()
      ..color = theme.crosshair.withValues(alpha: 0.24)
      ..strokeWidth = 1;
    final horizontal = Paint()
      ..color = theme.crosshair.withValues(alpha: 0.16)
      ..strokeWidth = 1;

    _dashedLine(
      canvas,
      Offset(x, kChartPadding.top),
      Offset(x, size.height - kChartPadding.bottom),
      vertical,
      dash: 4,
      gap: 4,
    );
    _dashedLine(
      canvas,
      Offset(kChartPadding.left, y),
      Offset(size.width - kChartPadding.right, y),
      horizontal,
      dash: 4,
      gap: 4,
    );
  }

  @override
  bool shouldRepaint(CrosshairPainter old) {
    if (old.index != index || old.theme != theme) return true;
    if (index == null) return false;
    return old.revision != revision || old.visible.length != visible.length;
  }
}

List<double> _ticksOf(CandleScale scale) => priceTicks(
  scale.paddedMin,
  scale.paddedMax,
  math.max(2, scale.plotHeight ~/ _kPriceTickGap),
);

/// 오른쪽 가격 글자와 현재가 이름표. 캔들 레이어와 나눠 둔다 — 과거로 밀어 둔 동안에도
/// 현재가는 계속 움직이는데, 그때마다 봉을 전부 다시 칠할 이유가 없다.
class PriceAxisPainter extends CustomPainter {
  const PriceAxisPainter({
    required this.price,
    required this.scale,
    required this.theme,
  });

  /// 현재가.
  final double price;
  final CandleScale scale;
  final CandleChartTheme theme;

  /// 현재가가 보이는 가격 범위를 벗어났으면 null 이고 이름표를 그리지 않는다.
  double? get lastY => price >= scale.paddedMin && price <= scale.paddedMax
      ? scale.getY(price)
      : null;

  @override
  void paint(Canvas canvas, Size size) {
    final y = lastY;
    final right = size.width - kChartPadding.right;

    for (final tick in _ticksOf(scale)) {
      final tickY = scale.getY(tick);
      // 이름표에 반쯤 가려지는 가격은 적지 않는다.
      if (y != null && (tickY - y).abs() < _kTagClearance) continue;
      final label = _text(formatPrice(tick, theme.baseCurrency), theme.label);
      label.paint(canvas, Offset(right + 10, tickY - label.height / 2));
    }
    if (y == null) return;

    _dashedLine(
      canvas,
      Offset(kChartPadding.left, y),
      Offset(right, y),
      Paint()
        ..color = theme.lastLine
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
      dash: 2,
      gap: 5,
    );

    final label = _text(
      formatPrice(price, theme.baseCurrency),
      theme.onLastTag,
      weight: FontWeight.w700,
    );
    final tag = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        right + 3,
        y - label.height / 2 - 3,
        label.width + 14,
        label.height + 7,
      ),
      const Radius.circular(9),
    );
    canvas.drawRRect(tag, Paint()..color = theme.lastTag);
    label.paint(canvas, Offset(right + 10, y - label.height / 2));
  }

  @override
  bool shouldRepaint(PriceAxisPainter old) =>
      old.price != price ||
      old.scale.paddedMin != scale.paddedMin ||
      old.scale.paddedMax != scale.paddedMax ||
      old.scale.plotHeight != scale.plotHeight ||
      old.theme != theme;
}

void _dashedLine(
  Canvas canvas,
  Offset from,
  Offset to,
  Paint paint, {
  required double dash,
  required double gap,
}) {
  final total = (to - from).distance;
  if (total <= 0) return;
  final unit = (to - from) / total;
  var drawn = 0.0;
  while (drawn < total) {
    final end = math.min(drawn + dash, total);
    canvas.drawLine(from + unit * drawn, from + unit * end, paint);
    drawn = end + gap;
  }
}

TextPainter _text(
  String value,
  Color color, {
  FontWeight weight = FontWeight.w500,
}) => TextPainter(
  text: TextSpan(
    text: value,
    style: TryptoText.numeric(size: 12, weight: weight, color: color),
  ),
  textDirection: TextDirection.ltr,
)..layout();
