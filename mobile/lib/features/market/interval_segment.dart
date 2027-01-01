import 'package:flutter/widgets.dart';

import '../../core/widgets/exchange_segment.dart';
import '../../models/enums.dart';
import 'live_candles.dart';

/// 차트 주기 전환. 코인 상세와 가로 전체 화면이 함께 쓴다.
class IntervalSegment extends StatelessWidget {
  const IntervalSegment({
    super.key,
    required this.interval,
    required this.onChanged,
  });

  final CandleInterval interval;
  final ValueChanged<CandleInterval> onChanged;

  @override
  Widget build(BuildContext context) => ExchangeSegment<CandleInterval>(
    height: 54,
    fontSize: 13.5,
    items: [
      for (final entry in candleIntervalLabels.entries)
        SegmentItem(entry.key, entry.value),
    ],
    value: interval,
    onChanged: onChanged,
  );
}
