import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/exchanges.dart';
import '../../core/format/formatters.dart';
import '../../core/realtime/stomp_service.dart';
import '../../core/realtime/ticker_store.dart';
import '../../core/router/guard.dart';
import '../../core/theme/edge_border.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/trypto_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/async_view.dart';
import '../../core/widgets/exchange_segment.dart';
import '../../core/widgets/mypage_button.dart';
import '../../core/widgets/parachute.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/enums.dart';
import '../../models/round.dart';
import '../round/emergency_funding_sheet.dart';
import '../round/round_controller.dart';
import 'coin_row.dart';
import 'coin_search_field.dart';
import 'market_controller.dart';

/// 시세 변동에 따른 재정렬 캐던스. 사용자 조작(정렬키·필터·검색어·거래소)은 즉시 반영한다.
/// 이 스로틀이 없으면 인덱스→심볼 매핑이 매 프레임 뒤집혀 심볼별 notifier 의 이득이 통째로
/// 사라지고, 초당 60번 자리를 바꾸는 목록은 읽을 수도 없다(계획서 §4.2.5-5).
const Duration _kResortInterval = Duration(seconds: 1);

/// 선택 거래소는 라우트 쿼리(`/market?exchange=upbit`)에 둔다 — 딥링크와 복원이 공짜로 된다.
///
/// 티커 토픽 구독은 **거래소당 하나**다. `TickerStore` 가 목록과 캔들 차트에 나눠 준다 —
/// 웹은 목록과 차트가 같은 토픽을 각각 구독해 페이로드를 두 번 받는다(사양서 §4.3.9).
class MarketPage extends ConsumerStatefulWidget {
  const MarketPage({super.key});

  @override
  ConsumerState<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends ConsumerState<MarketPage> {
  final TextEditingController _search = TextEditingController();
  MarketView _view = const MarketView();

  late final AppLifecycleListener _lifecycle;
  VoidCallback? _cancelTickers;
  int? _exchangeId;
  bool _visible = false;
  bool _primed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final exchange = ExchangeIds.byKey(
      GoRouterState.of(context).uri.queryParameters['exchange'],
    );
    // go_router 의 `indexedStack` 셸은 선택되지 않은 브랜치를 `TickerMode(enabled: false)` 로
    // 감싼다. 숨은 탭에서 티커를 받으면 보이지도 않는 행을 계속 리빌드한다.
    _sync(exchange.id, TickerMode.valuesOf(context).enabled);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _cancelTickers?.call();
    _search.dispose();
    super.dispose();
  }

  void _sync(int exchangeId, bool visible) {
    if (_exchangeId == exchangeId && _visible == visible) return;
    final store = ref.read(tickerStoreProvider);

    _cancelTickers?.call();
    _cancelTickers = null;

    if (!visible) {
      store.setActive(false);
      _exchangeId = exchangeId;
      _visible = false;
      return;
    }

    store.setActive(true);
    _cancelTickers = ref
        .read(stompServiceProvider)
        .subscribe(
          '/topic/tickers.$exchangeId',
          (body) => store.ingest(decodeTickers(body)),
        );

    // 탭 재활성·거래소 전환 시 REST 스냅샷을 한 번 다시 받는다. 구독이 끊긴 동안의 틱을
    // 보정한다(계획서 §4.2.3). 첫 진입은 provider 가 알아서 조회하므로 건드리지 않는다.
    if (_primed) _refetch(exchangeId);

    _exchangeId = exchangeId;
    _visible = visible;
    _primed = true;
  }

  /// 포그라운드 복귀 — 누락 틱 보정(계획서 §4.2.2). 소켓 재연결은 `StompService` 가 한다.
  void _onResume() {
    final exchangeId = _exchangeId;
    if (!_visible || exchangeId == null) return;
    _refetch(exchangeId);
  }

