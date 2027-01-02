import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../market/chart_ticks.dart';

const int _maxTicks = 7;

/// 세로축. 눈금은 딱 떨어지는 금액에만 세운다.
typedef ValueScale = ({
  double min,
  double max,
  List<({double value, String label})> ticks,
});

/// 그래프에 그리는 모든 선이 위아래로 여유 있게 들어가는 세로축. 웹 `regret-chart.ts` 와 같다.
ValueScale valueScale(List<List<double>> lines) {
  final values = [for (final line in lines) ...line];
  final low = values.reduce(math.min);
  final high = values.reduce(math.max);
  // 자산이 거의 그대로면 몇백 원 차이가 크게 오르내린 것처럼 보인다. 축의 폭을 자산의 1% 아래로
  // 좁히지 않는다.
  final padding = math.max(math.max((high - low) * 0.08, high * 0.005), 1.0);
  final min = math.max(0.0, low - padding);
  final max = high + padding;

  final ticks = priceTicks(min, max, _maxTicks);
  final step = ticks.length > 1 ? ticks[1] - ticks[0] : 1.0;
  return (
    min: min,
    max: max,
    ticks: [
      for (final value in ticks) (value: value, label: axisLabel(value, step)),
    ],
  );
}

/// 세로축에 적는 원화 금액. 눈금 사이가 좁으면 이웃한 눈금이 같은 글자가 되지 않게 소수를 적는다.
/// 2,000만 · 1.05억
String axisLabel(double value, double step) {
  final (unit, suffix) = switch (value) {
    >= 100000000 => (100000000, '억'),
    >= 10000 => (10000, '만'),
    _ => (1, ''),
  };
  final ratio = double.parse((step / unit).toStringAsPrecision(6));
  final digits = math.max(0, -(math.log(ratio) / math.ln10).floor());
  final format = NumberFormat.decimalPattern('en_US')
    ..maximumFractionDigits = digits;
  return '${format.format(value / unit)}$suffix';
}

/// 원칙을 어겨서 잃은 돈. 지켰을 때의 선이 실제보다 위에 있는 만큼이다.
/// 어긴 쪽이 이득이었던 구간은 잃은 돈이 아니므로 두께가 0 이 된다.
///
/// `index` 는 몇 번째 날인지이고, 두 선이 날과 날 사이에서 만나면 소수다.
List<({double index, double top, double bottom})> lostBand(
  List<double> actual,
  List<double> ruleFollowed,
) {
  final band = <({double index, double top, double bottom})>[];
  for (var i = 0; i < actual.length; i++) {
    final gap = ruleFollowed[i] - actual[i];
    band.add((
      index: i.toDouble(),
      top: math.max(ruleFollowed[i], actual[i]),
      bottom: actual[i],
    ));
    if (i == actual.length - 1) break;

    final nextGap = ruleFollowed[i + 1] - actual[i + 1];
    if (gap * nextGap >= 0) continue;

    final ratio = gap / (gap - nextGap);
    final crossing = actual[i] + (actual[i + 1] - actual[i]) * ratio;
    band.add((index: i + ratio, top: crossing, bottom: crossing));
  }
  return band;
}

/// 날짜를 적을 자리. 마지막 날은 앞 날짜와 글자가 겹치지 않을 때만 적는다.
List<int> dateTicks(int totalDays) {
  final interval = switch (totalDays) {
    <= 5 => 1,
    <= 14 => 2,
    <= 60 => 14,
    <= 180 => 28,
    // 한 해가 넘어가면 60일 간격으로도 글자가 겹친다.
    _ => (totalDays / 360).ceil() * 60,
  };
  final last = totalDays - 1;
  return [
    for (var i = 0; i <= last; i += interval) i,
    if (last % interval > interval / 2) last,
  ];
}
