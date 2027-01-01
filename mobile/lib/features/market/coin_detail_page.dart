import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/api/api_exception.dart';
import '../../core/constants/exchanges.dart';
import '../../core/constants/price_step.dart';
import '../../core/format/formatters.dart';
import '../../core/realtime/stomp_service.dart';
import '../../core/realtime/ticker_store.dart';
import '../../core/router/guard.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/coin_icon.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/numeric_text.dart';
import '../../core/widgets/profit_badge.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import '../round/round_controller.dart';
import 'candle_chart.dart';
import 'interval_segment.dart';
import 'live_candles.dart';
import 'market_controller.dart';
import 'order_history_panel.dart';
import 'order_list.dart';
import 'order_repository.dart';
import 'order_sheet.dart';
import 'order_target.dart';

/// 셸 **위로** push 된다. 마켓 목록뿐 아니라 포트폴리오에서도 열린다.
class CoinDetailPage extends ConsumerStatefulWidget {
  const CoinDetailPage({super.key, required this.symbol});

  final String symbol;

  @override
  ConsumerState<CoinDetailPage> createState() => _CoinDetailPageState();
}

class _CoinDetailPageState extends ConsumerState<CoinDetailPage> {
  CandleInterval _interval = CandleInterval.day1;

  /// 가려진 마켓 페이지는 시세를 놓으므로, 상세가 직접 스토어를 잡고(hold) 토픽을 구독해
  /// 현재가·캔들 실시간 갱신을 잇는다. 거래소는 진입 시점에 고정된다(쿼리 파라미터).
  void Function()? _cancelTickers;
  bool _bound = false;

  /// `dispose` 는 `ref` 를 쓸 수 없다 — `State.dispose` 시점에는 이미 위젯이 해제되어 있어
  /// riverpod 이 예외를 던지고, 그러면 `release()` 가 실행되지 않아 스토어가 영원히 멈추지
  /// 않는다. 그래서 잡아 둔 스토어를 필드로 들고 있는다.
  TickerStore? _store;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bound) return;
    _bound = true;
    final exchange = ExchangeIds.byKey(
      GoRouterState.of(context).uri.queryParameters['exchange'],
    );
    final store = ref.read(tickerStoreProvider(exchange.id));
    _store = store;
    // 마켓에서 보던 거래소가 아니면 들고 있던 현재가가 오래된 것이라 한 번 새로 받는다.
    if (!store.isLive && ref.exists(marketCoinsProvider(exchange.id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.invalidate(marketCoinsProvider(exchange.id));
      });
    }
    store.hold();
    _cancelTickers = ref
        .read(stompServiceProvider)
        .subscribe(
          '/topic/tickers.${exchange.id}',
          (body) => store.ingest(decodeTickers(body)),
        );
  }

  @override
  void dispose() {
    _cancelTickers?.call();
    _store?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exchange = ExchangeIds.byKey(
      GoRouterState.of(context).uri.queryParameters['exchange'],
    );
    final coins = ref.watch(marketCoinsProvider(exchange.id));
    final walletId = ref.watch(
      roundControllerProvider.select((round) => round.walletIdOf(exchange.id)),
    );

    final name = coins.valueOrNull
        ?.where((coin) => coin.symbol == widget.symbol)
        .firstOrNull
        ?.name;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 46,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: '뒤로',
          icon: const Icon(LucideIcons.chevronLeft, size: 28),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text.rich(
          TextSpan(
            text: name ?? '',
            children: [
              TextSpan(
                text: ' ${widget.symbol}/${exchange.baseCurrency}',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: context.tryptoColors.mutedForeground,
                ),
              ),
            ],
          ),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          IconButton(
            tooltip: '전체 화면',
            icon: const Icon(LucideIcons.maximize),
            onPressed: () => context.push(
              Routes.coinChart(widget.symbol, exchange.key, _interval.wire),
            ),
          ),
          const ThemeToggle(),
        ],
      ),
      body: AsyncView<List<CoinEntry>>(
        value: coins,
        onRetry: () => ref.invalidate(marketCoinsProvider(exchange.id)),
        builder: (data) {
          final entry = data
              .where((coin) => coin.symbol == widget.symbol)
              .firstOrNull;
          if (entry == null) {
            return const EmptyView(
              icon: LucideIcons.circleAlert,
              message: '이 거래소에 상장되지 않은 코인입니다.',
            );
          }

          return _CoinDetailBody(
            entry: entry,
            exchange: exchange,
            resolution: resolveOrderTarget(
              exchange: exchange,
              symbol: entry.symbol,
              walletId: walletId,
              coins: data,
            ),
            interval: _interval,
            onInterval: (interval) => setState(() => _interval = interval),
          );
        },
      ),
    );
  }
}