  void _refetch(int exchangeId) {
    // provider 무효화는 프레임 밖에서 한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(marketCoinsProvider(exchangeId));
    });
  }

  void _switchExchange(Exchange exchange) {
    _search.clear();
    setState(() => _view = _view.forExchangeSwitch());
    context.go('${Routes.market}?exchange=${exchange.key}');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;
    final exchange = ExchangeIds.byKey(
      GoRouterState.of(context).uri.queryParameters['exchange'],
    );
    final coins = ref.watch(marketCoinsProvider(exchange.id));
    final round = ref.watch(
      roundControllerProvider.select((state) => state.activeRound),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            AppLogo(size: 32),
            SizedBox(width: 9),
            AppWordmark(size: 20),
          ],
        ),
        actions: const [ThemeToggle(), MypageButton()],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        child: Column(
          children: [
            ExchangeSegment<int>(
              tone: SegmentTone.brand,
              height: 54,
              fontSize: 16,
              track: colors.card,
              items: [
                for (final item in ExchangeIds.all)
                  SegmentItem(item.id, item.name),
              ],
              value: exchange.id,
              onChanged: (id) =>
                  _switchExchange(ExchangeIds.byId(id) ?? exchange),
            ),
            const SizedBox(height: 10),
            if (round != null && round.emergencyFundingLimit > 0) ...[
              _EmergencyBar(round: round, exchange: exchange),
              const SizedBox(height: 10),
            ],
            Expanded(
              child: _ListCard(
                child: Column(
                  children: [
                    // 검색과 필터는 `AsyncView` 바깥이다. 로딩·오류에서도 남아야 한다.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: CoinSearchField(
                              controller: _search,
                              onChanged: (query) => setState(
                                () => _view = _view.withQuery(query),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ExchangeSegment<MarketFilter>(
                            fullWidth: false,
                            fontSize: 14,
                            items: [
                              for (final filter in MarketFilter.values)
                                SegmentItem(filter, filter.label),
                            ],
                            value: _view.filter,
                            onChanged: (filter) => setState(
                              () => _view = _view.withFilter(filter),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: AsyncView<List<CoinEntry>>(
                        value: coins,
                        onRetry: () =>
                            ref.invalidate(marketCoinsProvider(exchange.id)),
                        builder: (data) => _CoinList(
                          coins: data,
                          view: _view,
                          exchange: exchange,
                          onSort: (key) =>
                              setState(() => _view = _view.sortBy(key)),
                          onRefresh: () => ref.refresh(
                            marketCoinsProvider(exchange.id).future,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 코인 목록 카드. 아래쪽은 메뉴에 이어 붙으므로 위쪽 모서리만 둥글린다.
class _ListCard extends StatelessWidget {
  const _ListCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Material(
      color: colors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TryptoRadius.xl),
        ),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: child,
      ),
    );
  }
}

class _CoinList extends ConsumerStatefulWidget {
  const _CoinList({
    required this.coins,
    required this.view,
    required this.exchange,
    required this.onSort,
    required this.onRefresh,
  });

  final List<CoinEntry> coins;
  final MarketView view;
  final Exchange exchange;
  final ValueChanged<MarketSortKey> onSort;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_CoinList> createState() => _CoinListState();
}

class _CoinListState extends ConsumerState<_CoinList> {
  final ScrollController _scroll = ScrollController();
  late TickerStore _store;
  late List<CoinEntry> _rows;
  Timer? _resort;

  /// 따닥 연타 방지. `isCurrent` 는 같은 프레임 안의 두 번째 탭에서는 아직 바뀌지 않아
  /// 둘 다 통과한다. 첫 탭에서 동기적으로 세워 두고 상세가 닫힐 때(push 의 Future 완료) 푼다.
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _store = ref.read(tickerStoreProvider);
    _seed();
    _resort = Timer.periodic(_kResortInterval, (_) => _reorder());
  }

  @override
  void didUpdateWidget(_CoinList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.coins, oldWidget.coins)) {
      _seed();
    } else if (!identical(widget.view, oldWidget.view)) {
      _rows = _apply();
    }
  }

  @override
  void dispose() {
    _resort?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// REST 스냅샷이 기준이다. 티커 맵을 비우고 이 목록으로 다시 채운다.
  void _seed() {
    _store.switchExchange([for (final entry in widget.coins) entry.coin]);
    _rows = _apply();
  }

  List<CoinEntry> _apply() =>
      applyMarketView(widget.coins, widget.view, quote: _store.quote);

  void _reorder() {
    if (!_store.orderDirty) return;
    // 손가락 밑에서 행이 튀면 오탭이 난다. dirty 를 남겨 두고 스크롤이 멈춘 뒤에 반영한다.
    if (_scroll.hasClients && _scroll.position.isScrollingNotifier.value) return;
    _store.clearOrderDirty();
    setState(() => _rows = _apply());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_rows.isNotEmpty)
          _SortHeader(view: widget.view, onSort: widget.onSort),
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: _rows.isEmpty
                // 목록이 비어도 당겨서 새로고침은 살아 있어야 한다. 내용이 뷰포트를 넘지
                // 않으면 기본 물리 엔진은 오버스크롤을 만들지 않는다.
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      _NoCoins(
                        exchange: widget.exchange,
                        isSearching: widget.view.query.trim().isNotEmpty,
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    // 자식을 측정하지 않는다. 600행에서 스크롤 위치 계산이 O(1) 이 된다.
                    itemExtent: kCoinRowHeight,
                    itemCount: _rows.length,
                    itemBuilder: (context, index) {
                      final entry = _rows[index];
                      return CoinRow(
                        symbol: entry.symbol,
                        name: entry.name,
                        row: _store.row(entry.symbol)!,
                        flash: _store.flash(entry.symbol)!,
                        baseCurrency: widget.exchange.baseCurrency,
                        onTap: () async {
                          if (_opening) return;
                          _opening = true;
                          await context.push(
                            Routes.coinDetail(
                              entry.symbol,
                              widget.exchange.key,
                            ),
                          );
                          if (mounted) _opening = false;
                        },
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// 표 제목 줄. 누르면 그 칸으로 정렬한다.
class _SortHeader extends StatelessWidget {
  const _SortHeader({required this.view, required this.onSort});

  final MarketView view;
  final ValueChanged<MarketSortKey> onSort;

  @override
  Widget build(BuildContext context) {
    Widget cell(int flex, MarketSortKey key) => Expanded(
      flex: flex,
      child: _SortLabel(
        sortKey: key,
        isActive: view.sortKey == key,
        descending: view.descending,
        onTap: () => onSort(key),
      ),
    );

    return Container(
      height: 30,
      padding: kCoinRowPadding,
      child: Row(
        children: [
          cell(CoinColumns.name, MarketSortKey.name),
          cell(CoinColumns.price, MarketSortKey.price),
          cell(CoinColumns.change, MarketSortKey.change),
          cell(CoinColumns.volume, MarketSortKey.volume),
        ],
      ),
    );
  }
}

class _SortLabel extends StatelessWidget {
  const _SortLabel({
    required this.sortKey,
    required this.isActive,
    required this.descending,
    required this.onTap,
  });

  final MarketSortKey sortKey;
  final bool isActive;
  final bool descending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.tryptoColors;

    return Semantics(
      button: true,
      selected: isActive,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: sortKey == MarketSortKey.name
              ? Alignment.centerLeft
              : Alignment.centerRight,
          // 화살표는 글자 밖에 띄워 제목과 아래 숫자의 끝을 맞춘다.
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Text(
                sortKey.label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isActive ? colors.foreground : colors.subtleForeground,
                ),
              ),
              if (isActive)
                Positioned(
                  right: -11,
                  top: 0,
                  bottom: 0,
                  child: Icon(
                    descending ? LucideIcons.arrowDown : LucideIcons.arrowUp,
                    size: 10,
                    color: colors.link,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoCoins extends StatelessWidget {
  const _NoCoins({required this.exchange, required this.isSearching});

  final Exchange exchange;
  final bool isSearching;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 24),
      child: Column(
        children: [
          Text(
            isSearching ? '검색 결과가 없습니다' : '보여 줄 코인이 없습니다',
            style: textTheme.titleMedium,
          ),
          if (isSearching) ...[
            const SizedBox(height: 4),
            Text(
              '${exchange.name}에 있는 코인만 나옵니다.',
              style: textTheme.bodyMedium?.copyWith(
                color: context.tryptoColors.mutedForeground,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 긴급 자금 투입. 라운드당 최대 3번이라 목록 위에 한 줄로만 둔다.
class _EmergencyBar extends StatelessWidget {
  const _EmergencyBar({required this.round, required this.exchange});

  final ActiveRound round;
  final Exchange exchange;

  bool get _canCharge =>
      round.status == RoundStatus.active && round.emergencyChargeCount > 0;

  Future<void> _open(BuildContext context) async {
    final charged = await showEmergencyFundingSheet(
      context,
      initialExchange: exchange,
    );
    if (charged == null || !context.mounted) return;
    // 투입은 거래소 기축통화로 들어간다 — 바이낸스 투입을 원화로 알리면 안 된다.
    showAppSnackbar(
      context,
      '${formatCurrency(charged.amount.toDouble(), charged.baseCurrency)}을 '
      '투입했습니다.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.tryptoColors;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 11),
      decoration: ShapeDecoration(
        color: colors.highlightSoft,
        shape: EdgeBorder(
          radius: 22,
          edgeColor: colors.highlightBorder,
          edgeWidth: 3,
          side: BorderSide(color: colors.highlightBorder),
        ),
      ),
      child: Row(
        children: [
          if (MediaQuery.sizeOf(context).width >= 340) ...[
            const Parachute(width: 39, height: 50),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '긴급 자금 투입',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 16,
                    height: 1.3,
                  ),
                ),
                // 좁은 폰에서 금액과 '원' 사이가 끊기지 않도록 쉼표 뒤에서만 줄을 바꾼다.
                Wrap(
                  spacing: 4,
                  children: [
                    for (final text in [
                      '1회 상한 ${formatGrouped(round.emergencyFundingLimit)}원,',
                      '${round.emergencyChargeCount}회 남음',
                    ])
                      Text(
                        text,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 12.5,
                          height: 1.4,
                          letterSpacing: -0.25,
                          color: colors.mutedForeground,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            style: TryptoButtons.highlight(context).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
            ),
            onPressed: _canCharge ? () => _open(context) : null,
            child: const Text('투입하기'),
          ),
        ],
      ),
    );
  }
}
