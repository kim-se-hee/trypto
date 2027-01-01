import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/exchanges.dart';
import '../../core/theme/theme.dart';
import '../../models/enums.dart';
import 'candle_chart.dart';
import 'interval_segment.dart';
import 'live_candles.dart';

/// 가로 풀스크린. 같은 [CandleRequest] 를 쓰면 코인 상세와 **같은 `LiveCandleFolder`** 를
/// 공유하므로 진행 중인 봉이 끊기지 않는다.
class ChartFullscreenPage extends ConsumerStatefulWidget {
  const ChartFullscreenPage({
    super.key,
    required this.symbol,
    required this.interval,
  });

  final String symbol;
  final CandleInterval interval;

  @override
  ConsumerState<ChartFullscreenPage> createState() =>
      _ChartFullscreenPageState();
}

class _ChartFullscreenPageState extends ConsumerState<ChartFullscreenPage> {
  late CandleInterval _interval = widget.interval;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exchange = ExchangeIds.byKey(
      GoRouterState.of(context).uri.queryParameters['exchange'],
    );
    final request = CandleRequest(
      exchangeCode: exchange.candleCode,
      symbol: widget.symbol,
      interval: _interval,
    );

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 46,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: '뒤로',
          icon: const Icon(LucideIcons.chevronLeft, size: 28),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text('${widget.symbol}/${exchange.baseCurrency}'),
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
      ),
      body: SafeArea(
        minimum: const EdgeInsets.only(left: TryptoSpacing.screen),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TryptoSpacing.screen,
              ),
              child: IntervalSegment(
                interval: _interval,
                onChanged: (interval) => setState(() => _interval = interval),
              ),
            ),
            const SizedBox(height: TryptoSpacing.sm),
            Expanded(
              child: RepaintBoundary(
                child: CandleChart(
                  key: ValueKey(request),
                  request: request,
                  baseCurrency: exchange.baseCurrency,
                ),
              ),
            ),
            const SizedBox(height: TryptoSpacing.sm),
          ],
        ),
      ),
    );
  }
}