/// 차트 카드, 내 주문, 맨 아래 매도·매수 버튼.
///
/// **체결 반영은 REST 재조회다**(사양서 §4.4.8, R3). 화면 진입·주문 제출·포그라운드 복귀·
/// 당김 새로고침에서 주문 목록을 다시 읽는다.
class _CoinDetailBody extends ConsumerStatefulWidget {
  const _CoinDetailBody({
    required this.entry,
    required this.exchange,
    required this.resolution,
    required this.interval,
    required this.onInterval,
  });

  final CoinEntry entry;
  final Exchange exchange;
  final OrderTargetResult resolution;
  final CandleInterval interval;
  final ValueChanged<CandleInterval> onInterval;

  @override
  ConsumerState<_CoinDetailBody> createState() => _CoinDetailBodyState();
}

class _CoinDetailBodyState extends ConsumerState<_CoinDetailBody> {
  final ScrollController _scroll = ScrollController();
  late final AppLifecycleListener _lifecycle;

  /// 라운드가 없으면 주문도 없으므로 null 이다.
  OrderList? _pending;
  OrderList? _filled;

  /// 아직 고르지 않았으면 null.
  OrderStatus? _status;

  OrderTarget? get _target => widget.resolution.target;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _reloadOrders);
    _scroll.addListener(_onScroll);
    _bindOrders();
  }

  @override
  void didUpdateWidget(_CoinDetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resolution.target != oldWidget.resolution.target) _bindOrders();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    _pending?.dispose();
    _filled?.dispose();
    super.dispose();
  }

  void _bindOrders() {
    _pending?.dispose();
    _filled?.dispose();
    _status = null;
    final target = _target;
    if (target == null) {
      _pending = null;
      _filled = null;
      return;
    }

    OrderList listOf(OrderStatus status) => OrderList(
      repository: ref.read(orderRepositoryProvider),
      target: target,
      status: status,
    );
    _pending = listOf(OrderStatus.pending);
    _filled = listOf(OrderStatus.filled);
    _reloadOrders();
  }

  Future<void> _reloadOrders() => Future.wait([
    if (_pending case final list?) list.reload(),
    if (_filled case final list?) list.reload(),
  ]);

  OrderStatus get _shownStatus =>
      _status ?? OrderHistoryPanel.defaultStatus(_pending);

  OrderList? get _shownOrders =>
      _shownStatus == OrderStatus.pending ? _pending : _filled;

  void _onScroll() {
    if (_scroll.position.extentAfter < 200) _shownOrders?.loadMore();
  }

  /// 방금 넣은 주문이 보이는 쪽으로 내역을 넘긴다.
  void _onPlaced(PlaceOrderResponse order) {
    setState(
      () => _status = order.status == OrderStatus.filled
          ? OrderStatus.filled
          : OrderStatus.pending,
    );
    _reloadOrders();
  }

  Future<void> _cancel(OrderHistoryItem item) async {
    final target = _target;
    final pending = _pending;
    if (target == null || pending == null) return;

    // 마지막 미체결 주문을 취소해도 체결 쪽으로 넘어가지 않고 보던 자리에 머문다.
    setState(() => _status = OrderStatus.pending);
    try {
      await ref
          .read(orderRepositoryProvider)
          .cancelOrder(orderId: item.orderId, walletId: target.walletId);
      if (!mounted) return;
      // 풀린 잠금 잔고는 주문 창이 열릴 때마다 새로 읽으므로 저절로 맞는다.
      pending.remove(item.orderId);
      showAppSnackbar(context, '주문을 취소했습니다.');
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnackbar(context, error.userMessage, isError: true);
      // 취소가 거절됐다면 그사이 체결됐을 수 있다.
      _reloadOrders();
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => RefreshIndicator(
              onRefresh: _reloadOrders,
              child: SingleChildScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ListenableBuilder(
                  listenable: Listenable.merge([_pending, _filled]),
                  // 주문 목록이 바뀌어도 차트는 다시 만들지 않는다.
                  child: _ChartCard(
                    entry: entry,
                    exchange: widget.exchange,
                    interval: widget.interval,
                    onInterval: widget.onInterval,
                  ),
                  builder: (context, chart) => Column(
                    children: [
                      SizedBox(
                        height: math.max(
                          _kMinChartHeight,
                          constraints.maxHeight -
                              OrderHistoryPanel.peekHeight(_shownOrders) -
                              _kGap * 2,
                        ),
                        child: chart,
                      ),
                      const SizedBox(height: _kGap),
                      OrderHistoryPanel(
                        symbol: entry.symbol,
                        baseCurrency: widget.exchange.baseCurrency,
                        pending: _pending,
                        filled: _filled,
                        status: _shownStatus,
                        onStatus: (status) => setState(() => _status = status),
                        onCancel: _cancel,
                      ),
                      const SizedBox(height: _kGap),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        _OrderBar(
          failure: widget.resolution.failure,
          onOrder: (side) => showOrderSheet(
            context,
            target: _target!,
            entry: entry,
            side: side,
            onPlaced: _onPlaced,
          ),
        ),
      ],
    );
  }
}

const double _kMinChartHeight = 420;
const double _kGap = 12;

class _ChartCard extends ConsumerWidget {
  const _ChartCard({
    required this.entry,
    required this.exchange,
    required this.interval,
    required this.onInterval,
  });

  final CoinEntry entry;
  final Exchange exchange;
  final CandleInterval interval;
  final ValueChanged<CandleInterval> onInterval;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = CandleRequest(
      exchangeCode: exchange.candleCode,
      symbol: entry.symbol,
      interval: interval,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 0, 12),
        child: Column(
          children: [
            // 가격은 티커가 올 때마다 바뀌고 캔들은 실시간 봉이 보일 때만 다시 칠해진다.
            // 경계가 없으면 가격 한 줄이 봉 전체를 다시 칠한다.
            RepaintBoundary(
              child: _Quote(
                entry: entry,
                row: ref
                    .watch(tickerStoreProvider(exchange.id))
                    .row(entry.symbol),
                exchange: exchange,
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: IntervalSegment(interval: interval, onChanged: onInterval),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: RepaintBoundary(
                child: CandleChart(
                  key: ValueKey(request),
                  request: request,
                  baseCurrency: exchange.baseCurrency,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 현재가·등락률은 캔들이 아니라 **실시간 티커 값**이다(사양서 §4.3.1).
class _Quote extends StatelessWidget {
  const _Quote({
    required this.entry,
    required this.row,
    required this.exchange,
  });

  final CoinEntry entry;
  final RowNotifier? row;
  final Exchange exchange;

  @override
  Widget build(BuildContext context) {
    final notifier = row;

    return Row(
      children: [
        CoinIcon(symbol: entry.symbol, size: 50),
        const SizedBox(width: 14),
        Expanded(
          child: notifier == null
              ? _numbers(context, entry.price, entry.changeRate)
              : ValueListenableBuilder<CoinRowState>(
                  valueListenable: notifier,
                  builder: (context, state, child) =>
                      _numbers(context, state.price, state.changeRate),
                ),
        ),
        const SizedBox(width: 14),
      ],
    );
  }

  Widget _numbers(BuildContext context, double price, double changeRate) {
    final baseCurrency = exchange.baseCurrency;
    final change = PriceSteps.change(
      price,
      changeRate,
      exchange.priceStepsFor(entry.coin.tickSize),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            price <= 0 ? '-' : formatPrice(price, baseCurrency),
            maxLines: 1,
            style: Theme.of(
              context,
            ).textTheme.displaySmall?.copyWith(fontSize: 33, height: 1.15),
          ),
        ),
        const SizedBox(height: 2),
        if (price > 0)
          Row(
            children: [
              ProfitBadge(
                value: changeRate,
                text: formatChangeRate(changeRate),
                fontSize: 13.5,
              ),
              const SizedBox(width: 8),
              if (change != 0)
                Flexible(
                  child: NumericText(
                    formatPriceChange(change, baseCurrency),
                    weight: FontWeight.w700,
                    color: context.profitColor(change),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// 화면 아래에 붙는 매도·매수 버튼. 라운드가 없으면 새 라운드 시작으로 바뀐다 — 시세 조회는
/// 계속되고 **주문만** 막힌다.
class _OrderBar extends StatelessWidget {
  const _OrderBar({required this.failure, required this.onOrder});

  final OrderTargetFailure? failure;
  final ValueChanged<Side> onOrder;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(TryptoRadius.xxl),
          ),
          side: BorderSide(color: colors.border),
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: failure == OrderTargetFailure.noRound
              ? const _NoRound()
              : _buttons(context),
        ),
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    final message = failure?.message;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message != null) ...[
          Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.tryptoColors.negative,
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              flex: 10,
              child: OutlinedButton(
                style: TryptoButtons.large(null, height: 58),
                onPressed: failure == null ? () => onOrder(Side.sell) : null,
                child: const Text('매도'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 17,
              child: FilledButton(
                style: TryptoButtons.large(null, height: 58),
                onPressed: failure == null ? () => onOrder(Side.buy) : null,
                child: const Text('매수'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NoRound extends StatelessWidget {
  const _NoRound();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '진행 중인 라운드가 없습니다',
            style: textTheme.titleMedium?.copyWith(
              fontSize: 19,
              height: 1.4,
              letterSpacing: -0.38,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '라운드를 시작하면 주문할 수 있습니다.',
            style: textTheme.bodyMedium?.copyWith(
              fontSize: 14.5,
              height: 1.6,
              fontWeight: FontWeight.w500,
              color: context.tryptoColors.mutedForeground,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: TryptoButtons.large(null),
            onPressed: () => context.go(Routes.roundNew),
            child: const Text('새 라운드 시작'),
          ),
        ],
      ),
    );
  }
}
