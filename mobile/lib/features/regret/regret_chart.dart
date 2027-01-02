import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/format/formatters.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../models/regret.dart';
import 'regret_chart_scale.dart';

const double _height = 236;
const double _left = 46;
const double _right = 4;
const double _bottom = 26;

/// 고른 날짜표 하나가 차지하는 폭.
const double _pickedDateWidth = 46;

final DateFormat _monthDay = DateFormat('M/d', 'en_US');

@immutable
class _Series {
  const _Series({
    required this.label,
    required this.values,
    required this.color,
    this.isDotted = false,
  });

  final String label;
  final List<double> values;
  final Color color;
  final bool isDotted;
}

/// 실제 자산과 원칙을 지켰을 때의 자산을 겹쳐 그린다. 둘 사이가 어겨서 잃은 돈이다.
///
/// 그래프를 누르거나 옆으로 끌면 그날의 금액을 아래에 적는다.
class RegretChartCard extends StatefulWidget {
  const RegretChartCard({
    super.key,
    required this.chart,
    required this.ruleFollowed,
    required this.isBtcHoldVisible,
  });

  final RegretChart chart;

  /// 원칙을 지켰을 때의 자산. 견주어 볼 원칙이 없으면 null.
  final List<double>? ruleFollowed;
  final bool isBtcHoldVisible;

  @override
  State<RegretChartCard> createState() => _RegretChartCardState();
}

class _RegretChartCardState extends State<RegretChartCard> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final history = widget.chart.assetHistory;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 19),
        child: history.length < 2
            ? const _NotEnoughHistory()
            : _chart(context, history),
      ),
    );
  }

  Widget _chart(BuildContext context, List<AssetHistoryPoint> history) {
    final colors = context.tryptoColors;
    final ruleFollowed = widget.ruleFollowed;
    final last = history.length - 1;
    final picked = _picked == null ? null : math.min(_picked!, last);
    final shown = picked ?? last;

    final actual = [for (final point in history) point.actualAsset];
    final series = [
      if (ruleFollowed != null)
        _Series(
          label: '규칙 준수 시',
          values: ruleFollowed,
          color: colors.lineFollowed,
        ),
      _Series(label: '실제', values: actual, color: colors.lineActual),
      if (widget.isBtcHoldVisible)
        _Series(
          label: 'BTC 홀드',
          values: [for (final point in history) point.btcHoldAsset],
          color: colors.subtleForeground,
          isDotted: true,
        ),
    ];
    final violationDates = {
      for (final marker in widget.chart.violationMarkers) marker.snapshotDate,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              '${_monthDay.format(history.first.snapshotDate)}부터 '
              '${_monthDay.format(history.last.snapshotDate)}까지의 자산 그래프',
          child: LayoutBuilder(
            builder: (context, constraints) {
              void pick(Offset position) {
                final width = constraints.maxWidth - _left - _right;
                final index = ((position.dx - _left) / width * last).round();
                setState(() => _picked = index.clamp(0, last));
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => pick(details.localPosition),
                onHorizontalDragStart: (details) => pick(details.localPosition),
                onHorizontalDragUpdate: (details) =>
                    pick(details.localPosition),
                child: CustomPaint(
                  size: Size(constraints.maxWidth, _height),
                  painter: _ChartPainter(
                    dates: [for (final point in history) point.snapshotDate],
                    series: series,
                    band: ruleFollowed == null
                        ? const []
                        : lostBand(actual, ruleFollowed),
                    actual: actual,
                    violations: {
                      for (var i = 0; i <= last; i++)
                        if (violationDates.contains(history[i].snapshotDate)) i,
                    },
                    picked: picked,
                    colors: colors,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        for (final item in series)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: _ValueRow(series: item, value: item.values[shown]),
          ),
        const SizedBox(height: 5),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _LegendItem(
              label: '원칙을 어긴 날',
              color: colors.negative,
              width: 11,
              height: 11,
              radius: 6,
            ),
            if (ruleFollowed != null)
              _LegendItem(
                label: '어겨서 잃은 돈',
                color: colors.highlight,
                width: 22,
                height: 12,
                radius: 5,
              ),
          ],
        ),
      ],
    );
  }
}

/// 선을 그리려면 적어도 이틀 치 기록이 있어야 한다.
class _NotEnoughHistory extends StatelessWidget {
  const _NotEnoughHistory();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 200,
    child: Center(
      child: Text(
        '그래프는 이틀 치 기록이 모이면 그려집니다.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          color: context.tryptoColors.mutedForeground,
        ),
      ),
    ),
  );
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.series, required this.value});

  final _Series series;
  final double value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        CustomPaint(
          size: const Size(18, 4),
          painter: _LineSamplePainter(series),
        ),
        const SizedBox(width: 9),
        Text(
          series.label,
          style: textTheme.bodyMedium?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: context.tryptoColors.mutedForeground,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            formatCurrency(value, roundCurrency),
            textAlign: TextAlign.right,
            style: textTheme.labelLarge?.copyWith(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.color,
    required this.width,
    required this.height,
    required this.radius,
  });

  final String label;
  final Color color;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      const SizedBox(width: 7),
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: context.tryptoColors.mutedForeground,
        ),
      ),
    ],
  );
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..strokeWidth = width
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// [path] 를 [gap] 마다 점으로 찍는다.
void _drawDotted(Canvas canvas, Path path, Paint paint, double gap) {
  final dot = Paint()..color = paint.color;
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at <= metric.length; at += gap) {
      final tangent = metric.getTangentForOffset(at);
      if (tangent == null) continue;
      canvas.drawCircle(tangent.position, paint.strokeWidth / 2, dot);
    }
  }
}

class _LineSamplePainter extends CustomPainter {
  const _LineSamplePainter(this.series);

  final _Series series;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = _stroke(series.color, series.isDotted ? 2.5 : 3.5);
    if (series.isDotted) {
      final path = Path()
        ..moveTo(3, y)
        ..lineTo(size.width - 3, y);
      _drawDotted(canvas, path, paint, 5.5);
    } else {
      canvas.drawLine(Offset(2, y), Offset(size.width - 2, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LineSamplePainter oldDelegate) =>
      oldDelegate.series.color != series.color;
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.dates,
    required this.series,
    required this.band,
    required this.actual,
    required this.violations,
    required this.picked,
    required this.colors,
  });

  final List<DateTime> dates;
  final List<_Series> series;
  final List<({double index, double top, double bottom})> band;
  final List<double> actual;

  /// 원칙을 어긴 날이 몇 번째인지.
  final Set<int> violations;
  final int? picked;
  final TryptoColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final last = dates.length - 1;
    final plotWidth = size.width - _left - _right;
    final plotHeight = size.height - _bottom;
    final scale = valueScale([for (final item in series) item.values]);

    double x(num index) => _left + index / last * plotWidth;
    double y(double value) =>
        (scale.max - value) / (scale.max - scale.min) * plotHeight;

    final grid = _stroke(colors.divider, 1.5);
    for (final tick in scale.ticks) {
      final path = Path()
        ..moveTo(_left, y(tick.value))
        ..lineTo(_left + plotWidth, y(tick.value));
      _drawDotted(canvas, path, grid, 8);
      _drawText(canvas, tick.label, Offset(0, y(tick.value)), 0);
    }

    if (band.isNotEmpty) {
      final area = Path()..moveTo(x(band.first.index), y(band.first.top));
      for (final point in band.skip(1)) {
        area.lineTo(x(point.index), y(point.top));
      }
      for (final point in band.reversed) {
        area.lineTo(x(point.index), y(point.bottom));
      }
      final isLight = colors.brightness == Brightness.light;
      canvas.drawPath(
        area..close(),
        Paint()
          ..color = colors.highlight.withValues(alpha: isLight ? 0.45 : 0.6),
      );
    }

    final picked = this.picked;
    if (picked != null) {
      canvas.drawLine(
        Offset(x(picked), 0),
        Offset(x(picked), plotHeight),
        _stroke(colors.subtleForeground.withValues(alpha: 0.5), 1.5),
      );
    }

    // 점선을 먼저 깔아 실제 자산 선을 가리지 않게 한다.
    for (final item in [
      ...series.where((item) => item.isDotted),
      ...series.where((item) => !item.isDotted),
    ]) {
      final path = Path()..moveTo(x(0), y(item.values.first));
      for (var i = 1; i <= last; i++) {
        path.lineTo(x(i), y(item.values[i]));
      }
      if (item.isDotted) {
        _drawDotted(canvas, path, _stroke(item.color, 2), 7);
      } else {
        canvas.drawPath(path, _stroke(item.color, 3));
      }
    }

    for (final index in violations) {
      final center = Offset(x(index), y(actual[index]));
      canvas
        ..drawCircle(center, 6, Paint()..color = colors.card)
        ..drawCircle(center, 4, Paint()..color = colors.negative);
    }

    final dateY = size.height - 9;
    for (final index in dateTicks(dates.length)) {
      // 고른 날의 날짜표 밑에 깔리는 날짜는 적지 않는다.
      if (picked != null && (x(index) - x(picked)).abs() < _pickedDateWidth) {
        continue;
      }
      _drawText(
        canvas,
        _monthDay.format(dates[index]),
        Offset(x(index), dateY),
        index == 0 ? 0 : (index == last ? 1 : 0.5),
      );
    }
    if (picked != null) {
      _drawPickedDate(canvas, Offset(x(picked), dateY), size.width);
    }
  }

  void _drawPickedDate(Canvas canvas, Offset center, double width) {
    final text = _layout(
      _monthDay.format(dates[picked!]),
      colors.link,
      FontWeight.w700,
    );
    final boxWidth = text.width + 16;
    final left = (center.dx - boxWidth / 2).clamp(0.0, width - boxWidth);
    final box = Rect.fromLTWH(left, center.dy - 10.5, boxWidth, 21);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(9)),
      Paint()..color = colors.accent,
    );
    text.paint(canvas, Offset(left + 8, center.dy - text.height / 2));
  }

  /// [anchor] 가 글자의 세로 가운데에 오게 적는다. [align] 은 글자 폭의 어디가 [anchor] 에 닿는지다.
  void _drawText(Canvas canvas, String value, Offset anchor, double align) {
    final text = _layout(value, colors.subtleForeground, FontWeight.w500);
    text.paint(
      canvas,
      Offset(anchor.dx - text.width * align, anchor.dy - text.height / 2),
    );
  }

  TextPainter _layout(String value, Color color, FontWeight weight) =>
      TextPainter(
        text: TextSpan(
          text: value,
          style: TryptoText.numeric(size: 11.5, weight: weight, color: color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  bool shouldRepaint(_ChartPainter oldDelegate) => true;
}
